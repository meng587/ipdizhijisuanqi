package com.zmc.ipsubnetcalculator.model

import android.util.Log
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope

/** 移植自 HarmonyOS StunProbe.ets */

private const val TAG = "StunProbe"

private class StunServerDef(val host: String, val port: Int)

private val STUN_SERVERS: List<StunServerDef> = listOf(
    StunServerDef("stun.cloudflare.com", 3478),
    StunServerDef("stun.chat.bilibili.com", 3478),
    StunServerDef("stun.miwifi.com", 3478),
    StunServerDef("stun.qq.com", 3478)
)

data class StunServerProbeResult(val host: String, val stunIp: String, val errorText: String)

data class StunMultiProbeResult(val servers: List<StunServerProbeResult>, val okCount: Int,
    val distinctIps: List<String>)

private fun buildTransactionId(): ByteArray {
    val txId = ByteArray(12)
    for (i in 0 until 12) {
        txId[i] = (Math.floor(Math.random() * 256)).toInt().toByte()
    }
    return txId
}

private fun buildStunRequest(txId: ByteArray): ByteArray {
    val packet = ByteArray(20)
    packet[0] = 0x00
    packet[1] = 0x01
    packet[2] = 0x00
    packet[3] = 0x00
    packet[4] = 0x21
    packet[5] = 0x12
    packet[6] = 0xA4.toByte()
    packet[7] = 0x42
    for (i in 0 until 12) {
        packet[8 + i] = txId[i]
    }
    return packet
}

private fun parseStunMappedAddress(data: ByteArray, txId: ByteArray): String {
    if (data.size < 20) {
        throw Exception("STUN 响应长度异常")
    }
    val msgType = ((data[0].toInt() and 0xFF) shl 8) or (data[1].toInt() and 0xFF)
    if (msgType != 0x0101) {
        throw Exception("STUN 服务器返回非成功响应")
    }
    for (i in 0 until 12) {
        if (data[8 + i] != txId[i]) {
            throw Exception("STUN 事务 ID 不匹配")
        }
    }
    val msgLen = ((data[2].toInt() and 0xFF) shl 8) or (data[3].toInt() and 0xFF)
    val end = minOf(20 + msgLen, data.size)
    var offset = 20
    var fallback = ""
    while (offset + 4 <= end) {
        val attrType = ((data[offset].toInt() and 0xFF) shl 8) or (data[offset + 1].toInt() and 0xFF)
        val attrLen = ((data[offset + 2].toInt() and 0xFF) shl 8) or (data[offset + 3].toInt() and 0xFF)
        if (attrLen < 0 || offset + 4 + attrLen > end) {
            break
        }
        if (attrType == 0x0020 && attrLen >= 8 && data[offset + 5] == 0x01.toByte()) {
            val a = (data[offset + 8].toInt() and 0xFF) xor 0x21
            val b = (data[offset + 9].toInt() and 0xFF) xor 0x12
            val c = (data[offset + 10].toInt() and 0xFF) xor 0xA4
            val d = (data[offset + 11].toInt() and 0xFF) xor 0x42
            return "$a.$b.$c.$d"
        }
        if (attrType == 0x0001 && attrLen >= 8 && data[offset + 5] == 0x01.toByte() && fallback.isEmpty()) {
            fallback = "${(data[offset + 8].toInt() and 0xFF)}.${(data[offset + 9].toInt() and 0xFF)}" +
                ".${(data[offset + 10].toInt() and 0xFF)}.${(data[offset + 11].toInt() and 0xFF)}"
        }
        var padded = attrLen % 4
        if (padded != 0) {
            padded = 4 - padded
        }
        offset += 4 + attrLen + padded
    }
    if (fallback.isNotEmpty()) {
        return fallback
    }
    throw Exception("STUN 响应中未找到映射地址")
}

private suspend fun probeStunServer(host: String, port: Int): String {
    val dns = resolveDomain(host)
    if (dns.ipv4List.isEmpty()) {
        throw Exception("STUN 服务器域名无 IPv4 解析结果")
    }
    val txId = buildTransactionId()
    val request = buildStunRequest(txId)
    val tester = UdpTester()
    val reply = tester.sendAndReceive(dns.ipv4List[0], port, request, 3000, 0)
    val replyBytes = buildHexPayload(reply.replyHex)
    if (replyBytes == null) {
        throw Exception("STUN 响应解析失败")
    }
    return parseStunMappedAddress(replyBytes, txId)
}

private suspend fun probeOneServer(server: StunServerDef): StunServerProbeResult {
    return try {
        val ip = probeStunServer(server.host, server.port)
        StunServerProbeResult(server.host, ip, "")
    } catch (error: Exception) {
        Log.w(TAG, "${server.host} failed: ${error.message}")
        StunServerProbeResult(server.host, "", error.message ?: "")
    }
}

suspend fun probeStunAllServers(): StunMultiProbeResult = coroutineScope {
    val tasks = STUN_SERVERS.map { server ->
        async(Dispatchers.IO) { probeOneServer(server) }
    }
    val results = tasks.awaitAll()
    var okCount = 0
    val distinct = ArrayList<String>()
    for (result in results) {
        if (result.stunIp.isNotEmpty()) {
            okCount++
            if (!distinct.contains(result.stunIp)) {
                distinct.add(result.stunIp)
            }
        }
    }
    StunMultiProbeResult(results, okCount, distinct)
}
