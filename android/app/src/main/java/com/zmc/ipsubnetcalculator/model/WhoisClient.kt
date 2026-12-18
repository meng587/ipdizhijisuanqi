package com.zmc.ipsubnetcalculator.model

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.ByteArrayOutputStream
import java.net.InetSocketAddress
import java.net.Socket
import java.net.SocketTimeoutException

/** 移植自 HarmonyOS WhoisClient.ets */

private const val DEFAULT_WHOIS_SERVER = "whois.iana.org"
private const val WHOIS_PORT = 43
private const val WHOIS_CONNECT_TIMEOUT_MS = 10000
private const val WHOIS_READ_TIMEOUT_MS = 20000

class WhoisClient {
    @Volatile
    private var cancelled: Boolean = false
    @Volatile
    private var current: Socket? = null

    fun cancel() {
        this.cancelled = true
        val tcp = this.current
        this.current = null
        if (tcp !== null) {
            try {
                tcp.close()
            } catch (error: Exception) {
            }
        }
    }

    suspend fun lookup(query: String, serverOverride: String): String {
        this.cancelled = false
        val override = serverOverride.trim()
        val server = if (override.isNotEmpty()) override else DEFAULT_WHOIS_SERVER
        var result = queryServer(server, query)
        if (this.cancelled) {
            return result
        }
        if (override.isEmpty()) {
            val referral = parseReferral(result)
            if (referral.isNotEmpty() && referral != server) {
                val second = queryServer(referral, query)
                result = "${result}\n\n—— 已转介至 $referral 查询 ——\n\n$second"
            }
        }
        return result
    }

    private fun parseReferral(text: String): String {
        val lines = text.split('\n')
        for (lineRaw in lines) {
            val line = lineRaw.trim()
            val lower = line.lowercase()
            if (!lower.startsWith("whois:")) {
                continue
            }
            val sep = line.indexOf(':')
            val value = line.substring(sep + 1).trim()
            if (value.isNotEmpty() && value.indexOf(' ') < 0) {
                return value
            }
        }
        return ""
    }

    private suspend fun queryServer(server: String, query: String): String =
        withContext(Dispatchers.IO) {
            val tcp = Socket()
            this@WhoisClient.current = tcp
            try {
                tcp.connect(InetSocketAddress(server, WHOIS_PORT), WHOIS_CONNECT_TIMEOUT_MS)
                readUntilClose(tcp, query)
            } catch (error: Exception) {
                if (this@WhoisClient.current === tcp) {
                    this@WhoisClient.current = null
                }
                try {
                    tcp.close()
                } catch (closeError: Exception) {
                }
                throw Exception(error.message)
            }
        }

    private fun readUntilClose(tcp: Socket, query: String): String {
        val deadline = System.currentTimeMillis() + WHOIS_READ_TIMEOUT_MS
        val received = ByteArrayOutputStream()
        try {
            val outputStream = tcp.getOutputStream()
            outputStream.write(("$query\r\n").toByteArray(Charsets.UTF_8))
            outputStream.flush()
            val inputStream = tcp.getInputStream()
            val chunk = ByteArray(4096)
            while (true) {
                val remaining = (deadline - System.currentTimeMillis()).toInt()
                if (remaining <= 0) {
                    return decodeReceived(received)
                }
                tcp.soTimeout = remaining
                val n = inputStream.read(chunk)
                if (n < 0) {
                    return decodeReceived(received)
                }
                if (n > 0) {
                    received.write(chunk, 0, n)
                }
            }
        } catch (error: SocketTimeoutException) {
            return decodeReceived(received)
        } catch (error: Exception) {
            if (this.cancelled || this.current !== tcp) {
                return decodeReceived(received)
            }
            throw Exception(error.message)
        } finally {
            if (this.current === tcp) {
                this.current = null
            }
            try {
                tcp.close()
            } catch (error: Exception) {
            }
        }
    }

    private fun decodeReceived(received: ByteArrayOutputStream): String {
        return String(received.toByteArray(), Charsets.UTF_8)
    }
}
