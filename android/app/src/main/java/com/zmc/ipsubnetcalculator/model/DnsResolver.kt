package com.zmc.ipsubnetcalculator.model

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.net.InetAddress

/** 移植自 HarmonyOS DnsResolver.ets */

data class DnsResult(val ipv4List: List<String>, val ipv6List: List<String>)

suspend fun resolveDomain(host: String): DnsResult {
    val addresses: Array<InetAddress>
    try {
        addresses = withContext(Dispatchers.IO) {
            InetAddress.getAllByName(host)
        }
    } catch (error: Exception) {
        throw Exception("域名无法解析，请检查域名拼写或网络连接（code ${error.message ?: ""}）")
    }
    val ipv4List = ArrayList<String>()
    val ipv6List = ArrayList<String>()
    for (address in addresses) {
        val addressText = address.hostAddress ?: ""
        if (addressText.indexOf(':') >= 0) {
            if (!ipv6List.contains(addressText)) {
                ipv6List.add(addressText)
            }
        } else {
            if (!ipv4List.contains(addressText)) {
                ipv4List.add(addressText)
            }
        }
    }
    return DnsResult(ipv4List, ipv6List)
}
