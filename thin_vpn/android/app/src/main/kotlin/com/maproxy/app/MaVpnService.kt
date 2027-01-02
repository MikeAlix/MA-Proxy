package com.maproxy.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.graphics.drawable.Icon
import android.net.ConnectivityManager
import android.net.IpPrefix
import android.net.ProxyInfo
import android.net.VpnService
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.os.PowerManager
import android.util.Log
import java.net.InetAddress

/**
 * MA Proxy's foreground VPN service.
 *
 * With the single in-process core design, the Hiddify core itself runs in the app process
 * (`MaProxyPlugin` -> `setupWithPlatform(mode=3)`); this service only:
 *  - owns the `VpnService` consent and the TUN file descriptor via `openTun()`, which the core
 *    reaches through [MaPlatform];
 *  - keeps the process alive in the background with a foreground notification (specialUse FGS
 *    type, persistent while connected);
 *  - applies the per-app allowlist to `VpnService.Builder` (INCLUDE = only the selected
 *    packages enter the TUN, everything else connects directly; EXCLUDE = the selected packages
 *    bypass, everything else is routed).
 *
 * It is started by `MaProxyPlugin.startVpn()` after the VPN consent dialog and stopped by
 * `stopVpn()`; the notification's Disconnect action and `onRevoke()` close the TUN and tell
 * Dart (`vpnStopped` event) so the engine tears the core down cleanly.
 */
class MaVpnService : VpnService() {

    companion object {
        private const val TAG = "MaVpnService"
        const val CHANNEL_ID = "maproxy_vpn"
        const val NOTIF_ID = 1
        const val ACTION_START = "com.maproxy.app.action.START"
        const val ACTION_STOP = "com.maproxy.app.action.STOP"
        const val ACTION_AUTO_START = "com.maproxy.app.action.AUTO_START"

        const val PREFS = "maproxy_vpn"
        const val PREF_PER_APP_ENABLED = "per_app_enabled"
        const val PREF_PER_APP_MODE = "per_app_mode" // "include" | "exclude"
        const val PREF_PER_APP_PACKAGES = "per_app_packages" // Set<String>
        const val PREF_LANG = "lang" // "ru" | "en"

        @Volatile
        var instance: MaVpnService? = null
            private set

        /** True once the service has called startForeground() in onStartCommand. */
        @Volatile
        var foregrounded: Boolean = false
            private set

        fun isRunning(): Boolean = instance != null && foregrounded
    }

    private var tunFd: ParcelFileDescriptor? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private var idleReceiver: BroadcastReceiver? = null
    @Volatile
    private var connected = false

    override fun onCreate() {
        super.onCreate()
        instance = this
        ensureChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val action = intent?.action
        if (action == ACTION_STOP) {
            notifyStopped("user")
            shutdownService()
            return START_NOT_STICKY
        }
        // Android requires startForeground() within 5 s of startForegroundService(); do it first.
        try {
            startForegroundCompat(buildNotification())
            foregrounded = true
            registerIdleReceiver()
        } catch (e: Exception) {
            Log.e(TAG, "startForeground failed", e)
            notifyStopped("error")
            shutdownService()
            return START_NOT_STICKY
        }
        // Started by the system (Alway-on VPN at boot / on network changes):
        // ACTION_START means our own Dart session is already bringing up the
        // core and the tunnel.  Any other/null action comes from the OS, so
        // start a headless session (or ask the attached UI to connect).
        if (action != ACTION_START) {
            Log.i(TAG, "started by system (action=$action); ensuring always-on session")
            MaProxyPlugin.ensureBackgroundSession(applicationContext)
        }
        // The VPN stays up as long as this foreground service lives; the app process holds the
        // in-process core. START_STICKY lets the OS restart the service after an unexpected
        // process kill; the null-intent start is treated like a system start and brings up a
        // fresh headless session, which is the app-level auto-reconnect without Always-on VPN.
        // An explicit Disconnect or system revoke calls stopSelf(), so it is not restarted.
        return START_STICKY
    }

    override fun onRevoke() {
        Log.i(TAG, "VPN revoked by user or system")
        notifyStopped("revoked")
        shutdownService()
        super.onRevoke()
    }

    override fun onDestroy() {
        Log.i(TAG, "service destroyed (tun=${tunFd != null})")
        unregisterIdleReceiver()
        releaseTun()
        foregrounded = false
        if (instance === this) instance = null
        MaProxyPlugin.onVpnServiceDestroyed()
        super.onDestroy()
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        // Swiping the app from recents must not drop the VPN; the foreground
        // service keeps the process and the tunnel alive.  The explicit
        // android:stopWithTask="false" in the manifest backs this up.
        Log.i(TAG, "task removed from recents; keeping the VPN service alive")
        super.onTaskRemoved(rootIntent)
    }

    /**
     * Tears the service down from the plugin (normal in-app disconnect).
     *
     * A `stopService()` alone is not enough for a VpnService: while the TUN file
     * descriptor is open the system keeps the service bound as the active VPN,
     * so `onDestroy()` (and therefore `releaseTun()`) never runs and the tunnel
     * would stay up after the UI already shows "disconnected".  Closing the
     * TUN explicitly, dropping the foreground notification and stopping the
     * service releases that binding.
     */
    fun shutdownNow() {
        if (Looper.myLooper() == Looper.getMainLooper()) {
            shutdownService()
        } else {
            mainHandler.post { shutdownService() }
        }
    }

    // ------------------------------------------------------------------ TUN

    /**
     * Opens the TUN for the core. Called from the Go core thread through [MaPlatform.openTun].
     * Mirrors Hiddify's `VPNService.openTun`: same Builder fields, same per-app semantics.
     */
    fun openTun(options: MaTunnelConfig): Int {
        var hasPermission = false
        for (i in 0 until 20) {
            if (prepare(this) != null) {
                Log.w(TAG, "android: missing VPN permission")
                Thread.sleep(50)
            } else {
                hasPermission = true
                break
            }
        }
        if (!hasPermission) error("android: missing vpn permission")

        val builder = Builder()
            .setSession("MA Proxy")
            .setMtu(options.mtu)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            builder.setMetered(false)
        }

        for (address in options.inet4Address) {
            builder.addAddress(address.address, address.prefix)
        }
        for (address in options.inet6Address) {
            builder.addAddress(address.address, address.prefix)
        }

        if (options.autoRoute) {
            if (options.useDns) {
                for (dns in options.dnsServerAddress) builder.addDnsServer(dns)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                if (options.inet4RouteAddress.isNotEmpty()) {
                    for (route in options.inet4RouteAddress) builder.addRoute(route.toIpPrefix())
                } else {
                    builder.addRoute("0.0.0.0", 0)
                }
                if (options.inet6RouteAddress.isNotEmpty()) {
                    for (route in options.inet6RouteAddress) builder.addRoute(route.toIpPrefix())
                } else {
                    builder.addRoute("::", 0)
                }
                for (route in options.inet4RouteExcludeAddress) builder.excludeRoute(route.toIpPrefix())
                for (route in options.inet6RouteExcludeAddress) builder.excludeRoute(route.toIpPrefix())
            } else {
                for (route in options.inet4RouteRange) {
                    builder.addRoute(route.address, route.prefix)
                }
                for (route in options.inet6RouteRange) {
                    builder.addRoute(route.address, route.prefix)
                }
            }
            applyPerAppRouting(builder, options)
        }

        if (options.httpProxyEnabled && Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            builder.setHttpProxy(
                ProxyInfo.buildDirectProxy(options.httpProxyServer, options.httpProxyServerPort)
            )
        }

        val pfd = builder.establish() ?: error("android: the application is not prepared or is revoked")
        releaseTun()
        tunFd = pfd
        connected = true
        mainHandler.post { runCatching { updateNotification() } }
        return pfd.fd
    }

    /** Lets the core protect its own outbound sockets from the TUN loop. */
    fun protectSocket(fd: Int): Boolean = protect(fd)

    private fun releaseTun() {
        connected = false
        tunFd?.let { runCatching { it.close() } }
        tunFd = null
    }

    /**
     * Per-app allowlist. Same mechanism as the Hiddify Android app: the VpnService.Builder
     * decides which apps enter the tunnel.
     *  - INCLUDE (MA Proxy's "selected apps only"): only listed packages are allowed; every other
     *    app bypasses the VPN and connects directly. The app itself is never added, so its
     *    localhost gRPC to the core stays off the tunnel.
     *  - EXCLUDE: listed packages bypass; everything else (and the app itself) is routed.
     * When no selection is stored, core-side `TunOptions.includePackage/excludePackage` is honored
     * and the app excludes itself.
     */
    private fun applyPerAppRouting(builder: Builder, options: MaTunnelConfig) {
        val prefs = getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val enabled = prefs.getBoolean(PREF_PER_APP_ENABLED, false)
        val mode = prefs.getString(PREF_PER_APP_MODE, "include") ?: "include"
        val packages = prefs.getStringSet(PREF_PER_APP_PACKAGES, emptySet()) ?: emptySet()
        if (enabled && packages.isNotEmpty()) {
            if (mode == "include") {
                // Android's allow-list path sets the VPN DNS globally: apps that
                // are not in the list then try to reach that DNS over the
                // physical network and lose name resolution. Build the same
                // "only selected apps" policy with the exclude-list path instead:
                // disallow every installed package except the selected ones.
                val selected = packages.toSet()
                val installed = runCatching { packageManager.getInstalledApplications(0) }
                    .getOrNull()
                if (installed == null || installed.isEmpty()) {
                    // Enumeration unavailable: keep the old allow-list fallback.
                    packages.forEach { addAllowedPackage(builder, it) }
                    return
                }
                val selectedUids = selected.mapNotNull { pkg ->
                    runCatching { packageManager.getApplicationInfo(pkg, 0).uid }.getOrNull()
                }.toSet()
                val disallowed = HashSet<String>()
                addDisallowedPackage(builder, packageName)
                disallowed.add(packageName)
                for (app in installed) {
                    val pkg = app.packageName ?: continue
                    if (pkg == packageName || pkg in selected) continue
                    // Packages sharing a UID cannot be split by Android's VPN;
                    // keep a selected app's UID inside the tunnel.
                    if (app.uid in selectedUids) continue
                    if (disallowed.add(pkg)) addDisallowedPackage(builder, pkg)
                }
                Log.i(
                    TAG,
                    "per-app include via exclude list: selected=${selected.size} disallowed=${disallowed.size}",
                )
            } else {
                packages.forEach { addDisallowedPackage(builder, it) }
                addDisallowedPackage(builder, packageName)
            }
            return
        }
        val coreInclude = options.includePackage
        val coreExclude = options.excludePackage
        if (coreInclude.isNotEmpty()) {
            for (packageName in coreInclude) addAllowedPackage(builder, packageName)
        } else {
            for (packageName in coreExclude) addDisallowedPackage(builder, packageName)
            addDisallowedPackage(builder, packageName)
        }
    }

    private fun addAllowedPackage(builder: Builder, packageName: String) {
        if (packageName == this.packageName) return
        try {
            builder.addAllowedApplication(packageName)
        } catch (e: Exception) {
            Log.w(TAG, "allowed package unavailable: $packageName", e)
        }
    }

    private fun addDisallowedPackage(builder: Builder, packageName: String) {
        try {
            builder.addDisallowedApplication(packageName)
        } catch (e: Exception) {
            Log.w(TAG, "disallowed package unavailable: $packageName", e)
        }
    }

    private fun MaRoute.toIpPrefix(): IpPrefix =
        IpPrefix(InetAddress.getByName(address), prefix)

    // ------------------------------------------------------------------ notifications / lifecycle

    private fun shutdownService() {
        Log.i(TAG, "shutdownService requested (tun=${tunFd != null}, foregrounded=$foregrounded)")
        unregisterIdleReceiver()
        releaseTun()
        foregrounded = false
        if (instance === this) instance = null
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                stopForeground(STOP_FOREGROUND_REMOVE)
            } else {
                @Suppress("DEPRECATION")
                stopForeground(true)
            }
        } catch (e: Exception) {
            Log.w(TAG, "stopForeground failed", e)
        }
        stopSelf()
    }

    /**
     * Hiddify-core closes idle sockets when Android enters Doze and resumes when
     * it ends.  Without this, connections that were open when the screen went
     * off stay stale after wake: ping/health checks may pass, but new pages and
     * apps hang until those sockets time out.
     */
    private fun registerIdleReceiver() {
        if (idleReceiver != null || Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) {
                if (intent.action != PowerManager.ACTION_DEVICE_IDLE_MODE_CHANGED) return
                val power = context.getSystemService(PowerManager::class.java)
                val idle = power?.isDeviceIdleMode == true
                if (idle) MaCoreRuntime.host.pause() else MaCoreRuntime.host.wake()
                Log.i(TAG, "device idle mode changed: idle=$idle")
            }
        }
        val filter = IntentFilter(PowerManager.ACTION_DEVICE_IDLE_MODE_CHANGED)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(receiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(receiver, filter)
        }
        idleReceiver = receiver
    }

    private fun unregisterIdleReceiver() {
        val receiver = idleReceiver ?: return
        idleReceiver = null
        runCatching { unregisterReceiver(receiver) }
    }

    private fun notifyStopped(reason: String) {
        MaProxyPlugin.emitEvent(mapOf("event" to "vpnStopped", "reason" to reason))
    }

    private fun startForegroundCompat(notification: Notification) {
        if (Build.VERSION.SDK_INT >= 34) {
            startForeground(NOTIF_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        } else {
            startForeground(NOTIF_ID, notification)
        }
    }

    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(NotificationManager::class.java)
            if (nm.getNotificationChannel(CHANNEL_ID) == null) {
                val channel = NotificationChannel(
                    CHANNEL_ID,
                    "MA Proxy VPN",
                    NotificationManager.IMPORTANCE_LOW,
                ).apply {
                    description = "MA Proxy VPN connection status"
                    setShowBadge(false)
                    lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                }
                nm.createNotificationChannel(channel)
            }
        }
    }

    private fun updateNotification() {
        if (!foregrounded) return
        val nm = getSystemService(NotificationManager::class.java)
        nm.notify(NOTIF_ID, buildNotification())
    }

    private fun buildNotification(): Notification {
        val en = getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(PREF_LANG, "ru") == "en"
        val title = "MA Proxy"
        val text = when {
            connected && en -> "VPN active — tap to open MA Proxy"
            connected -> "VPN активен — нажмите, чтобы открыть MA Proxy"
            en -> "Connecting…"
            else -> "Подключение…"
        }
        val stopLabel = if (en) "Disconnect" else "Отключить"

        val contentIntent = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java).addFlags(
                Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            ),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val stopIntent = PendingIntent.getService(
            this,
            1,
            Intent(this, MaVpnService::class.java).setAction(ACTION_STOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val stopAction = Notification.Action.Builder(
            Icon.createWithResource(this, R.drawable.ic_stat_logo),
            stopLabel,
            stopIntent,
        ).build()

        val builder: Notification.Builder =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(this, CHANNEL_ID)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(this)
            }
        return builder
            .setContentTitle(title)
            .setContentText(text)
            .setSmallIcon(R.drawable.ic_stat_logo)
            .setColor(0xFF2F7BFF.toInt())
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .setCategory(Notification.CATEGORY_SERVICE)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setContentIntent(contentIntent)
            .addAction(stopAction)
            .build()
    }
}
