package com.maproxy.app

import android.Manifest
import android.app.Activity
import android.app.DownloadManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.pm.PackageManager
import android.graphics.drawable.Icon
import android.net.Uri
import android.net.VpnService
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import android.util.Log
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry
import java.io.File

/**
 * Flutter <-> Android bridge for MA Proxy.
 *
 * MethodChannel `com.maproxy.app/method`:
 *  - `setup({baseDir, workingDir, tempDir, grpcPort, debug})` starts the in-process Hiddify core
 *    once (`setupWithPlatform`, mode 3 = plaintext localhost gRPC) with [MaPlatform]. Dart then talks
 *    gRPC to `127.0.0.1:[grpcPort]` for parse/fetch/settings/start/stop/groups/traffic.
 *  - `closeCore()` stops the core and removes its gRPC server (`close(3)`).
 *  - `startVpn({perAppEnabled, perAppMode, perAppPackages, lang})` asks for notification permission
 *    (Android 13+, non-blocking) and VPN consent, starts [MaVpnService] as a foreground service,
 *    and answers `true` once the service is foregrounded and can open the TUN.
 *  - `stopVpn()` stops the foreground service (releases the TUN); the caller stops the core over
 *    gRPC/mobile close afterwards.
 *  - `setPerApp({enabled, mode, packages})` writes the allowlist consumed by `MaVpnService`.
 *  - `listApps()` returns launcher apps `[{package, label}]` for the per-app picker.
 *  - `isIgnoringBatteryOptimizations()`, `requestIgnoreBatteryOptimizations()`,
 *    `openBatteryOptimizationSettings()`, `getBatteryPromptShown()`, `setBatteryPromptShown(bool)`.
 *  - `getServerPublicKey()`, `getVersion()`, `getAppVersion()`, `test()`.
 *
 * EventChannel `com.maproxy.app/events`:
 *  - `{event: "vpnStopped", reason: "user" | "revoked" | "error"}` when the VPN goes away without
 *    Dart asking (notification Disconnect button, system revoke) -> Dart calls disconnect().
 *  - `{event: "coreStopped", message: "..."}` when the core stopped by itself.
 */
class MaProxyPlugin :
    FlutterPlugin,
    MethodChannel.MethodCallHandler,
    ActivityAware,
    PluginRegistry.ActivityResultListener,
    PluginRegistry.RequestPermissionsResultListener {

    companion object {
        private const val TAG = "MaProxyPlugin"
        const val CHANNEL = "com.maproxy.app/method"
        const val EVENTS = "com.maproxy.app/events"
        private const val REQ_NOTIFICATIONS = 42001
        private const val REQ_VPN = 42002
        private const val BACKGROUND_CHANNEL_ID = "ma_proxy_background_checks"
        private const val BACKGROUND_NOTIF_ID = 42003
        private const val FLAGS_PREFS = "maproxy_flags"
        private const val KEY_DESIRED_CONNECTED = "desired_connected"
        private const val KEY_GRPC_PORT = "grpc_port"
    // The system VPN consent dialog is a modal Android dialog; the user may
    // take a while to read it (or the OEM installer/security UI may add its
    // own step).  Keep the start pending for three minutes instead of timing
    // out after 22 s, which used to cancel a perfectly normal first connect.
    private const val START_TIMEOUT_MS = 180_000L
    private const val FG_MODE = 3 // SetupMode_GRPC_NORMAL_INSECURE

        @Volatile
        private var active: MaProxyPlugin? = null

        /** Number of attached UI activities (always 0 for the headless session). */
        @Volatile
        private var uiActivityCount = 0

        /**
         * Headless Flutter engine used when Android starts [MaVpnService] on its
         * own for Always-on VPN (no UI).  It runs `backgroundMain`, which brings
         * up the core and the tunnel; when the user later opens the app the UI
         * engine adopts the running core and this engine is destroyed.
         */
        @Volatile
        private var backgroundEngine: FlutterEngine? = null
        private val mainHandler = Handler(Looper.getMainLooper())

        fun hasUiActivity(): Boolean = uiActivityCount > 0

        /** Sends an event to Dart; safe to call from any thread. */
        fun emitEvent(event: Map<String, Any?>) {
            active?.sendEvent(event)
        }

        /**
         * Called from [MaVpnService] when the system starts the service itself
         * (Always-on VPN at boot / on network changes).  With no UI attached a
         * headless Flutter session connects; with an attached activity the UI
         * controller is asked to connect instead.
         */
        @Synchronized
        fun ensureBackgroundSession(c: Context) {
            if (backgroundEngine != null) {
                Log.i(TAG, "always-on: headless session already running")
                return
            }
            if (hasUiActivity()) {
                Log.i(TAG, "always-on: UI activity attached; asking it to connect")
                emitEvent(mapOf("event" to "alwaysOnStart"))
                return
            }
            try {
                val engine = FlutterEngine(c.applicationContext)
                engine.plugins.add(MaProxyPlugin())
                val entrypoint = DartExecutor.DartEntrypoint(
                    FlutterInjector.instance().flutterLoader().findAppBundlePath(),
                    "backgroundMain",
                )
                engine.dartExecutor.executeDartEntrypoint(entrypoint)
                backgroundEngine = engine
                Log.i(TAG, "always-on: headless Flutter session started")
            } catch (e: Throwable) {
                Log.e(TAG, "always-on: could not start headless session", e)
                runCatching { MaVpnService.instance?.shutdownNow() }
            }
        }

        /** The UI engine attached to the running core: drop the headless one. */
        @Synchronized
        fun claimBackgroundSession() {
            val engine = backgroundEngine ?: return
            backgroundEngine = null
            Log.i(TAG, "UI attached: shutting down headless always-on session")
            mainHandler.postDelayed({ runCatching { engine.destroy() } }, 250)
        }

        /** The headless session finished its disconnect/core cleanup. */
        @Synchronized
        fun finishBackgroundSession() {
            val engine = backgroundEngine ?: return
            backgroundEngine = null
            Log.i(TAG, "always-on: background session finished; destroying headless engine")
            mainHandler.post { runCatching { engine.destroy() } }
        }

        /**
         * Called from [MaVpnService.onDestroy].  If only the headless session was
         * managing the tunnel (no UI), tell it to close the core cleanly and
         * force it down if it does not react.
         */
        fun onVpnServiceDestroyed() {
            val engine = backgroundEngine ?: return
            Log.i(TAG, "always-on: service destroyed while headless session active")
            emitEvent(mapOf("event" to "vpnStopped", "reason" to "service_destroyed"))
            mainHandler.postDelayed({
                if (backgroundEngine === engine) {
                    Log.w(TAG, "always-on: headless session did not finish; forcing cleanup")
                    backgroundEngine = null
                    runCatching { engine.destroy() }
                    Thread({
                        runCatching { MaCoreRuntime.host.forceClose() }
                    }, "maproxy-bg-force-close").start()
                }
            }, 6000)
        }
    }

    private var channel: MethodChannel? = null
    private var eventsChannel: EventChannel? = null
    private var eventSink: EventChannel.EventSink? = null
    private var ctx: Context? = null
    private var activity: Activity? = null
    private var activityBinding: ActivityPluginBinding? = null
    private var activityTracked = false
    private val main = Handler(Looper.getMainLooper())

    private var pendingStartResult: MethodChannel.Result? = null
    private var startTimeout: Runnable? = null
    private var networkCallback: ConnectivityManager.NetworkCallback? = null
    private var lastNetworkType: String? = null

    // ------------------------------------------------------------------ FlutterPlugin

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        val app = binding.applicationContext
        ctx = app
        startNetworkMonitoring(app)
        active = this
        channel = MethodChannel(binding.binaryMessenger, CHANNEL).also {
            it.setMethodCallHandler(this)
        }
        eventsChannel = EventChannel(binding.binaryMessenger, EVENTS).also {
            it.setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                }
            })
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        channel = null
        eventsChannel?.setStreamHandler(null)
        eventsChannel = null
        eventSink = null
        if (active === this) active = null
        ctx?.let { stopNetworkMonitoring(it) }
        ctx = null
    }

    private fun transportOf(caps: NetworkCapabilities?): String {
        if (caps == null) return "none"
        return when {
            caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) -> "wifi"
            caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) -> "cellular"
            caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) -> "ethernet"
            caps.hasTransport(NetworkCapabilities.TRANSPORT_VPN) -> "vpn"
            else -> "other"
        }
    }

    /**
     * When MA Proxy's own VPN is the active network, Android reports its
     * transport as VPN. Look through the other networks for the underlying
     * mobile/Wi-Fi transport so the mobile profile follows real mobile data.
     */
    private fun networkTypeFor(c: Context): String {
        val cm = c.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
            ?: return "other"
        val activeType = transportOf(cm.getNetworkCapabilities(cm.activeNetwork))
        if (activeType == "cellular" || activeType == "wifi" || activeType == "ethernet") {
            return activeType
        }
        try {
            for (network in cm.allNetworks) {
                val caps = cm.getNetworkCapabilities(network) ?: continue
                if (caps.hasTransport(NetworkCapabilities.TRANSPORT_VPN)) continue
                val type = transportOf(caps)
                if (type == "cellular" || type == "wifi" || type == "ethernet") return type
            }
        } catch (_: SecurityException) {
            // ACCESS_NETWORK_STATE is declared; keep "vpn"/"other" on odd ROMs.
        }
        return activeType
    }

    private fun publishNetworkTypeIfChanged(app: Context) {
        val next = networkTypeFor(app)
        if (next == lastNetworkType) return
        lastNetworkType = next
        sendEvent(mapOf("event" to "networkChanged", "transport" to next))
    }

    private fun startNetworkMonitoring(app: Context) {
        stopNetworkMonitoring(app)
        val cm = app.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager ?: return
        lastNetworkType = networkTypeFor(app)
        try {
            val callback = object : ConnectivityManager.NetworkCallback() {
                override fun onAvailable(network: Network) {
                    main.post { publishNetworkTypeIfChanged(app) }
                }

                override fun onCapabilitiesChanged(network: Network, caps: NetworkCapabilities) {
                    main.post { publishNetworkTypeIfChanged(app) }
                }

                override fun onLost(network: Network) {
                    main.post { publishNetworkTypeIfChanged(app) }
                }
            }
            val request = NetworkRequest.Builder()
                .addCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
                .build()
            cm.registerNetworkCallback(request, callback)
            networkCallback = callback
        } catch (e: Throwable) {
            Log.w(TAG, "network callback unavailable: ${e.message}")
        }
    }

    private fun stopNetworkMonitoring(app: Context) {
        val callback = networkCallback ?: return
        networkCallback = null
        val cm = app.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager ?: return
        runCatching { cm.unregisterNetworkCallback(callback) }
    }

    private fun sendEvent(event: Map<String, Any?>) {
        main.post {
            runCatching { eventSink?.success(event) }
        }
    }

    // ------------------------------------------------------------------ ActivityAware

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding.activity
        activityBinding = binding
        if (!activityTracked) {
            activityTracked = true
            uiActivityCount++
        }
        binding.addActivityResultListener(this)
        binding.addRequestPermissionsResultListener(this)
    }

    override fun onDetachedFromActivityForConfigChanges() = detachActivity()

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) =
        onAttachedToActivity(binding)

    override fun onDetachedFromActivity() = detachActivity()

    private fun detachActivity() {
        activityBinding?.removeActivityResultListener(this)
        activityBinding?.removeRequestPermissionsResultListener(this)
        activityBinding = null
        activity = null
        if (activityTracked) {
            activityTracked = false
            uiActivityCount = (uiActivityCount - 1).coerceAtLeast(0)
        }
        if (pendingStartResult != null) {
            finishStartError("activity_detached", "The app went to the background before VPN consent")
        }
    }

    // ------------------------------------------------------------------ MethodChannel

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "setup" -> setup(call, result)
            "closeCore" -> closeCore(result)
            "startVpn" -> startVpn(call, result)
            "stopVpn" -> stopVpn(result)
            "isVpnRunning" -> result.success(MaVpnService.isRunning())
            "getNetworkType" -> result.success(ctx?.let { networkTypeFor(it) } ?: "other")
            "setPerApp" -> setPerApp(call, result)
            "listApps" -> listApps(result)
            "isIgnoringBatteryOptimizations" -> result.success(isIgnoringBatteryOptimizations())
            "requestIgnoreBatteryOptimizations" -> requestIgnoreBatteryOptimizations(result)
            "openBatteryOptimizationSettings" -> openBatteryOptimizationSettings(result)
            "getBatteryPromptShown" -> result.success(batteryPromptShown())
            "setBatteryPromptShown" -> {
                setBatteryPromptShown((call.arguments as? Boolean) == true)
                result.success(true)
            }
            "getServerPublicKey" -> result.success(MaCoreRuntime.host.serverPublicKey())
            "getVersion" -> result.success(MaCoreRuntime.host.version())
            "getAppVersion" -> result.success(appVersionString())
            "test" -> result.success(MaCoreRuntime.host.selfTest())
            "areNotificationsEnabled" -> result.success(areNotificationsEnabled())
            "openNotificationSettings" -> result.success(openNotificationSettings())
            "openAppDetailsSettings" -> result.success(openAppDetailsSettings())
            "openAutoStartSettings" -> result.success(openAutoStartSettings())
            "setDesiredConnected" -> {
                setDesiredConnected((call.arguments as? Boolean) == true)
                result.success(true)
            }
            "getDesiredConnected" -> result.success(getDesiredConnected())
            "getGrpcPort" -> result.success(getGrpcPort())
            "isAlwaysOnVpnEnabled" -> result.success(isAlwaysOnVpnEnabled())
            "openVpnSettings" -> result.success(openVpnSettings())
            "openUrl" -> result.success(openExternalUrl(call.arguments as? String))
            "downloadUpdate" ->
                result.success(downloadUpdate(call.arguments as? Map<*, *>))
            "showBackgroundCheckNotification" ->
                result.success(showBackgroundCheckNotification(call.arguments as? Map<*, *>))
            "getFilesDir" -> result.success(ctx?.filesDir?.absolutePath ?: "")
            "claimForegroundSession" -> {
                claimBackgroundSession()
                result.success(true)
            }
            "finishBackgroundSession" -> {
                finishBackgroundSession()
                result.success(true)
            }
            "debugLog" -> {
                Log.i(TAG, "bg: ${call.arguments}")
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    // ------------------------------------------------------------------ core lifecycle

    private fun setup(call: MethodCall, result: MethodChannel.Result) {
        val c = ctx
        if (c == null) {
            result.error("no_context", "plugin not attached", null)
            return
        }
        val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any?>()
        val baseDir = args["baseDir"] as? String
        val workingDir = args["workingDir"] as? String
        val tempDir = args["tempDir"] as? String
        val grpcPort = (args["grpcPort"] as? Number)?.toInt()
        val debug = args["debug"] as? Boolean ?: false
        if (baseDir == null || workingDir == null || tempDir == null || grpcPort == null || grpcPort <= 0) {
            result.error("bad_args", "setup needs baseDir, workingDir, tempDir and grpcPort", null)
            return
        }
        Thread({
            try {
                File(baseDir).mkdirs()
                File(workingDir).mkdirs()
                File(tempDir).mkdirs()
                File(workingDir, "data").mkdirs()
                val version = appVersionString()
                MaCoreRuntime.host.setup(
                    c,
                    baseDir,
                    workingDir,
                    tempDir,
                    grpcPort,
                    debug,
                    version,
                ) { messageType, message ->
                    Log.w(TAG, "core stopped by itself: $messageType $message")
                    emitEvent(mapOf("event" to "coreStopped", "message" to (message ?: "")))
                }
                Log.i(TAG, "in-process core ready on 127.0.0.1:$grpcPort (mode $FG_MODE)")
                flagsPrefs()?.edit()?.putInt(KEY_GRPC_PORT, grpcPort)?.apply()
                main.post { result.success("") }
            } catch (e: Throwable) {
                Log.e(TAG, "core setup failed", e)
                main.post { result.error("core_setup", e.message ?: e.toString(), null) }
            }
        }, "maproxy-core-setup").start()
    }

    private fun closeCore(result: MethodChannel.Result) {
        Thread({
            try {
                MaCoreRuntime.host.close()
                flagsPrefs()?.edit()?.remove(KEY_GRPC_PORT)?.apply()
                Log.i(TAG, "in-process core closed")
            } finally {
                main.post { result.success(true) }
            }
        }, "maproxy-core-close").start()
    }

    // ------------------------------------------------------------------ VPN start / stop

    private fun startVpn(call: MethodCall, result: MethodChannel.Result) {
        val c = ctx
        if (c == null) {
            result.error("no_context", "plugin not attached", null)
            return
        }
        if (pendingStartResult != null) {
            result.error("busy", "a VPN start is already in progress", null)
            return
        }
        val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any?>()
        writeStartPrefs(c, args)
        pendingStartResult = result
        scheduleStartTimeout(result)
        Log.i(TAG, "startVpn requested (sdk=${Build.VERSION.SDK_INT}, notifications=${areNotificationsEnabled()})")

        // Android 13+: ask for POST_NOTIFICATIONS so the persistent VPN notification is visible.
        // The VPN works without it, so a refusal never blocks the connect.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            c.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            val act = activity
            if (act != null) {
                try {
                    act.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQ_NOTIFICATIONS)
                    return
                } catch (e: Throwable) {
                    Log.w(TAG, "POST_NOTIFICATIONS request failed, continuing", e)
                }
            }
        }
        continueWithVpnPermission()
    }

    private fun continueWithVpnPermission() {
        val c = ctx
        if (c == null) {
            finishStartError("no_context", "plugin not attached")
            return
        }
        if (pendingStartResult == null) return
        val prepare = try {
            VpnService.prepare(c)
        } catch (e: Throwable) {
            finishStartError("vpn_prepare", e.message ?: e.toString())
            return
        }
        if (prepare == null) {
            startServiceAndWait()
            return
        }
        val act = activity
        if (act == null) {
            finishStartError("no_activity", "VPN consent needs the app in the foreground")
            return
        }
        try {
            act.startActivityForResult(prepare, REQ_VPN)
        } catch (e: Throwable) {
            finishStartError("vpn_permission", e.message ?: e.toString())
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQ_VPN) return false
        Log.i(TAG, "VPN consent result=$resultCode pending=${pendingStartResult != null}")
        if (pendingStartResult == null) {
            // Consent arrived after the start was already cancelled or timed
            // out (e.g. the user left the dialog open for a long time).  The
            // permission is granted now; drop any service/VPN ownership the
            // system may have associated with this late result so the next
            // Connect starts from a clean state.
            if (resultCode == Activity.RESULT_OK) {
                ctx?.let { c ->
                    runCatching { c.stopService(Intent(c, MaVpnService::class.java)) }
                }
            }
            return true
        }
        if (resultCode == Activity.RESULT_OK) {
            startServiceAndWait()
        } else {
            finishStartError("vpn_permission_denied", "VPN permission was not granted")
        }
        return true
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ): Boolean {
        if (requestCode != REQ_NOTIFICATIONS) return false
        val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
        Log.i(TAG, "POST_NOTIFICATIONS granted=$granted")
        if (granted) {
            continueWithVpnPermission()
        } else {
            // A visible foreground notification is what keeps Android / realme UI
            // from treating the VPN as a background app and stopping it.  Send
            // the user to the notification settings and fail this start cleanly.
            openNotificationSettings()
            finishStartError(
                "notifications_denied",
                "Notification permission is required to keep the VPN running in the background",
            )
        }
        return true
    }

    private fun startServiceAndWait() {
        val c = ctx
        if (c == null) {
            finishStartError("no_context", "plugin not attached")
            return
        }
        if (pendingStartResult == null) return
        val intent = Intent(c, MaVpnService::class.java).setAction(MaVpnService.ACTION_START)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                c.startForegroundService(intent)
            } else {
                c.startService(intent)
            }
        } catch (e: Throwable) {
            finishStartError("vpn_service", e.message ?: e.toString())
            return
        }
        Thread({
            val deadline = System.currentTimeMillis() + 6000
            while (System.currentTimeMillis() < deadline && !MaVpnService.isRunning()) {
                Thread.sleep(50)
            }
            if (MaVpnService.isRunning()) {
                finishStartOk()
            } else {
                finishStartError("vpn_service_start", "VPN service did not start")
            }
        }, "maproxy-vpn-wait").start()
    }

    private fun scheduleStartTimeout(result: MethodChannel.Result) {
        val runnable = Runnable {
            if (pendingStartResult === result) {
                pendingStartResult = null
                startTimeout = null
                runCatching { result.error("vpn_timeout", "VPN consent was not answered in time", null) }
            }
        }
        startTimeout = runnable
        main.postDelayed(runnable, START_TIMEOUT_MS)
    }

    private fun clearStartTimeout() {
        startTimeout?.let { main.removeCallbacks(it) }
        startTimeout = null
    }

    private fun finishStartOk() {
        val r = pendingStartResult ?: return
        pendingStartResult = null
        clearStartTimeout()
        Log.i(TAG, "startVpn ok: VPN service foregrounded")
        main.post { r.success(true) }
    }

    private fun finishStartError(code: String, message: String) {
        val r = pendingStartResult ?: return
        pendingStartResult = null
        clearStartTimeout()
        Log.w(TAG, "startVpn failed: $code ($message)")
        main.post { r.error(code, message, null) }
    }

    private fun stopVpn(result: MethodChannel.Result) {
        // A disconnect during a pending consent dialog cancels the start.
        if (pendingStartResult != null) {
            finishStartError("vpn_cancelled", "VPN start cancelled")
        }
        Log.i(TAG, "stopVpn requested (service=${MaVpnService.instance != null})")
        val c = ctx
        if (c == null) {
            result.success(true)
            return
        }
        Thread({
            try {
                // Explicitly close the TUN and stop the foreground service.  A
                // plain stopService() leaves a VpnService bound while its TUN
                // fd is open, so the tunnel would survive the disconnect.
                MaVpnService.instance?.shutdownNow()
                c.stopService(Intent(c, MaVpnService::class.java))
                val deadline = System.currentTimeMillis() + 5000
                while (System.currentTimeMillis() < deadline && MaVpnService.instance != null) {
                    Thread.sleep(50)
                }
                Log.i(TAG, "stopVpn finished (service=${MaVpnService.instance != null})")
            } catch (e: Throwable) {
                Log.w(TAG, "stopService failed", e)
            } finally {
                main.post { result.success(true) }
            }
        }, "maproxy-vpn-stop").start()
    }

    // ------------------------------------------------------------------ settings / per-app

    private fun writeStartPrefs(c: Context, args: Map<*, *>) {
        val prefs = c.getSharedPreferences(MaVpnService.PREFS, Context.MODE_PRIVATE)
        val editor = prefs.edit()
        if (args.containsKey("perAppEnabled")) {
            editor.putBoolean(MaVpnService.PREF_PER_APP_ENABLED, args["perAppEnabled"] as? Boolean ?: false)
            editor.putString(MaVpnService.PREF_PER_APP_MODE, args["perAppMode"] as? String ?: "include")
            val packages = (args["perAppPackages"] as? List<*>)?.mapNotNull { it?.toString() } ?: emptyList()
            editor.putStringSet(MaVpnService.PREF_PER_APP_PACKAGES, packages.toSet())
        }
        (args["lang"] as? String)?.let {
            editor.putString(MaVpnService.PREF_LANG, if (it == "en") "en" else "ru")
        }
        editor.apply()
    }

    private fun setPerApp(call: MethodCall, result: MethodChannel.Result) {
        val c = ctx
        if (c == null) {
            result.error("no_context", "plugin not attached", null)
            return
        }
        writeStartPrefs(c, call.arguments as? Map<*, *> ?: emptyMap<String, Any?>())
        result.success(true)
    }

    private fun listApps(result: MethodChannel.Result) {
        val c = ctx
        if (c == null) {
            result.error("no_context", "plugin not attached", null)
            return
        }
        Thread({
            val apps = LinkedHashMap<String, String>()
            try {
                val pm = c.packageManager
                val launcher = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
                val resolved = pm.queryIntentActivities(launcher, 0)
                for (ri in resolved) {
                    val info = ri.activityInfo ?: continue
                    val pkg = info.packageName ?: continue
                    if (pkg == c.packageName) continue
                    val label = runCatching {
                        info.applicationInfo?.loadLabel(pm)?.toString()
                    }.getOrNull()?.takeIf { it.isNotBlank() } ?: pkg
                    if (!apps.containsKey(pkg) || label.lowercase() < (apps[pkg] ?: "").lowercase()) {
                        apps[pkg] = label
                    }
                }
                if (apps.isEmpty()) {
                    // Fallback: every installed app (some ROMs return no launcher activities here).
                    for (ai in pm.getInstalledApplications(0)) {
                        val pkg = ai.packageName ?: continue
                        if (pkg == c.packageName) continue
                        val label = runCatching { ai.loadLabel(pm).toString() }.getOrNull()
                            ?.takeIf { it.isNotBlank() } ?: pkg
                        apps[pkg] = label
                    }
                }
            } catch (e: Throwable) {
                Log.w(TAG, "listApps failed", e)
            }
            val list = apps.entries
                .map { mapOf("package" to it.key, "label" to it.value) }
                .sortedWith(compareBy({ (it["label"] ?: "").toString().lowercase() }, { it["package"].toString() }))
            main.post { result.success(list) }
        }, "maproxy-list-apps").start()
    }

    // ------------------------------------------------------------------ battery optimization

    private fun powerManager(c: Context): PowerManager? = c.getSystemService(PowerManager::class.java)

    private fun isIgnoringBatteryOptimizations(): Boolean {
        val c = ctx ?: return false
        return runCatching {
            powerManager(c)?.isIgnoringBatteryOptimizations(c.packageName) == true
        }.getOrDefault(false)
    }

    private fun requestIgnoreBatteryOptimizations(result: MethodChannel.Result) {
        val c = ctx
        if (c == null) {
            result.error("no_context", "plugin not attached", null)
            return
        }
        if (isIgnoringBatteryOptimizations()) {
            result.success(true)
            return
        }
        val act = activity
        try {
            val intent = Intent(
                Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                Uri.parse("package:${c.packageName}"),
            )
            if (act != null) {
                act.startActivity(intent)
            } else {
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                c.startActivity(intent)
            }
            result.success(true)
        } catch (e: Throwable) {
            Log.w(TAG, "ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS unavailable, opening settings", e)
            try {
                val fallback = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
                if (act != null) {
                    act.startActivity(fallback)
                } else {
                    fallback.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    c.startActivity(fallback)
                }
                result.success(true)
            } catch (e2: Throwable) {
                Log.w(TAG, "battery settings unavailable", e2)
                result.success(false)
            }
        }
    }

    private fun openBatteryOptimizationSettings(result: MethodChannel.Result) {
        val c = ctx
        if (c == null) {
            result.error("no_context", "plugin not attached", null)
            return
        }
        val act = activity
        val candidates = listOf(
            Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS,
            Settings.ACTION_SETTINGS,
        )
        for (action in candidates) {
            try {
                val intent = Intent(action)
                if (act != null) act.startActivity(intent) else {
                    intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    c.startActivity(intent)
                }
                result.success(true)
                return
            } catch (_: Throwable) {
            }
        }
        result.success(false)
    }

    private fun batteryPromptShown(): Boolean {
        val c = ctx ?: return false
        return c.getSharedPreferences(MaVpnService.PREFS, Context.MODE_PRIVATE)
            .getBoolean("battery_prompt_shown", false)
    }

    private fun setBatteryPromptShown(shown: Boolean) {
        val c = ctx ?: return
        c.getSharedPreferences(MaVpnService.PREFS, Context.MODE_PRIVATE)
            .edit().putBoolean("battery_prompt_shown", shown).apply()
    }

    // ------------------------------------------------------------------ background reliability helpers

    private fun flagsPrefs(): SharedPreferences? =
        ctx?.getSharedPreferences(FLAGS_PREFS, Context.MODE_PRIVATE)

    /** Remembers that the user wants the VPN connected (survives process death). */
    private fun setDesiredConnected(value: Boolean) {
        flagsPrefs()?.edit()?.putBoolean(KEY_DESIRED_CONNECTED, value)?.apply()
    }

    private fun getDesiredConnected(): Boolean =
        flagsPrefs()?.getBoolean(KEY_DESIRED_CONNECTED, false) ?: false

    /** Port of the running in-process core, so a recreated Flutter engine can re-attach. */
    private fun getGrpcPort(): Int = flagsPrefs()?.getInt(KEY_GRPC_PORT, 0) ?: 0

    private fun areNotificationsEnabled(): Boolean {
        val c = ctx ?: return true
        return runCatching {
            c.getSystemService(NotificationManager::class.java)?.areNotificationsEnabled() ?: true
        }.getOrDefault(true)
    }

    private fun launchSystem(intent: Intent): Boolean {
        val c = ctx ?: return false
        return runCatching {
            val act = activity
            if (act != null) {
                act.startActivity(intent)
            } else {
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                c.startActivity(intent)
            }
            true
        }.getOrDefault(false)
    }

    private fun openNotificationSettings(): Boolean {
        val c = ctx ?: return false
        val pkg = c.packageName
        val candidates = listOf(
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, pkg),
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$pkg")),
        )
        for (intent in candidates) {
            if (launchSystem(intent)) return true
        }
        return false
    }

    private fun openAppDetailsSettings(): Boolean {
        val c = ctx ?: return false
        return launchSystem(
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:${c.packageName}")),
        )
    }

    /**
     * Opens the background-activity / auto-start manager of the current ROM
     * when it exposes one (Xiaomi MIUI/HyperOS, realme/OPPO/OnePlus, vivo,
     * Huawei/Honor), otherwise the app's system details page (Samsung One UI:
     * Battery → background activity / "Не выгружать"; realme UI: Battery →
     * allow background activity + Auto-start).
     */
    private fun openAutoStartSettings(): Boolean {
        val c = ctx ?: return false
        val pkg = c.packageName
        val candidates = listOf(
            // Xiaomi / Redmi / POCO — MIUI and HyperOS.
            Intent().setComponent(ComponentName("com.miui.securitycenter", "com.miui.permcenter.autostart.AutoStartManagementActivity")),
            // realme / OPPO / OnePlus — ColorOS / realme UI / OxygenOS.
            Intent().setComponent(ComponentName("com.coloros.safecenter", "com.coloros.safecenter.permission.startup.StartupAppListActivity")),
            Intent().setComponent(ComponentName("com.oplus.safecenter", "com.oplus.safecenter.permission.startup.StartupAppListActivity")),
            Intent().setComponent(ComponentName("com.coloros.safecenter", "com.coloros.safecenter.startupapp.StartupAppListActivity")),
            Intent().setComponent(ComponentName("com.oplus.safecenter", "com.oplus.safecenter.startupapp.StartupAppListActivity")),
            // vivo / iQOO.
            Intent().setComponent(ComponentName("com.iqoo.secure", "com.iqoo.secure.ui.phoneoptimize.AddWhiteListActivity")),
            Intent().setComponent(ComponentName("com.vivo.permissionmanager", "com.vivo.permissionmanager.activity.BgStartUpManagerActivity")),
            Intent().setComponent(ComponentName("com.iqoo.secure", "com.iqoo.secure.safeguard.SoftPermissionDetailActivity"))
                .putExtra("packagename", pkg)
                .putExtra("packageName", pkg),
            // Huawei / Honor.
            Intent().setComponent(ComponentName("com.huawei.systemmanager", "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity")),
            Intent().setComponent(ComponentName("com.huawei.systemmanager", "com.huawei.systemmanager.appcontrol.activity.StartupAppControlActivity")),
            Intent().setComponent(ComponentName("com.huawei.systemmanager", "com.huawei.systemmanager.optimize.process.ProtectActivity")),
        )
        for (baseIntent in candidates) {
            val intent = Intent(baseIntent)
                .putExtra("packageName", pkg)
                .putExtra("pkg", pkg)
            if (launchSystem(intent)) {
                Log.i(TAG, "opened OEM auto-start manager ${intent.component}")
                return true
            }
        }
        Log.i(TAG, "auto-start manager not available; opening app details")
        return openAppDetailsSettings()
    }

    // ------------------------------------------------------------------ Always-on VPN

    private fun isAlwaysOnVpnEnabled(): Boolean {
        val c = ctx ?: return false
        return runCatching {
            Settings.Secure.getString(c.contentResolver, "always_on_vpn_app") == c.packageName
        }.getOrDefault(false)
    }

    private fun openVpnSettings(): Boolean {
        val c = ctx ?: return false
        val candidates = listOf(
            Intent(Settings.ACTION_VPN_SETTINGS),
            Intent(Settings.ACTION_WIRELESS_SETTINGS),
            Intent(Settings.ACTION_SETTINGS),
        )
        for (intent in candidates) {
            if (launchSystem(intent)) return true
        }
        return false
    }

    private fun openExternalUrl(url: String?): Boolean {
        val c = ctx ?: return false
        if (url.isNullOrBlank()) return false
        return runCatching {
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            c.startActivity(intent)
            true
        }.getOrDefault(false)
    }

    /// Starts a system DownloadManager download for a private APK.  The server
    /// may serve .apk as text/plain (then a browser opens the binary as code);
    /// DownloadManager saves it under the requested APK filename and shows its
    /// own progress/completed notification.
    private fun downloadUpdate(args: Map<*, *>?): Boolean {
        val c = ctx ?: return false
        val url = args?.get("url")?.toString()?.trim().orEmpty()
        if (!url.startsWith("https://") && !url.startsWith("http://")) return false
        val fileName = args?.get("fileName")?.toString()?.trim()
            ?.takeIf { it.isNotEmpty() }
            ?: "MA-Proxy-Private-update.apk"
        val title = args?.get("title")?.toString()?.trim()
            ?.takeIf { it.isNotEmpty() }
            ?: "MA Proxy Private update"
        return runCatching {
            val dm = c.getSystemService(Context.DOWNLOAD_SERVICE) as DownloadManager
            val request = DownloadManager.Request(Uri.parse(url))
                .setTitle(title)
                .setDescription(fileName)
                .setMimeType("application/vnd.android.package-archive")
                .setAllowedOverMetered(true)
                .setAllowedOverRoaming(true)
                .setNotificationVisibility(
                    DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED
                )
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                // Android 10+: scoped storage lets DownloadManager write the
                // APK directly to the public Downloads folder, where it is
                // visible in My Files without extra storage permissions.
                request.setDestinationInExternalPublicDir(
                    Environment.DIRECTORY_DOWNLOADS,
                    fileName,
                )
            } else {
                val dir = c.getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS)
                if (dir != null) {
                    val old = File(dir, fileName)
                    if (old.exists()) old.delete()
                }
                request.setDestinationInExternalFilesDir(
                    c,
                    Environment.DIRECTORY_DOWNLOADS,
                    fileName,
                )
            }
            request.addRequestHeader("User-Agent", "MAProxy/1.0")
            dm.enqueue(request)
            true
        }.getOrDefault(false)
    }

    private fun showBackgroundCheckNotification(args: Map<*, *>?): Boolean {
        val c = ctx ?: return false
        val title = args?.get("title")?.toString()?.trim().orEmpty().ifEmpty { "MA Proxy" }
        val body = args?.get("body")?.toString()?.trim().orEmpty()
        if (body.isEmpty()) return false
        return runCatching {
            val nm = c.getSystemService(NotificationManager::class.java)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                nm.getNotificationChannel(BACKGROUND_CHANNEL_ID) == null
            ) {
                val channel = NotificationChannel(
                    BACKGROUND_CHANNEL_ID,
                    "MA Proxy background checks",
                    NotificationManager.IMPORTANCE_DEFAULT,
                ).apply {
                    description = "Background work, battery optimization and notification checks"
                }
                nm.createNotificationChannel(channel)
            }
            val contentIntent = PendingIntent.getActivity(
                c,
                2,
                Intent(c, MainActivity::class.java).addFlags(
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
                ),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
            val builder =
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    Notification.Builder(c, BACKGROUND_CHANNEL_ID)
                } else {
                    @Suppress("DEPRECATION")
                    Notification.Builder(c)
                }
            val notification = builder
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(Notification.BigTextStyle().bigText(body))
                .setSmallIcon(R.drawable.ic_stat_logo)
                .setColor(0xFF2F7BFF.toInt())
                .setAutoCancel(true)
                .setContentIntent(contentIntent)
                .setCategory(Notification.CATEGORY_STATUS)
                .build()
            nm.notify(BACKGROUND_NOTIF_ID, notification)
            true
        }.getOrDefault(false)
    }

    // ------------------------------------------------------------------ misc

    private fun appVersionString(): String {
        val c = ctx ?: return "1.0.0"
        return runCatching {
            c.packageManager.getPackageInfo(c.packageName, 0).versionName ?: "1.0.0"
        }.getOrDefault("1.0.0")
    }

}
