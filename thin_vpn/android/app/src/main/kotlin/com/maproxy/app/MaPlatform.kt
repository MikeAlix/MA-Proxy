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
import com.hiddify.core.libbox.AutoRedirectHandler
import com.hiddify.core.libbox.AutoRedirectSession
import com.hiddify.core.libbox.BridgeOptions
import com.hiddify.core.libbox.BridgeSession
import com.hiddify.core.libbox.ConnectionOwner
import com.hiddify.core.libbox.ExchangeContext
import com.hiddify.core.libbox.Func
import com.hiddify.core.libbox.InterfaceUpdateListener
import com.hiddify.core.libbox.Libbox
import com.hiddify.core.libbox.LocalDNSTransport
import com.hiddify.core.libbox.NeighborUpdateListener
import com.hiddify.core.libbox.NetworkInterface as LibboxNetworkInterface
import com.hiddify.core.libbox.NetworkInterfaceIterator
import com.hiddify.core.libbox.Notification as CoreNotification
import com.hiddify.core.libbox.PlatformInterface
import com.hiddify.core.libbox.PlatformUser
import com.hiddify.core.libbox.RoutePrefix
import com.hiddify.core.libbox.ShellSession
import com.hiddify.core.libbox.StringIterator
import com.hiddify.core.libbox.TunOptions
import com.hiddify.core.libbox.WIFIState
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
 * The core is started once per engine session with `Mobile.setup(mode = 3 /* insecure */, ...,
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
        return service.openTun(options)
    }

    override fun autoDetectInterfaceControl(fd: Int) {
        val service = MaVpnService.instance
        if (service == null || !service.protectSocket(fd)) {
            Log.w(TAG, "protect($fd) failed")
        }
    }

    override fun usePlatformAutoDetectInterfaceControl(): Boolean = true

    // ------------------------------------------------------------ interfaces / default network

    override fun startDefaultInterfaceMonitor(listener: InterfaceUpdateListener) {
        monitor.setListener(listener)
    }

    override fun closeDefaultInterfaceMonitor(listener: InterfaceUpdateListener) {
        monitor.setListener(null)
    }

    override fun getInterfaces(): NetworkInterfaceIterator {
        val cm = connectivity
        val javaInterfaces = runCatching {
            JavaNetworkInterface.getNetworkInterfaces()?.toList() ?: emptyList()
        }.getOrDefault(emptyList())
        val result = mutableListOf<LibboxNetworkInterface>()
        val networks = runCatching { cm.allNetworks }.getOrDefault(emptyArray())
        for (network in networks) {
            val link = runCatching { cm.getLinkProperties(network) }.getOrNull() ?: continue
            val caps = runCatching { cm.getNetworkCapabilities(network) }.getOrNull() ?: continue
            val iface = LibboxNetworkInterface()
            iface.name = link.interfaceName ?: continue
            val javaIface = javaInterfaces.find { it.name == iface.name } ?: continue
            iface.dnsServer = StringArray(link.dnsServers.mapNotNull { it.hostAddress }.iterator())
            iface.type = when {
                caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) -> Libbox.InterfaceTypeWIFI
                caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) -> Libbox.InterfaceTypeCellular
                caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) -> Libbox.InterfaceTypeEthernet
                else -> Libbox.InterfaceTypeOther
            }
            iface.index = javaIface.index
            runCatching { iface.mtu = javaIface.mtu }
            iface.addresses = StringArray(javaIface.interfaceAddresses.map { it.toPrefix() }.iterator())
            var flags = 0
            if (caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)) {
                flags = OsConstants.IFF_UP or OsConstants.IFF_RUNNING
            }
            if (javaIface.isLoopback) flags = flags or OsConstants.IFF_LOOPBACK
            if (javaIface.isPointToPoint) flags = flags or OsConstants.IFF_POINTOPOINT
            if (javaIface.supportsMulticast()) flags = flags or OsConstants.IFF_MULTICAST
            iface.flags = flags
            iface.metered = !caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED)
            result.add(iface)
        }
        return InterfaceArray(result.iterator())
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
        val owner = ConnectionOwner()
        owner.userId = uid
        if (uid != android.os.Process.INVALID_UID) {
            val packages = appContext.packageManager.getPackagesForUid(uid)
            owner.userName = packages?.firstOrNull() ?: ""
            owner.setAndroidPackageNames(StringArray(packages.orEmpty().iterator()))
        }
        return owner
    }

    // ------------------------------------------------------------ DNS / certificates / misc

    override fun localDNSTransport(): LocalDNSTransport = MaLocalResolver

    override fun systemCertificates(): StringIterator {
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
        return StringArray(certs.iterator())
    }

    override fun readWIFIState(): WIFIState? = null
    override fun includeAllNetworks(): Boolean = false
    override fun underNetworkExtension(): Boolean = false
    override fun underAppStore(): Boolean = false
    override fun clearDNSCache() {}
    override fun registerMyInterface(name: String?) {}
    override fun startNeighborMonitor(listener: NeighborUpdateListener?) {}
    override fun closeNeighborMonitor(listener: NeighborUpdateListener?) {}
    override fun usePlatformShell(): Boolean = false
    override fun checkPlatformShell() = error("platform shell not supported")
    override fun openShellSession(
        user: PlatformUser?,
        command: String?,
        environ: StringIterator?,
        term: String?,
        rows: Int,
        cols: Int,
    ): ShellSession = error("platform shell not supported")
    override fun lookupUser(username: String?): PlatformUser = error("platform shell not supported")
    override fun lookupSFTPServer(): String = error("not supported")
    override fun readSystemSSHHostKey(): String = error("not supported")
    override fun usePlatformBridge(): Boolean = false
    override fun createBridge(options: BridgeOptions?): BridgeSession = error("platform bridge not supported")
    override fun usePlatformAutoRedirect(): Boolean = false
    override fun createAutoRedirect(options: ByteArray?, handler: AutoRedirectHandler?): AutoRedirectSession =
        error("platform auto redirect not supported")

    override fun tailscaleHostname(): String =
        android.provider.Settings.Global.getString(
            appContext.contentResolver,
            android.provider.Settings.Global.DEVICE_NAME,
        )?.takeIf { it.isNotBlank() }
            ?: "${Build.MANUFACTURER} ${Build.MODEL}"

    override fun sendNotification(notification: CoreNotification?) {}
    override fun cancelNotification(identifier: String?, typeID: Int) {}

    // ------------------------------------------------------------ helpers

    private fun RoutePrefix.toIpPrefix(): IpPrefix =
        IpPrefix(InetAddress.getByName(address()), prefix())

    private fun InterfaceAddress.toPrefix(): String = if (address is Inet6Address) {
        "${Inet6Address.getByAddress(address.address).hostAddress}/$networkPrefixLength"
    } else {
        "${address.hostAddress}/$networkPrefixLength"
    }

    class InterfaceArray(
        private val iterator: Iterator<LibboxNetworkInterface>,
    ) : NetworkInterfaceIterator {
        override fun hasNext(): Boolean = iterator.hasNext()
        override fun next(): LibboxNetworkInterface = iterator.next()
    }

    class StringArray(private val iterator: Iterator<String>) : StringIterator {
        override fun len(): Int = 0
        override fun hasNext(): Boolean = iterator.hasNext()
        override fun next(): String = iterator.next()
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
    private var listener: InterfaceUpdateListener? = null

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
    fun setListener(l: InterfaceUpdateListener?) {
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

    override fun exchange(ctx: ExchangeContext, message: ByteArray) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            runCatching { ctx.errorCode(RCODE_SERVFAIL) }
            return
        }
        val network = runCatching { connectivity.activeNetwork }.getOrNull()
        if (network == null) {
            runCatching { ctx.errorCode(RCODE_SERVFAIL) }
            return
        }
        val latch = CountDownLatch(1)
        val signal = CancellationSignal()
        val done = AtomicBoolean(false)
        try {
            ctx.onCancel(Func {
                runCatching { signal.cancel() }
                if (done.compareAndSet(false, true)) latch.countDown()
            })
        } catch (_: Throwable) {
        }
        val callback = object : DnsResolver.Callback<ByteArray> {
            override fun onAnswer(answer: ByteArray, rcode: Int) {
                if (!done.compareAndSet(false, true)) return
                try {
                    if (rcode == 0) ctx.rawSuccess(answer) else ctx.errorCode(rcode)
                } catch (e: Throwable) {
                    Log.w(TAG, "rawSuccess/errorCode failed", e)
                } finally {
                    latch.countDown()
                }
            }

            override fun onError(error: DnsResolver.DnsException) {
                if (!done.compareAndSet(false, true)) return
                try {
                    val cause = error.cause
                    if (cause is ErrnoException) ctx.errnoCode(cause.errno) else ctx.errorCode(RCODE_SERVFAIL)
                } catch (e: Throwable) {
                    Log.w(TAG, "errnoCode failed", e)
                } finally {
                    latch.countDown()
                }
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
            if (done.compareAndSet(false, true)) {
                runCatching { ctx.errorCode(RCODE_SERVFAIL) }
            }
        }
    }

    @Suppress("DEPRECATION")
    override fun lookup(ctx: ExchangeContext, network: String, domain: String) {
        val active = runCatching { connectivity.activeNetwork }.getOrNull()
        if (active == null) {
            runCatching { ctx.errorCode(RCODE_SERVFAIL) }
            return
        }
        try {
            val addresses = active.getAllByName(domain)
            if (addresses.isEmpty()) {
                ctx.errorCode(RCODE_NXDOMAIN)
            } else {
                ctx.success(addresses.joinToString("\n") { it.hostAddress ?: "" })
            }
        } catch (e: UnknownHostException) {
            runCatching { ctx.errorCode(RCODE_NXDOMAIN) }
        } catch (e: Throwable) {
            runCatching { ctx.errorCode(RCODE_SERVFAIL) }
        }
    }
}
