package com.zmc.ipsubnetcalculator.model

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.InputStreamReader
import java.net.InetSocketAddress
import java.net.Socket

/** 移植自 HarmonyOS TelnetClient.ets */

class TelnetClient {
    @Volatile
    private var tcp: Socket? = null
    @Volatile
    private var connected: Boolean = false
    private var onMessage: (text: String) -> Unit = {}
    private var onClosed: (reason: String) -> Unit = {}

    fun setCallbacks(onMessage: (text: String) -> Unit, onClosed: (reason: String) -> Unit) {
        this.onMessage = onMessage
        this.onClosed = onClosed
    }

    fun isConnected(): Boolean {
        return this.connected
    }

    suspend fun connect(host: String, port: Int, timeoutMs: Int) {
        this.disconnect()
        val tcp = Socket()
        this.tcp = tcp
        try {
            withContext(Dispatchers.IO) {
                tcp.connect(InetSocketAddress(host, port), timeoutMs)
            }
            this.connected = true
            this.startReader(tcp)
        } catch (error: Exception) {
            this.disconnect()
            throw Exception(error.message)
        }
    }

    private fun startReader(tcp: Socket) {
        val readerThread = Thread {
            try {
                val reader = InputStreamReader(tcp.getInputStream(), Charsets.UTF_8)
                val buffer = CharArray(2048)
                var running = true
                while (running) {
                    val n = reader.read(buffer)
                    if (n < 0) {
                        running = false
                        if (this.connected) {
                            this.connected = false
                            this.onClosed("远程主机关闭了连接")
                        }
                    } else if (n > 0) {
                        val text = String(buffer, 0, n)
                        if (text.isNotEmpty()) {
                            this.onMessage(text)
                        }
                    }
                }
            } catch (error: Exception) {
                if (this.connected) {
                    this.connected = false
                    this.onClosed("连接异常：" + (error.message ?: ""))
                }
            }
        }
        readerThread.isDaemon = true
        readerThread.start()
    }

    suspend fun send(text: String) {
        val tcp = this.tcp
        if (tcp === null || !this.connected) {
            throw Exception("尚未建立连接")
        }
        withContext(Dispatchers.IO) {
            val outputStream = tcp.getOutputStream()
            outputStream.write(text.toByteArray(Charsets.UTF_8))
            outputStream.flush()
        }
    }

    fun disconnect() {
        val tcp = this.tcp
        this.tcp = null
        this.connected = false
        if (tcp !== null) {
            try {
                tcp.close()
            } catch (error: Exception) {
            }
        }
    }
}
