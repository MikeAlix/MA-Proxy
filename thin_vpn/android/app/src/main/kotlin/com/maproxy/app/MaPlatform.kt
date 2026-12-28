package com.maproxy.app

import android.annotation.SuppressLint
import android.content.Context
import android.net.ConnectivityManager
import android.net.DnsResolver
import android.net.IpPrefix
import android.net.Network
import android.net.NetworkCapabilities
import android.os.Build
import android.os.CancellationSignal
import android.os.Handler
import android.os.HandlerThread
import android.system.ErrnoException
import android.system.OsConstants
import android.util.Log
import com.hiddify.core.AutoRedirectHandlerRef
import com.hiddify.core.AutoRedirectSession
import com.hiddify.core.BridgeOptions
import com.hiddify.core.BridgeSession
import com.hiddify.core.ConnectionOwner
import com.hiddify.core.DNSModeDisabled
import com.hiddify.core.InterfaceTypeCellular
import com.hiddify.core.InterfaceTypeEthernet
import com.hiddify.core.InterfaceTypeOther
import com.hiddify.core.InterfaceTypeWIFI
import com.hiddify.core.InterfaceUpdateListenerRef
import com.hiddify.core.LocalDNSExchangeResult
import com.hiddify.core.LocalDNSLookupResult
import com.hiddify.core.LocalDNSTransport
import com.hiddify.core.NeighborUpdateListenerRef
import com.hiddify.core.NetworkInterface as LibboxNetworkInterface
import com.hiddify.core.Notification as CoreNotification
import com.hiddify.core.PlatformInterface
import com.hiddify.core.PlatformUser
import com.hiddify.core.RoutePrefix
import com.hiddify.core.ShellSession
import com.hiddify.core.TunOptions
import com.hiddify.core.WIFIState
import java.net.Inet6Address
import java.net.InetAddress
import java.net.InetSocketAddress
import java.net.InterfaceAddress
import java.net.NetworkInterface as JavaNetworkInterface
import java.net.UnknownHostException
import java.security.KeyStore
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Android [PlatformInterface] for MA Proxy's in-process Hiddify core.
 *
 * The core is started once per engine session with `setupWithPlatform(SetupOptions(mode = 3 /* insecure */, ...),
 * platformInterface = MaPlatform)`. It is a single process-global core; the platform interface
 * lets it open the TUN (`openTun`) and protect its own sockets (`autoDetectInterfaceControl`).
 * Both calls are delegated to the live [MaVpnService] instance (same process), which owns the
 * `VpnService` consent and the `VpnService.Builder`.
 */
object MaPlatform : PlatformInterface {
    private const val TAG = "MaPlatform"

    lateinit var appContext: Context
        private set

    private val connectivity: ConnectivityManager
        get() = appContext.getSystemService(ConnectivityManager::class.java)

    private val monitor = MaNetworkMonitor()

    fun init(context: Context) {
        appContext = context.applicationContext
    }

    fun release() {
        monitor.setListener(null)
    }

    // ------------------------------------------------------------ TUN / socket protection

    override fun openTun(options: TunOptions): Int {
        val service = MaVpnService.instance
            ?: error("android: VPN service is not running (no VpnService for the TUN)")
        fun route(value: RoutePrefix): MaRoute = MaRoute(value.address, value.prefix)
        val tunnel = MaTunnelConfig(
            mtu = options.mtu,
            inet4Address = options.inet4Address.map(::route),
            inet6Address = options.inet6Address.map(::route),
            useDns = options.dnsMode != DNSModeDisabled,
            dnsServerAddress = options.dnsServerAddress,
            autoRoute = options.autoRoute,
            inet4RouteAddress = options.inet4RouteAddress.map(::route),
            inet6RouteAddress = options.inet6RouteAddress.map(::route),
            inet4RouteExcludeAddress = options.inet4RouteExcludeAddress.map(::route),
            inet6RouteExcludeAddress = options.inet6RouteExcludeAddress.map(::route),
            inet4RouteRange = options.inet4RouteRange.map(::route),
            inet6RouteRange = options.inet6RouteRange.map(::route),
            includePackage = options.includePackage,
            excludePackage = options.excludePackage,
            httpProxyEnabled = options.httpProxyEnabled,
            httpProxyServer = options.httpProxyServer,
            httpProxyServerPort = options.httpProxyServerPort,
        )
        return service.openTun(tunnel)
    }

    override fun autoDetectInterfaceControl(fd: Int) {
        val service = MaVpnService.instance
        if (service == null || !service.protectSocket(fd)) {
            Log.w(TAG, "protect($fd) failed")
        }
    }

    override fun usePlatformAutoDetectInterfaceControl(): Boolean = true

    // ------------------------------------------------------------ interfaces / default network

    override fun startDefaultInterfaceMonitor(listener: InterfaceUpdateListenerRef?) {
        monitor.setListener(listener)
    }

    override fun closeDefaultInterfaceMonitor(listener: InterfaceUpdateListenerRef?) {
        monitor.setListener(null)
    }

    override fun getInterfaces(): List<LibboxNetworkInterface> {
        val cm = connectivity
        val javaInterfaces = runCatching {
            JavaNetworkInterface.getNetworkInterfaces()?.toList() ?: emptyList()
        }.getOrDefault(emptyList())
        val result = mutableListOf<LibboxNetworkInterface>()
        val networks = runCatching { cm.allNetworks }.getOrDefault(emptyArray())
        for (network in networks) {
            val link = runCatching { cm.getLinkProperties(network) }.getOrNull() ?: continue
            val caps = runCatching { cm.getNetworkCapabilities(network) }.getOrNull() ?: continue
            val name = link.interfaceName ?: continue
            val javaIface = javaInterfaces.find { it.name == name } ?: continue
            val type = when {
                caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) -> InterfaceTypeWIFI
                caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) -> InterfaceTypeCellular
                caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) -> InterfaceTypeEthernet
                else -> InterfaceTypeOther
            }
            var flags = 0
            if (caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)) {
                flags = OsConstants.IFF_UP or OsConstants.IFF_RUNNING
            }
            if (javaIface.isLoopback) flags = flags or OsConstants.IFF_LOOPBACK
            if (javaIface.isPointToPoint) flags = flags or OsConstants.IFF_POINTOPOINT
            if (javaIface.supportsMulticast()) flags = flags or OsConstants.IFF_MULTICAST
            val addresses = javaIface.interfaceAddresses.map { it.toPrefix() }
            val dnsServers = link.dnsServers.mapNotNull { it.hostAddress }
            val metered = !caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED)
            val mtu = runCatching { javaIface.mtu }.getOrDefault(1500)
            result.add(
                LibboxNetworkInterface(
                    javaIface.index,
                    mtu,
                    name,
                    addresses,
                    flags,
                    type,
                    dnsServers,
                    emptyList(),
                    emptyList(),
                    metered,
                )
            )
        }
        return result
    }

    // ------------------------------------------------------------ process / uid lookup

    @SuppressLint("NewApi")
    override fun findConnectionOwner(
        ipProtocol: Int,
        sourceAddress: String,
        sourcePort: Int,
        destinationAddress: String,
        destinationPort: Int,
    ): ConnectionOwner {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) error("android: findConnectionOwner needs API 29")
        val uid = connectivity.getConnectionOwnerUid(
            ipProtocol,
            InetSocketAddress(sourceAddress, sourcePort),
            InetSocketAddress(destinationAddress, destinationPort),
        )
        val packages = if (uid != android.os.Process.INVALID_UID) {
            appContext.packageManager.getPackagesForUid(uid)?.toList().orEmpty()
        } else {
            emptyList()
        }
        return ConnectionOwner(
            uid,
            packages.firstOrNull() ?: "",
            "",
            emptyList(),
            packages,
        )
    }

    // ------------------------------------------------------------ DNS / certificates / misc

    override fun localDNSTransport(): LocalDNSTransport = MaLocalResolver

    override fun systemCertificates(): List<String> {
        val certs = mutableListOf<String>()
        try {
            val ks = KeyStore.getInstance("AndroidCAStore")
            ks.load(null, null)
            val aliases = ks.aliases()
            while (aliases.hasMoreElements()) {
                val cert = ks.getCertificate(aliases.nextElement()) ?: continue
                val b64 = android.util.Base64.encodeToString(cert.encoded, android.util.Base64.NO_WRAP)
                certs.add("-----BEGIN CERTIFICATE-----\n$b64\n-----END CERTIFICATE-----")
            }
        } catch (e: Exception) {
            Log.w(TAG, "systemCertificates failed", e)
        }
        return certs
    }

    override fun readWIFIState(): WIFIState = WIFIState("", "")
    override fun includeAllNetworks(): Boolean = false
    override fun underNetworkExtension(): Boolean = false
    override fun underAppStore(): Boolean = false
    override fun clearDNSCache() {}
    override fun registerMyInterface(name: String) {}
    override fun startNeighborMonitor(listener: NeighborUpdateListenerRef?) {}
    override fun closeNeighborMonitor(listener: NeighborUpdateListenerRef?) {}
    override fun usePlatformShell(): Boolean = false
    override fun checkPlatformShell() = error("platform shell not supported")
    override fun openShellSession(
        user: PlatformUser,
        command: String,
        environ: List<String>,
        term: String,
        rows: Int,
        cols: Int,
    ): ShellSession = error("platform shell not supported")
    override fun lookupUser(username: String): PlatformUser = error("platform shell not supported")
    override fun lookupSFTPServer(): String = error("not supported")
    override fun readSystemSSHHostKey(): String = error("not supported")
    override fun usePlatformBridge(): Boolean = false
    override fun createBridge(options: BridgeOptions): BridgeSession = error("platform bridge not supported")
    override fun usePlatformAutoRedirect(): Boolean = false
    override fun createAutoRedirect(options: ByteArray, handler: AutoRedirectHandlerRef?): AutoRedirectSession? =
        error("platform auto redirect not supported")

    override fun tailscaleHostname(): String =
        android.provider.Settings.Global.getString(
            appContext.contentResolver,
            android.provider.Settings.Global.DEVICE_NAME,
        )?.takeIf { it.isNotBlank() }
            ?: "${Build.MANUFACTURER} ${Build.MODEL}"

    override fun sendNotification(notification: CoreNotification) {}
    override fun cancelNotification(identifier: String, typeID: Int) {}

    // ------------------------------------------------------------ helpers

    private fun RoutePrefix.toIpPrefix(): IpPrefix =
        IpPrefix(InetAddress.getByName(address), prefix)

    private fun InterfaceAddress.toPrefix(): String = if (address is Inet6Address) {
        "${Inet6Address.getByAddress(address.address).hostAddress}/$networkPrefixLength"
    } else {
        "${address.hostAddress}/$networkPrefixLength"
    }

}

/**
 * Tells the core which interface is the device's default network (the job of Hiddify's
 * `DefaultNetworkMonitor`). `registerDefaultNetworkCallback` needs API 24, our minSdk.
 */
class MaNetworkMonitor {
    private val connectivity: ConnectivityManager
        get() = MaPlatform.appContext.getSystemService(ConnectivityManager::class.java)

    @Volatile
    private var listener: InterfaceUpdateListenerRef? = null

    @Volatile
    private var registered = false

    private var thread: HandlerThread? = null
    private var handler: Handler? = null

    private val callback = object : ConnectivityManager.NetworkCallback() {
        override fun onAvailable(network: Network) = push(network)
        override fun onCapabilitiesChanged(network: Network, capabilities: NetworkCapabilities) = push(network)
        override fun onLost(network: Network) {
            listener?.updateDefaultInterface("", -1, false, false)
        }
    }

    private fun push(network: Network) {
        val l = listener ?: return
        val name = runCatching { connectivity.getLinkProperties(network)?.interfaceName }.getOrNull() ?: return
        val index = runCatching { JavaNetworkInterface.getByName(name)?.index }.getOrNull() ?: -1
        if (index >= 0) l.updateDefaultInterface(name, index, false, false)
    }

    @Synchronized
    fun setListener(l: InterfaceUpdateListenerRef?) {
        listener = l
        if (l == null) {
            unregister()
        } else {
            register()
            runCatching { connectivity.activeNetwork }.getOrNull()?.let { push(it) }
        }
    }

    private fun register() {
        if (registered) return
        val t = HandlerThread("maproxy-netmon").also { it.start() }
        thread = t
        val h = Handler(t.looper)
        handler = h
        runCatching {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                connectivity.registerDefaultNetworkCallback(callback, h)
            } else {
                connectivity.registerDefaultNetworkCallback(callback)
            }
            registered = true
        }.onFailure { Log.w("MaNetworkMonitor", "registerDefaultNetworkCallback failed", it) }
    }

    private fun unregister() {
        if (registered) {
            runCatching { connectivity.unregisterNetworkCallback(callback) }
            registered = false
        }
        thread?.quitSafely()
        thread = null
        handler = null
    }
}

/**
 * Local DNS transport for the core's `direct-dns-address: local` (Hiddify's `LocalResolver`
 * equivalent without kotlinx-coroutines). Raw queries use `DnsResolver.rawQuery` on the active
 * network (API 29+); name lookups use `Network.getAllByName`. Go calls these from its own
 * threads; the wait ends on timeout or when the core cancels the exchange.
 */
object MaLocalResolver : LocalDNSTransport {
    private const val TAG = "MaLocalResolver"
    private const val RCODE_NXDOMAIN = 3
    private const val RCODE_SERVFAIL = 2
    private const val TIMEOUT_SECONDS = 12L

    private val executor = Executors.newCachedThreadPool { r ->
        Thread(r, "maproxy-dns").apply { isDaemon = true }
    }

    private val connectivity: ConnectivityManager
        get() = MaPlatform.appContext.getSystemService(ConnectivityManager::class.java)

    override fun raw(): Boolean = Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q

    override suspend fun exchange(message: ByteArray): LocalDNSExchangeResult {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            return LocalDNSExchangeResult(ByteArray(0), RCODE_SERVFAIL, 0)
        }
        val network = runCatching { connectivity.activeNetwork }.getOrNull()
            ?: return LocalDNSExchangeResult(ByteArray(0), RCODE_SERVFAIL, 0)
        val latch = CountDownLatch(1)
        val signal = CancellationSignal()
        val done = AtomicBoolean(false)
        var result = LocalDNSExchangeResult(ByteArray(0), RCODE_SERVFAIL, 0)
        val callback = object : DnsResolver.Callback<ByteArray> {
            override fun onAnswer(answer: ByteArray, rcode: Int) {
                if (!done.compareAndSet(false, true)) return
                result = LocalDNSExchangeResult(answer, rcode, 0)
                latch.countDown()
            }

            override fun onError(error: DnsResolver.DnsException) {
                if (!done.compareAndSet(false, true)) return
                val errno = (error.cause as? ErrnoException)?.errno ?: 0
                result = LocalDNSExchangeResult(ByteArray(0), RCODE_SERVFAIL, errno)
                latch.countDown()
            }
        }
        try {
            DnsResolver.getInstance().rawQuery(
                network,
                message,
                DnsResolver.FLAG_NO_RETRY,
                executor,
                signal,
                callback,
            )
            if (!latch.await(TIMEOUT_SECONDS, TimeUnit.SECONDS)) {
                runCatching { signal.cancel() }
            }
        } catch (e: Throwable) {
            Log.w(TAG, "DnsResolver.rawQuery failed", e)
        }
        return result
    }

    @Suppress("DEPRECATION")
    override suspend fun lookup(network: String, domain: String): LocalDNSLookupResult {
        val active = runCatching { connectivity.activeNetwork }.getOrNull()
            ?: return LocalDNSLookupResult(emptyList(), RCODE_SERVFAIL, 0)
        return try {
            val addresses = active.getAllByName(domain)
            if (addresses.isEmpty()) {
                LocalDNSLookupResult(emptyList(), RCODE_NXDOMAIN, 0)
            } else {
                LocalDNSLookupResult(addresses.mapNotNull { it.hostAddress }, 0, 0)
            }
        } catch (e: UnknownHostException) {
            LocalDNSLookupResult(emptyList(), RCODE_NXDOMAIN, 0)
        } catch (e: Throwable) {
            LocalDNSLookupResult(emptyList(), RCODE_SERVFAIL, 0)
        }
    }
}
