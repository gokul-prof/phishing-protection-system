package com.phishingprotection.android

import android.content.Context
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.Build
import java.net.Inet4Address
import java.net.InetAddress

data class PrivateDnsInfo(
    val isActive: Boolean,
    val serverName: String?,
)

object PrivateDnsInspector {
    private val FALLBACK_DNS = listOf(
        InetAddress.getByName("1.1.1.1"),
        InetAddress.getByName("8.8.8.8"),
    )

    fun inspectPrivateDns(context: Context): PrivateDnsInfo {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P) {
            return PrivateDnsInfo(isActive = false, serverName = null)
        }
        val cm = context.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
            ?: return PrivateDnsInfo(isActive = false, serverName = null)
        val network = cm.activeNetwork ?: return PrivateDnsInfo(isActive = false, serverName = null)
        val props = cm.getLinkProperties(network) ?: return PrivateDnsInfo(isActive = false, serverName = null)
        return PrivateDnsInfo(
            isActive = props.isPrivateDnsActive,
            serverName = props.privateDnsServerName,
        )
    }

    /**
     * Finds active non-VPN IPv4 DNS servers from underlying physical networks,
     * falling back to 1.1.1.1 and 8.8.8.8 when unavailable.
     */
    fun resolveUpstreamDnsServers(context: Context): List<InetAddress> {
        val cm = context.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
            ?: return FALLBACK_DNS

        val primary = mutableListOf<InetAddress>()
        val secondary = mutableListOf<InetAddress>()
        @Suppress("DEPRECATION")
        for (network in cm.allNetworks) {
            val caps = cm.getNetworkCapabilities(network) ?: continue
            if (caps.hasTransport(NetworkCapabilities.TRANSPORT_VPN)) continue
            if (!caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)) continue
            val props = cm.getLinkProperties(network) ?: continue
            for (addr in props.dnsServers) {
                if (addr !is Inet4Address || addr.isLoopbackAddress) continue
                if (addr.hostAddress == "10.120.0.2") continue
                if (!addr.isSiteLocalAddress) {
                    if (addr !in primary) primary.add(addr)
                } else {
                    if (addr !in secondary) secondary.add(addr)
                }
            }
        }
        val combined = primary + FALLBACK_DNS + secondary
        return combined.distinct()
    }
}
