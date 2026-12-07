package com.zmc.ipsubnetcalculator.model

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.net.DatagramPacket
import java.net.DatagramSocket
import java.net.InetSocketAddress

/** 移植自 HarmonyOS WakeOnLan.ets */

class WakeOnLan {
    companion object {
        fun buildMagicPacket(macBytes: IntArray): ByteArray {
            val packet = ByteArray(102)
            for (i in 0 until 6) {
                packet[i] = 0xFF.toByte()
            }
            for (i in 0 until 16) {
                for (j in 0 until 6) {
                    packet[6 + i * 6 + j] = macBytes[j].toByte()
                }
            }
            return packet
        }

        suspend fun sendMagicPacket(macBytes: IntArray, host: String, port: Int) {
            withContext(Dispatchers.IO) {
                val udp = DatagramSocket(null)
                try {
                    udp.bind(InetSocketAddress("0.0.0.0", 0))
                    udp.broadcast = true
                    val data = buildMagicPacket(macBytes)
                    udp.send(DatagramPacket(data, data.size, InetSocketAddress(host, port)))
                } finally {
                    udp.close()
                }
            }
        }
    }
}
