package com.zmc.ipsubnetcalculator.model

import android.util.Log
import java.io.IOException
import java.util.concurrent.TimeUnit
import kotlin.math.roundToInt
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.withContext
import okhttp3.OkHttpClient
import okhttp3.Request
import org.json.JSONObject

/** 移植自 HarmonyOS IpRiskScore.ets */

private const val TAG = "IpRiskScore"

// 免费注册后填入：AbuseIPDB https://www.abuseipdb.com/account/api（1000 次/天）
private const val ABUSEIPDB_API_KEY = "5f32b1cb59f7c7f0ebb1f09404770ac6167b0038ea4417123393540d275429a56f6eb5f2b51e2da9"
// 免费注册后填入：IPQS https://www.ipqualityscore.com/user/settings（5000 次/月）
private const val IPQS_API_KEY = "Em96tapO0XjLd14mMqfCjnMBEMTP2ol8"

class RiskSourceResult(
    val sourceName: String,
    val configured: Boolean,
    val riskScore: Int,
    val detailText: String,
    val errorText: String
)

private fun textOfRaw(value: String): String {
    return value.trim()
}

private val client = OkHttpClient.Builder()
    .connectTimeout(5, TimeUnit.SECONDS)
    .readTimeout(8, TimeUnit.SECONDS)
    .build()

private suspend fun fetchProxyCheck(ip: String): RiskSourceResult {
    return withContext(Dispatchers.IO) {
        val url = "https://proxycheck.io/v2/$ip?vpn=1&risk=1"
        Log.i(TAG, "proxycheck risk request")
        val request = Request.Builder().url(url).build()
        try {
            client.newCall(request).execute().use { resp ->
                if (!resp.isSuccessful) {
                    throw IOException("服务返回 ${resp.code}")
                }
                val body = resp.body?.string() ?: ""
                val raw = JSONObject(body)
                val statusObj = raw.optString("status", "")
                if (statusObj != "ok") {
                    throw IOException("风控服务状态异常")
                }
                val entry = raw.optJSONObject(ip)
                    ?: throw IOException("未返回该 IP 的风控数据")
                val riskVal = entry.opt("risk")
                val riskScore = if (riskVal is Number && riskVal.toDouble() >= 0) {
                    riskVal.toDouble().roundToInt()
                } else {
                    -1
                }
                RiskSourceResult("proxycheck.io", true, riskScore, textOfRaw(entry.optString("type", "")), "")
            }
        } catch (error: Exception) {
            Log.w(TAG, "proxycheck failed: msg=${error.message}")
            RiskSourceResult("proxycheck.io", true, -1, "", error.message ?: "")
        }
    }
}

private suspend fun fetchAbuseIpDb(ip: String): RiskSourceResult {
    return withContext(Dispatchers.IO) {
        if (ABUSEIPDB_API_KEY.isEmpty()) {
            return@withContext RiskSourceResult("AbuseIPDB", false, -1, "", "未配置 key")
        }
        val url = "https://api.abuseipdb.com/api/v2/check?ipAddress=$ip&maxAgeInDays=90"
        Log.i(TAG, "abuseipdb risk request")
        val request = Request.Builder().url(url)
            .header("Key", ABUSEIPDB_API_KEY)
            .header("Accept", "application/json")
            .build()
        try {
            client.newCall(request).execute().use { resp ->
                if (!resp.isSuccessful) {
                    throw IOException("服务返回 ${resp.code}")
                }
                val body = resp.body?.string() ?: ""
                val raw = JSONObject(body)
                val data = raw.optJSONObject("data")
                    ?: throw IOException("未返回风控数据")
                val scoreVal = data.opt("abuseConfidenceScore")
                val riskScore = if (scoreVal is Number && scoreVal.toDouble() >= 0) {
                    scoreVal.toDouble().roundToInt()
                } else {
                    -1
                }
                var detail = textOfRaw(data.optString("usageType", ""))
                if (data.optBoolean("isProxy", false)) {
                    detail = if (detail.isNotEmpty()) "$detail / 标记为代理" else "标记为代理"
                }
                RiskSourceResult("AbuseIPDB", true, riskScore, detail, "")
            }
        } catch (error: Exception) {
            Log.w(TAG, "abuseipdb failed: msg=${error.message}")
            RiskSourceResult("AbuseIPDB", true, -1, "", error.message ?: "")
        }
    }
}

private suspend fun fetchIpQs(ip: String): RiskSourceResult {
    return withContext(Dispatchers.IO) {
        if (IPQS_API_KEY.isEmpty()) {
            return@withContext RiskSourceResult("IPQualityScore", false, -1, "", "未配置 key")
        }
        val url = "https://ipqualityscore.com/api/json/ip/$IPQS_API_KEY/$ip?strictness=0"
        Log.i(TAG, "ipqs risk request")
        val request = Request.Builder().url(url).build()
        try {
            client.newCall(request).execute().use { resp ->
                if (!resp.isSuccessful) {
                    throw IOException("服务返回 ${resp.code}")
                }
                val body = resp.body?.string() ?: ""
                val raw = JSONObject(body)
                if (!raw.optBoolean("success", false)) {
                    val message = textOfRaw(raw.optString("message", ""))
                    throw IOException(if (message.isNotEmpty()) message else "接口返回失败")
                }
                val scoreVal = raw.opt("fraud_score")
                val riskScore = if (scoreVal is Number && scoreVal.toDouble() >= 0) {
                    scoreVal.toDouble().roundToInt()
                } else {
                    -1
                }
                val flags = ArrayList<String>()
                if (raw.optBoolean("proxy", false)) {
                    flags.add("代理")
                }
                if (raw.optBoolean("vpn", false)) {
                    flags.add("VPN")
                }
                if (raw.optBoolean("tor", false)) {
                    flags.add("Tor")
                }
                var detail = ""
                for (i in flags.indices) {
                    detail = if (detail.isNotEmpty()) "$detail / ${flags[i]}" else flags[i]
                }
                RiskSourceResult("IPQualityScore", true, riskScore, detail, "")
            }
        } catch (error: Exception) {
            Log.w(TAG, "ipqs failed: msg=${error.message}")
            RiskSourceResult("IPQualityScore", true, -1, "", error.message ?: "")
        }
    }
}

suspend fun fetchAllRiskSources(ip: String): List<RiskSourceResult> {
    return withContext(Dispatchers.IO) {
        coroutineScope {
            val tasks = listOf(
                async { fetchProxyCheck(ip) },
                async { fetchAbuseIpDb(ip) },
                async { fetchIpQs(ip) }
            )
            tasks.awaitAll()
        }
    }
}
