package com.zmc.ipsubnetcalculator.model

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.net.DatagramPacket
import java.net.DatagramSocket
import java.net.InetSocketAddress
import java.net.SocketTimeoutException

/** 移植自 HarmonyOS UdpTester.ets */

data class UdpResultInfo(val elapsedMs: Long, val replyLength: Int, val replyHex: String,
    val replyText: String, val remoteAddress: String, val remotePort: Int)

fun buildHexPayload(hexText: String): ByteArray? {
    val cleaned = StringBuilder()
    for (ch in hexText) {
        if (ch == ' ' || ch == ':' || ch == '-' || ch == ',' || ch == '\n' || ch == '\r' || ch == '\t') {
            continue
        }
        if ("0123456789abcdefABCDEF".indexOf(ch) < 0) {
            return null
        }
        cleaned.append(ch)
    }
    if (cleaned.isEmpty() || cleaned.length % 2 != 0) {
        return null
    }
    val bytes = ByteArray(cleaned.length / 2)
    for (i in bytes.indices) {
        bytes[i] = cleaned.substring(i * 2, i * 2 + 2).toInt(16).toByte()
    }
    return bytes
}

fun bytesToHexText(bytes: ByteArray): String {
    val result = StringBuilder()
    for (i in bytes.indices) {
        if (i > 0) {
            if (i % 16 == 0) {
                result.append('\n')
            } else {
                result.append(' ')
            }
        }
        val hex = (bytes[i].toInt() and 0xFF).toString(16).uppercase()
        result.append(if (hex.length < 2) "0$hex" else hex)
    }
    return result.toString()
}

fun utf8ToBytes(text: String): ByteArray {
    return text.toByteArray(Charsets.UTF_8)
}

class UdpTester {
    @Volatile
    private var udp: DatagramSocket? = null

    fun cancel() {
        this.closeSocket()
    }

    private fun closeSocket() {
        val udp = this.udp
        this.udp = null
        if (udp !== null) {
            udp.close()
        }
    }

    suspend fun sendAndReceive(host: String, port: Int, payload: ByteArray, timeoutMs: Int,
        localPort: Int): UdpResultInfo = withContext(Dispatchers.IO) {
        this@UdpTester.closeSocket()
        val udp = DatagramSocket(null)
        this@UdpTester.udp = udp
        val startMs = System.currentTimeMillis()
        try {
            udp.bind(InetSocketAddress(localPort))
            udp.soTimeout = timeoutMs
            udp.send(DatagramPacket(payload, payload.size, InetSocketAddress(host, port)))
            val buffer = ByteArray(65535)
            val packet = DatagramPacket(buffer, buffer.size)
            udp.receive(packet)
            val bytes = buffer.copyOf(packet.length)
            UdpResultInfo(
                System.currentTimeMillis() - startMs,
                bytes.size,
                bytesToHexText(bytes),
                String(bytes, Charsets.UTF_8),
                packet.address?.hostAddress ?: "",
                packet.port
            )
        } catch (error: SocketTimeoutException) {
            throw Exception("等待响应超时（${timeoutMs}ms）")
        } catch (error: Exception) {
            if (this@UdpTester.udp !== udp) {
                throw Exception("已取消")
            }
            throw Exception(error.message)
        } finally {
            if (this@UdpTester.udp === udp) {
                this@UdpTester.udp = null
            }
            udp.close()
        }
    }
}
