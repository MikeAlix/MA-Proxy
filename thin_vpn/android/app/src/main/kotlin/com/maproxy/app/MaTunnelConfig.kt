package com.maproxy.app

/** Engine-independent route prefix used by the Android TUN builder. */
data class MaRoute(val address: String, val prefix: Int)

/**
 * Engine-independent description of the TUN the application VpnService should open.
 *
 * The Hiddify platform adapter maps Hiddify's TunOptions into this type; another
 * core can produce the same description without touching MaVpnService.
 */
data class MaTunnelConfig(
    val mtu: Int,
    val inet4Address: List<MaRoute>,
    val inet6Address: List<MaRoute>,
    val useDns: Boolean,
    val dnsServerAddress: List<String>,
    val autoRoute: Boolean,
    val inet4RouteAddress: List<MaRoute>,
    val inet6RouteAddress: List<MaRoute>,
    val inet4RouteExcludeAddress: List<MaRoute>,
    val inet6RouteExcludeAddress: List<MaRoute>,
    val inet4RouteRange: List<MaRoute>,
    val inet6RouteRange: List<MaRoute>,
    val includePackage: List<String>,
    val excludePackage: List<String>,
    val httpProxyEnabled: Boolean,
    val httpProxyServer: String,
    val httpProxyServerPort: Int,
)
