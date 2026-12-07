package com.zmc.ipsubnetcalculator.model

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.withContext
import java.net.InetSocketAddress
import java.net.Socket

/** 移植自 HarmonyOS TcpPing.ets */

data class PingResultItem(val seq: Int, val latencyMs: Long)

private suspend fun sleep(ms: Long) {
    delay(ms)
}

class TcpPinger {
    @Volatile
    private var cancelled: Boolean = false

    fun cancel() {
        this.cancelled = true
    }

    suspend fun ping(host: String, port: Int, count: Int, timeoutMs: Int,
        onItem: (item: PingResultItem) -> Unit) {
        this.cancelled = false
        for (seq in 1..count) {
            if (this.cancelled) {
                return
            }
            val startMs = System.currentTimeMillis()
            val ok = probe(host, port, timeoutMs)
            val latencyMs = if (ok) System.currentTimeMillis() - startMs else -1L
            if (this.cancelled) {
                return
            }
            onItem(PingResultItem(seq, latencyMs))
            if (seq < count) {
                sleep(400)
            }
        }
    }

    private suspend fun probe(host: String, port: Int, timeoutMs: Int): Boolean =
        withContext(Dispatchers.IO) {
            val tcp = Socket()
            try {
                tcp.connect(InetSocketAddress(host, port), timeoutMs)
                try {
                    tcp.close()
                } catch (error: Exception) {
                }
                true
            } catch (error: Exception) {
                try {
                    tcp.close()
                } catch (closeError: Exception) {
                }
                false
            }
        }
}
