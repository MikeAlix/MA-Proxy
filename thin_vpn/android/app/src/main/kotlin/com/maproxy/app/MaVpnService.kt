package com.maproxy.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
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
import android.util.Log
import com.hiddify.core.libbox.Libbox
import com.hiddify.core.libbox.RoutePrefix
import com.hiddify.core.libbox.TunOptions
import java.net.InetAddress

/**
 * MA Proxy's foreground VPN service.
 *
 * With the single in-process core design, the Hiddify core itself runs in the app process
 * (`MaProxyPlugin` -> `Mobile.setup(mode=3)`); this service only:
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
        // in-process core. START_NOT_STICKY: a process kill ends the tunnel consistently (the
        // UI then shows disconnected) instead of resurrecting a service without a core.
        return START_NOT_STICKY
    }

    override fun onRevoke() {
        Log.i(TAG, "VPN revoked by user or system")
        notifyStopped("revoked")
        shutdownService()
        super.onRevoke()
    }

    override fun onDestroy() {
        Log.i(TAG, "service destroyed (tun=${tunFd != null})")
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
    fun openTun(options: TunOptions): Int {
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

        val inet4Address = options.inet4Address
        while (inet4Address.hasNext()) {
            val address = inet4Address.next()
            builder.addAddress(address.address(), address.prefix())
        }
        val inet6Address = options.inet6Address
        while (inet6Address.hasNext()) {
            val address = inet6Address.next()
            builder.addAddress(address.address(), address.prefix())
        }

        if (options.autoRoute) {
            if (options.dnsMode.value != Libbox.DNSModeDisabled) {
                val dns = options.dnsServerAddress
                while (dns.hasNext()) builder.addDnsServer(dns.next())
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                val inet4RouteAddress = options.inet4RouteAddress
                if (inet4RouteAddress.hasNext()) {
                    while (inet4RouteAddress.hasNext()) builder.addRoute(inet4RouteAddress.next().toIpPrefix())
                } else {
                    builder.addRoute("0.0.0.0", 0)
                }
                val inet6RouteAddress = options.inet6RouteAddress
                if (inet6RouteAddress.hasNext()) {
                    while (inet6RouteAddress.hasNext()) builder.addRoute(inet6RouteAddress.next().toIpPrefix())
                } else {
                    builder.addRoute("::", 0)
                }
                val inet4Exclude = options.inet4RouteExcludeAddress
                while (inet4Exclude.hasNext()) builder.excludeRoute(inet4Exclude.next().toIpPrefix())
                val inet6Exclude = options.inet6RouteExcludeAddress
                while (inet6Exclude.hasNext()) builder.excludeRoute(inet6Exclude.next().toIpPrefix())
            } else {
                val inet4RouteRange = options.inet4RouteRange
                while (inet4RouteRange.hasNext()) {
                    val p = inet4RouteRange.next()
                    builder.addRoute(p.address(), p.prefix())
                }
                val inet6RouteRange = options.inet6RouteRange
                while (inet6RouteRange.hasNext()) {
                    val p = inet6RouteRange.next()
                    builder.addRoute(p.address(), p.prefix())
                }
            }
            applyPerAppRouting(builder, options)
        }

        if (options.isHTTPProxyEnabled && Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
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
    private fun applyPerAppRouting(builder: Builder, options: TunOptions) {
        val prefs = getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val enabled = prefs.getBoolean(PREF_PER_APP_ENABLED, false)
        val mode = prefs.getString(PREF_PER_APP_MODE, "include") ?: "include"
        val packages = prefs.getStringSet(PREF_PER_APP_PACKAGES, emptySet()) ?: emptySet()
        if (enabled && packages.isNotEmpty()) {
            if (mode == "include") {
                packages.forEach { addAllowedPackage(builder, it) }
            } else {
                packages.forEach { addDisallowedPackage(builder, it) }
                addDisallowedPackage(builder, packageName)
            }
            return
        }
        val coreInclude = options.includePackage
        val coreExclude = options.excludePackage
        if (coreInclude.hasNext()) {
            while (coreInclude.hasNext()) addAllowedPackage(builder, coreInclude.next())
        } else {
            while (coreExclude.hasNext()) addDisallowedPackage(builder, coreExclude.next())
            addDisallowedPackage(builder, packageName)
        }
    }

    private fun addAllowedPackage(builder: Builder, packageName: String) {
        if (packageName == this.packageName) return
        try {
            builder.addAllowedApplication(packageName)
        } catch (e: PackageManager.NameNotFoundException) {
            Log.w(TAG, "allowed package not installed: $packageName")
        }
    }

    private fun addDisallowedPackage(builder: Builder, packageName: String) {
        try {
            builder.addDisallowedApplication(packageName)
        } catch (e: PackageManager.NameNotFoundException) {
            Log.w(TAG, "disallowed package not installed: $packageName")
        }
    }

    private fun RoutePrefix.toIpPrefix(): IpPrefix =
        IpPrefix(InetAddress.getByName(address()), prefix())

    // ------------------------------------------------------------------ notifications / lifecycle

    private fun shutdownService() {
        Log.i(TAG, "shutdownService requested (tun=${tunFd != null}, foregrounded=$foregrounded)")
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
