package com.zmc.ipsubnetcalculator.model

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.net.InetSocketAddress
import java.net.Socket
import java.util.concurrent.atomic.AtomicInteger

/** 移植自 HarmonyOS PortScanner.ets */

data class ScanPortResult(val port: Int, val open: Boolean, val serviceName: String)

val COMMON_SCAN_PORTS: List<Int> =
    listOf(21, 22, 23, 25, 53, 80, 110, 135, 139, 143, 443, 445, 1433, 1521, 3306, 3389,
        5432, 5900, 6379, 8080, 8443, 9200, 27017)

fun getServiceName(port: Int): String {
    if (port == 21) {
        return "FTP"
    }
    if (port == 22) {
        return "SSH"
    }
    if (port == 23) {
        return "Telnet"
    }
    if (port == 25) {
        return "SMTP"
    }
    if (port == 53) {
        return "DNS"
    }
    if (port == 80) {
        return "HTTP"
    }
    if (port == 110) {
        return "POP3"
    }
    if (port == 135) {
        return "RPC"
    }
    if (port == 139) {
        return "NetBIOS"
    }
    if (port == 143) {
        return "IMAP"
    }
    if (port == 443) {
        return "HTTPS"
    }
    if (port == 445) {
        return "SMB"
    }
    if (port == 1433) {
        return "SQL Server"
    }
    if (port == 1521) {
        return "Oracle"
    }
    if (port == 3306) {
        return "MySQL"
    }
    if (port == 3389) {
        return "RDP"
    }
    if (port == 5432) {
        return "PostgreSQL"
    }
    if (port == 5900) {
        return "VNC"
    }
    if (port == 6379) {
        return "Redis"
    }
    if (port == 8080) {
        return "HTTP Alt"
    }
    if (port == 8443) {
        return "HTTPS Alt"
    }
    if (port == 9200) {
        return "Elasticsearch"
    }
    if (port == 27017) {
        return "MongoDB"
    }
    return ""
}

class PortScanner {
    @Volatile
    private var cancelled: Boolean = false

    fun cancel() {
        this.cancelled = true
    }

    suspend fun scan(host: String, ports: List<Int>, timeoutMs: Int, concurrency: Int,
        onProgress: (doneCount: Int, totalCount: Int) -> Unit,
        onPortResult: (result: ScanPortResult) -> Unit) {
        this.cancelled = false
        val nextIndex = AtomicInteger(0)
        val doneCount = AtomicInteger(0)
        val totalCount = ports.size
        coroutineScope {
            val actualConcurrency = minOf(maxOf(concurrency, 1), 32)
            for (i in 0 until actualConcurrency) {
                launch(Dispatchers.IO) {
                    while (!this@PortScanner.cancelled) {
                        val index = nextIndex.getAndIncrement()
                        if (index >= totalCount) {
                            return@launch
                        }
                        val port = ports[index]
                        val open = probePort(host, port, timeoutMs)
                        val done = doneCount.incrementAndGet()
                        onPortResult(ScanPortResult(port, open, getServiceName(port)))
                        onProgress(done, totalCount)
                    }
                }
            }
        }
    }

    private suspend fun probePort(host: String, port: Int, timeoutMs: Int): Boolean =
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
