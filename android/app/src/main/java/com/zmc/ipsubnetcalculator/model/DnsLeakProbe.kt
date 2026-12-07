package com.zmc.ipsubnetcalculator.model

import android.util.Log
import java.io.IOException
import java.util.concurrent.TimeUnit
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.OkHttpClient
import okhttp3.Request
import org.json.JSONObject

/** 移植自 HarmonyOS DnsLeakProbe.ets */

private const val TAG = "DnsLeakProbe"

class DnsLeakResult(
    val dnsIp: String,
    val dnsGeo: String,
    val ednsIp: String,
    val ednsGeo: String,
    val clientIp: String,
    val clientGeo: String,
    val errorText: String
)

private fun endpointIp(value: JSONObject?): String {
    if (value == null) {
        return ""
    }
    return value.optString("ip", "").trim()
}

private fun endpointGeo(value: JSONObject?): String {
    if (value == null) {
        return ""
    }
    return value.optString("geo", "").trim()
}

fun commonGeoPrefixTokens(a: String, b: String): Int {
    val aParts = a.split(' ')
    val bParts = b.split(' ')
    val len = minOf(aParts.size, bParts.size)
    var count = 0
    for (i in 0 until len) {
        if (aParts[i].isEmpty() || aParts[i] != bParts[i]) {
            break
        }
        count++
    }
    return count
}

private val client = OkHttpClient.Builder()
    .connectTimeout(5, TimeUnit.SECONDS)
    .readTimeout(8, TimeUnit.SECONDS)
    .build()

suspend fun probeDnsLeak(): DnsLeakResult {
    return withContext(Dispatchers.IO) {
        val url = "http://edns.ip-api.com/json"
        Log.i(TAG, "edns dns leak probe request")
        val request = Request.Builder().url(url).build()
        try {
            client.newCall(request).execute().use { resp ->
                if (!resp.isSuccessful) {
                    throw IOException("服务返回 ${resp.code}")
                }
                val body = resp.body?.string() ?: ""
                val raw = JSONObject(body)
                val dnsIp = endpointIp(raw.optJSONObject("dns"))
                val clientIp = endpointIp(raw.optJSONObject("client"))
                if (dnsIp.isEmpty()) {
                    throw IOException("未获取到 DNS 解析出口信息")
                }
                DnsLeakResult(dnsIp, endpointGeo(raw.optJSONObject("dns")),
                    endpointIp(raw.optJSONObject("edns")), endpointGeo(raw.optJSONObject("edns")),
                    clientIp, endpointGeo(raw.optJSONObject("client")), "")
            }
        } catch (error: Exception) {
            Log.w(TAG, "edns probe failed: msg=${error.message}")
            DnsLeakResult("", "", "", "", "", "", "DNS 泄露检测失败：${error.message ?: ""}")
        }
    }
}
