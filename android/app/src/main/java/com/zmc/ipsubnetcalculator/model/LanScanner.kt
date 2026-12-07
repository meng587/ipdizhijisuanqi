package com.zmc.ipsubnetcalculator.model

import java.net.Inet4Address
import java.net.InetSocketAddress
import java.net.NetworkInterface
import java.net.Socket
import java.net.SocketException
import java.util.concurrent.atomic.AtomicInteger
import java.util.concurrent.atomic.AtomicLong
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** 移植自 HarmonyOS LanScanner.ets */

class LanHostResult(val ip: String, val openPort: Int) {
    val serviceName: String = getServiceName(openPort)
}

class LanSubnetInfo(val ip: String, val prefix: Int)

private val LAN_PROBE_PORTS = listOf(445, 139, 80, 443, 22, 3389, 5555, 8080)

suspend fun getLocalSubnet(): LanSubnetInfo = withContext(Dispatchers.IO) {
    val interfaces: java.util.Enumeration<NetworkInterface>? = try {
        NetworkInterface.getNetworkInterfaces()
    } catch (error: SocketException) {
        null
    }
    if (interfaces != null) {
        while (interfaces.hasMoreElements()) {
            val nic = interfaces.nextElement() ?: continue
            val usable = try {
                nic.isUp && !nic.isLoopback
            } catch (error: SocketException) {
                false
            }
            if (!usable) {
                continue
            }
            for (addr in nic.interfaceAddresses) {
                val address = addr.address
                if (address is Inet4Address) {
                    val ipText = address.hostAddress
                    if (ipText != null) {
                        return@withContext LanSubnetInfo(ipText, addr.networkPrefixLength.toInt())
                    }
                }
            }
        }
    }
    throw IllegalStateException("未获取到本机 IPv4 地址")
}

class LanScanner {
    @Volatile
    private var cancelled: Boolean = false

    fun cancel() {
        cancelled = true
    }

    suspend fun scan(startIpInt: Long, endIpInt: Long, timeoutMs: Int, concurrency: Int,
        onProgress: (doneCount: Int, totalCount: Int) -> Unit,
        onHost: (host: LanHostResult) -> Unit) = withContext(Dispatchers.IO) {
        cancelled = false
        val totalCount = (endIpInt - startIpInt + 1).toInt()
        val nextIp = AtomicLong(startIpInt)
        val doneCount = AtomicInteger(0)
        coroutineScope {
            val actualConcurrency = minOf(maxOf(concurrency, 1), 32)
            repeat(actualConcurrency) {
                launch {
                    while (!cancelled) {
                        val ipInt = nextIp.getAndIncrement()
                        if (ipInt > endIpInt) {
                            return@launch
                        }
                        val ip = intToIpText(ipInt)
                        val port = probeHost(ip, timeoutMs)
                        val done = doneCount.incrementAndGet()
                        if (port >= 0) {
                            onHost(LanHostResult(ip, port))
                        }
                        onProgress(done, totalCount)
                    }
                }
            }
        }
    }

    private suspend fun probeHost(ip: String, timeoutMs: Int): Int = coroutineScope {
        val pending = AtomicInteger(LAN_PROBE_PORTS.size)
        val result = CompletableDeferred<Int>()
        for (port in LAN_PROBE_PORTS) {
            launch(Dispatchers.IO) {
                val ok = probePort(ip, port, timeoutMs)
                if (ok) {
                    result.complete(port)
                } else if (pending.decrementAndGet() == 0) {
                    result.complete(-1)
                }
            }
        }
        result.await()
    }

    private suspend fun probePort(ip: String, port: Int, timeoutMs: Int): Boolean {
        return withContext(Dispatchers.IO) {
            try {
                Socket().use { tcp ->
                    tcp.connect(InetSocketAddress(ip, port), timeoutMs)
                    true
                }
            } catch (error: Exception) {
                false
            }
        }
    }
}
