package com.zmc.ipsubnetcalculator.model

import android.util.Log
import java.io.IOException
import java.util.concurrent.TimeUnit
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.withContext
import okhttp3.OkHttpClient
import okhttp3.Request
import org.json.JSONObject

/** 移植自 HarmonyOS IpInsight.ets */

private const val TAG = "IpInsight"

enum class IpInsightType {
    UNKNOWN,
    RESIDENTIAL,
    DATACENTER,
    MOBILE
}

enum class IpNativeKind {
    UNKNOWN,
    NATIVE,
    NON_NATIVE
}

enum class IpAdviceLevel {
    NOT_RECOMMENDED,
    AVERAGE,
    RECOMMENDED
}

private val IDC_KEYWORDS = listOf(
    "cloud", "hosting", "host", "data center", "datacenter", "server", "vps",
    "aws", "amazon", "azure", "digitalocean", "vultr", "linode", "ovh", "hetzner",
    "contabo", "colocation", "rack", "cdn", "idc",
    "阿里云", "腾讯云", "华为云", "天翼云", "移动云", "京东云", "百度云", "百度智能云",
    "火山引擎", "ucloud", "机房", "数据中心", "世纪互联", "万网"
)

class IpSceneAdvice(
    val sceneName: String,
    val adviceText: String,
    val adviceLevel: IpAdviceLevel
)

class IpInsightReport(
    val queryIp: String,
    val ipType: IpInsightType,
    val ipTypeText: String,
    val ipTypeDesc: String,
    val asText: String,
    val ipRangeText: String,
    val registeredCountry: String,
    val geoCountryCode: String,
    val reverseDns: String,
    val nativeKind: IpNativeKind,
    val nativeDesc: String,
    val proxyTagged: Boolean,
    val riskScore: Int,
    val riskSummary: String,
    val scenes: List<IpSceneAdvice>
)

private fun textOf(value: String): String {
    return value.trim()
}

private fun matchesAnyKeyword(text: String, keywords: List<String>): Boolean {
    if (text.isEmpty()) {
        return false
    }
    val lower = text.lowercase()
    for (i in keywords.indices) {
        if (lower.contains(keywords[i])) {
            return true
        }
    }
    return false
}

private fun atMost(level: IpAdviceLevel, cap: IpAdviceLevel): IpAdviceLevel {
    return if (level.ordinal > cap.ordinal) cap else level
}

private fun finalizeAdvice(sceneName: String, baseText: String, level: IpAdviceLevel,
    issues: List<String>): IpSceneAdvice {
    var text = baseText
    val maxIssues = 2
    val count = if (issues.size > maxIssues) maxIssues else issues.size
    for (i in 0 until count) {
        text = "$text；${issues[i]}"
    }
    return IpSceneAdvice(sceneName, text, level)
}

private fun buildEcommerceAdvice(ipType: IpInsightType, proxyTagged: Boolean,
    nativeKind: IpNativeKind, abuseScore: Int, externalRisk: Int): IpSceneAdvice {
    var text: String
    var level: IpAdviceLevel
    if (ipType == IpInsightType.DATACENTER) {
        text = "机房 IP 容易封号"
        level = IpAdviceLevel.NOT_RECOMMENDED
    } else if (ipType == IpInsightType.MOBILE) {
        text = "蜂窝网络被视为真实用户，风控友好"
        level = IpAdviceLevel.RECOMMENDED
    } else if (ipType == IpInsightType.RESIDENTIAL) {
        if (proxyTagged) {
            text = "住宅 IP 但有代理标记，易触发风控"
            level = IpAdviceLevel.AVERAGE
        } else {
            text = "住宅 IP 风控友好，不易封号"
            level = IpAdviceLevel.RECOMMENDED
        }
    } else {
        text = "IP 信息不足，无法判断"
        level = IpAdviceLevel.AVERAGE
    }
    val issues = ArrayList<String>()
    if (nativeKind == IpNativeKind.NON_NATIVE) {
        level = IpAdviceLevel.NOT_RECOMMENDED
        issues.add("注册地与定位不一致，跨境登录极易触发风控")
    } else if (nativeKind == IpNativeKind.NATIVE && level == IpAdviceLevel.RECOMMENDED) {
        issues.add("原生 IP，登录环境更稳定")
    }
    if (abuseScore >= 25) {
        level = IpAdviceLevel.NOT_RECOMMENDED
        issues.add("已有滥用记录（AbuseIPDB 指数 $abuseScore%）")
    }
    if (externalRisk >= 60) {
        level = IpAdviceLevel.NOT_RECOMMENDED
        issues.add("多库风控分偏高")
    }
    return finalizeAdvice("电商 / 跨境登录", text, level, issues)
}

private fun buildStreamingAdvice(ipType: IpInsightType, proxyTagged: Boolean,
    nativeKind: IpNativeKind, abuseScore: Int): IpSceneAdvice {
    var text: String
    var level: IpAdviceLevel
    if (ipType == IpInsightType.DATACENTER) {
        text = "多数流媒体封锁机房 IP"
        level = IpAdviceLevel.NOT_RECOMMENDED
    } else if (ipType == IpInsightType.MOBILE) {
        text = "通常可以正常使用"
        level = IpAdviceLevel.RECOMMENDED
    } else if (ipType == IpInsightType.RESIDENTIAL) {
        if (proxyTagged) {
            text = "住宅 IP 但有代理标记，解锁可能受限"
            level = IpAdviceLevel.AVERAGE
        } else {
            text = "住宅 IP 通常可正常解锁"
            level = IpAdviceLevel.RECOMMENDED
        }
    } else {
        text = "IP 信息不足，无法判断"
        level = IpAdviceLevel.AVERAGE
    }
    val issues = ArrayList<String>()
    if (nativeKind == IpNativeKind.NATIVE && level == IpAdviceLevel.RECOMMENDED) {
        issues.add("原生 IP，可正常解锁本地内容库")
    } else if (nativeKind == IpNativeKind.NON_NATIVE) {
        level = atMost(level, IpAdviceLevel.AVERAGE)
        issues.add("非原生 IP，可能被判定为广播 IP 而限制解锁")
    }
    if (abuseScore >= 50) {
        level = IpAdviceLevel.NOT_RECOMMENDED
        issues.add("滥用记录较多（AbuseIPDB 指数 $abuseScore%）")
    }
    return finalizeAdvice("流媒体", text, level, issues)
}

private fun buildAiModelAdvice(ipType: IpInsightType, proxyTagged: Boolean,
    geoCountryCode: String, abuseScore: Int): IpSceneAdvice {
    var text: String
    var level: IpAdviceLevel
    if (ipType == IpInsightType.DATACENTER) {
        text = "部分 AI 服务限制机房 IP"
        level = IpAdviceLevel.AVERAGE
    } else if (ipType == IpInsightType.MOBILE) {
        text = "通常不受限制"
        level = IpAdviceLevel.RECOMMENDED
    } else if (ipType == IpInsightType.RESIDENTIAL) {
        if (proxyTagged) {
            text = "住宅 IP 但有代理标记，可能被限制"
            level = IpAdviceLevel.AVERAGE
        } else {
            text = "住宅 IP 通常不受限制"
            level = IpAdviceLevel.RECOMMENDED
        }
    } else {
        text = "IP 信息不足，无法判断"
        level = IpAdviceLevel.AVERAGE
    }
    val restrictedRegions = listOf("HK", "MO")
    var regionRestricted = false
    for (i in restrictedRegions.indices) {
        if (geoCountryCode == restrictedRegions[i]) {
            regionRestricted = true
        }
    }
    val issues = ArrayList<String>()
    if (regionRestricted) {
        level = atMost(level, IpAdviceLevel.AVERAGE)
        issues.add("港澳 IP 常被 ChatGPT 等 AI 服务限制")
    }
    if (abuseScore >= 50) {
        level = IpAdviceLevel.NOT_RECOMMENDED
        issues.add("滥用记录较多（AbuseIPDB 指数 $abuseScore%）")
    }
    return finalizeAdvice("AI 大模型", text, level, issues)
}

private fun buildCrawlerAdvice(ipType: IpInsightType, abuseScore: Int, externalRisk: Int): IpSceneAdvice {
    var text: String
    var level: IpAdviceLevel
    if (ipType == IpInsightType.DATACENTER) {
        text = "机房 IP 稳定高速，适合爬虫"
        level = IpAdviceLevel.RECOMMENDED
    } else if (ipType == IpInsightType.MOBILE) {
        text = "可用但成本高，注意频控"
        level = IpAdviceLevel.AVERAGE
    } else if (ipType == IpInsightType.RESIDENTIAL) {
        text = "可用但住宅 IP 成本较高"
        level = IpAdviceLevel.AVERAGE
    } else {
        text = "IP 信息不足，无法判断"
        level = IpAdviceLevel.AVERAGE
    }
    val issues = ArrayList<String>()
    if (abuseScore >= 25) {
        level = IpAdviceLevel.NOT_RECOMMENDED
        issues.add("IP 已有滥用记录（AbuseIPDB 指数 $abuseScore%），易被目标站点封禁")
    }
    if (externalRisk >= 60) {
        level = atMost(level, IpAdviceLevel.AVERAGE)
        issues.add("多库风控分偏高，建议更换 IP")
    }
    return finalizeAdvice("网络爬虫", text, level, issues)
}

fun buildSceneAdvice(ipType: IpInsightType, proxyTagged: Boolean,
    nativeKind: IpNativeKind, geoCountryCode: String, abuseScore: Int, externalRisk: Int): List<IpSceneAdvice> {
    val scenes = ArrayList<IpSceneAdvice>()
    scenes.add(buildEcommerceAdvice(ipType, proxyTagged, nativeKind, abuseScore, externalRisk))
    scenes.add(buildStreamingAdvice(ipType, proxyTagged, nativeKind, abuseScore))
    scenes.add(buildAiModelAdvice(ipType, proxyTagged, geoCountryCode, abuseScore))
    scenes.add(buildCrawlerAdvice(ipType, abuseScore, externalRisk))
    return scenes
}

private class IpApiInsightRaw(
    val status: String,
    val message: String,
    val query: String,
    val country: String,
    val countryCode: String,
    val isp: String,
    val org: String,
    val asField: String,
    val asname: String,
    val reverse: String,
    val mobile: Boolean,
    val proxy: Boolean,
    val hosting: Boolean
)

private val client = OkHttpClient.Builder()
    .connectTimeout(5, TimeUnit.SECONDS)
    .readTimeout(5, TimeUnit.SECONDS)
    .build()

private val client8 = client.newBuilder()
    .readTimeout(8, TimeUnit.SECONDS)
    .build()

private suspend fun fetchInsightRaw(ip: String): IpApiInsightRaw {
    return withContext(Dispatchers.IO) {
        val base = if (ip.isNotEmpty()) "http://ip-api.com/json/$ip" else "http://ip-api.com/json/"
        val url = "$base?lang=zh-CN&fields=status,message,query,country,countryCode,isp,org,as,asname,reverse,mobile,proxy,hosting"
        Log.i(TAG, "ip-api insight request")
        val request = Request.Builder().url(url).build()
        client.newCall(request).execute().use { resp ->
            if (!resp.isSuccessful) {
                throw IOException("服务返回 ${resp.code}")
            }
            val body = resp.body?.string() ?: ""
            val o = JSONObject(body)
            val raw = IpApiInsightRaw(
                o.optString("status", ""),
                o.optString("message", ""),
                o.optString("query", ""),
                o.optString("country", ""),
                o.optString("countryCode", ""),
                o.optString("isp", ""),
                o.optString("org", ""),
                o.optString("as", ""),
                o.optString("asname", ""),
                o.optString("reverse", ""),
                o.optBoolean("mobile", false),
                o.optBoolean("proxy", false),
                o.optBoolean("hosting", false)
            )
            if (textOf(raw.status) != "success") {
                val message = textOf(raw.message)
                throw IOException(if (message.isNotEmpty()) message else "解读数据获取失败")
            }
            raw
        }
    }
}

private fun ipv4ToNumber(text: String): Long {
    val parts = text.split('.')
    if (parts.size != 4) {
        return -1
    }
    var value = 0L
    for (i in 0 until 4) {
        val part = parts[i].trim()
        if (part.isEmpty() || part.length > 3) {
            return -1
        }
        for (j in part.indices) {
            val ch = part[j]
            if (ch < '0' || ch > '9') {
                return -1
            }
        }
        val num = part.toInt(10)
        if (num < 0 || num > 255) {
            return -1
        }
        value = value * 256 + num
    }
    return value
}

private fun numberToIpv4(value: Long): String {
    val a = (value / 16777216L) % 256L
    val b = (value / 65536L) % 256L
    val c = (value / 256L) % 256L
    val d = value % 256L
    return "$a.$b.$c.$d"
}

private fun formatInetnum(value: String): String {
    val trimmed = value.trim()
    val slashIdx = trimmed.indexOf('/')
    if (slashIdx > 0) {
        val baseText = trimmed.substring(0, slashIdx)
        val prefixText = trimmed.substring(slashIdx + 1)
        val prefix = prefixText.toIntOrNull()
        val base = ipv4ToNumber(baseText)
        if (base >= 0 && prefix != null && prefix in 0..32) {
            val hostBits = 32 - prefix
            val blockSize = 1L shl hostBits
            val start = (base / blockSize) * blockSize
            val end = start + blockSize - 1
            return "${numberToIpv4(start)} - ${numberToIpv4(end)}"
        }
    }
    return trimmed
}

private class WhoisInfo(
    val rangeText: String,
    val registeredCountry: String
)

private suspend fun fetchWhoisInfo(ip: String): WhoisInfo {
    return withContext(Dispatchers.IO) {
        val url = "https://stat.ripe.net/data/whois/data.json?resource=$ip"
        Log.i(TAG, "ripestat whois request")
        val request = Request.Builder().url(url).build()
        try {
            client8.newCall(request).execute().use { resp ->
                if (!resp.isSuccessful) {
                    return@use WhoisInfo("—", "")
                }
                val body = resp.body?.string() ?: ""
                val root = JSONObject(body)
                val records = root.optJSONObject("data")?.optJSONArray("records")
                var rangeText = "—"
                var cidrFallback = ""
                var countryFallback = ""
                val groupCount = records?.length() ?: 0
                for (g in 0 until groupCount) {
                    val group = records?.optJSONArray(g) ?: continue
                    var groupRange = ""
                    var groupCountry = ""
                    for (i in 0 until group.length()) {
                        val record = group.optJSONObject(i) ?: continue
                        val key = record.optString("key", "")
                        val value = record.optString("value", "").trim()
                        if (value.isEmpty()) {
                            continue
                        }
                        val lowerKey = key.lowercase()
                        if (groupRange.isEmpty() && (lowerKey == "inetnum" || lowerKey == "netrange")) {
                            groupRange = formatInetnum(value)
                        } else if (cidrFallback.isEmpty() && lowerKey == "cidr") {
                            cidrFallback = value
                        }
                        if (groupCountry.isEmpty() && lowerKey == "country") {
                            groupCountry = value.uppercase()
                        }
                    }
                    if (groupRange.isNotEmpty()) {
                        rangeText = groupRange
                        if (groupCountry.isNotEmpty()) {
                            return@use WhoisInfo(rangeText, groupCountry)
                        }
                    }
                    if (countryFallback.isEmpty() && groupCountry.isNotEmpty()) {
                        countryFallback = groupCountry
                    }
                }
                if (rangeText == "—" && cidrFallback.isNotEmpty()) {
                    rangeText = formatInetnum(cidrFallback)
                }
                WhoisInfo(rangeText, countryFallback)
            }
        } catch (error: Exception) {
            Log.w(TAG, "ripestat whois failed: msg=${error.message}")
            WhoisInfo("—", "")
        }
    }
}

suspend fun buildIpInsight(ip: String): IpInsightReport {
    return coroutineScope {
        val raw = fetchInsightRaw(ip)
        val queryIp = if (textOf(raw.query).isNotEmpty()) textOf(raw.query) else ip
        val whoisTask = async { fetchWhoisInfo(queryIp) }
        val ispText = textOf(raw.isp)
        val orgText = textOf(raw.org)
        val asnameText = textOf(raw.asname)
        val asText = if (textOf(raw.asField).isNotEmpty()) textOf(raw.asField)
            else (if (asnameText.isNotEmpty()) asnameText else "—")
        val countryText = textOf(raw.country)
        val countryCode = textOf(raw.countryCode).uppercase()
        val reverseDns = if (textOf(raw.reverse).isNotEmpty()) textOf(raw.reverse) else "—"
        val isProxy = raw.proxy
        val isHosting = raw.hosting
        val isMobile = raw.mobile
        val idcByName = matchesAnyKeyword("$ispText $orgText $asnameText", IDC_KEYWORDS)

        var ipType = IpInsightType.RESIDENTIAL
        if (isHosting || idcByName) {
            ipType = IpInsightType.DATACENTER
        } else if (isMobile) {
            ipType = IpInsightType.MOBILE
        }

        var ipTypeText = "住宅 IP"
        var ipTypeDesc = "属于家庭宽带网络，网络行为自然，可信度高，风控友好"
        if (ipType == IpInsightType.DATACENTER) {
            ipTypeText = "机房 IP"
            ipTypeDesc = "属于数据中心 / 云服务商网络，容易被识别为代理或 VPN，黑名单风险较高"
        } else if (ipType == IpInsightType.MOBILE) {
            ipTypeText = "移动网络 IP"
            ipTypeDesc = "来自移动蜂窝网络，通常被视为真实用户流量，可信度高"
        }

        val whoisInfo = whoisTask.await()
        val ipRangeText = whoisInfo.rangeText
        val registeredCountry = whoisInfo.registeredCountry

        var nativeKind = IpNativeKind.UNKNOWN
        var nativeDesc = "未获取到 IP 段注册地信息，无法判断是否为原生 IP"
        if (registeredCountry.isNotEmpty() && countryCode.isNotEmpty()) {
            if (registeredCountry == countryCode) {
                nativeKind = IpNativeKind.NATIVE
                nativeDesc = "IP 注册地与实际定位一致（$countryText），属于本地原生网络资源"
            } else {
                nativeKind = IpNativeKind.NON_NATIVE
                nativeDesc = "该 IP 段注册地在 $registeredCountry，实际定位在 $countryText，属于跨地区广播的 IP"
            }
        }

        var riskSummary = ""
        if (ipType == IpInsightType.DATACENTER && isProxy) {
            riskSummary = "该 IP 属于机房网络且带有代理 / VPN 标记，风险较高，多数平台会重点审查"
        } else if (ipType == IpInsightType.DATACENTER) {
            riskSummary = "该 IP 属于机房网络，黑名单风险较高，流媒体与电商场景容易被限制"
        } else if (isProxy) {
            riskSummary = "该 IP 带有代理 / VPN 标记，部分平台风控较严，建议谨慎使用"
        } else if (ipType == IpInsightType.MOBILE) {
            riskSummary = "未发现代理或机房标记，属于移动蜂窝网络，风控相对友好"
        } else {
            riskSummary = "未发现代理、机房等风险标记，IP 纯净度较高，风控相对友好"
        }

        var riskScore = 0
        if (ipType == IpInsightType.DATACENTER) {
            riskScore += 25
        } else if (ipType == IpInsightType.MOBILE) {
            riskScore += 5
        }
        if (isProxy) {
            riskScore += 40
        }
        if (nativeKind == IpNativeKind.NON_NATIVE) {
            riskScore += 15
        } else if (nativeKind == IpNativeKind.UNKNOWN) {
            riskScore += 5
        }
        if (reverseDns == "—") {
            riskScore += 5
        }
        if (riskScore > 100) {
            riskScore = 100
        }

        IpInsightReport(queryIp, ipType, ipTypeText, ipTypeDesc, asText, ipRangeText,
            registeredCountry, countryCode, reverseDns,
            nativeKind, nativeDesc, isProxy, riskScore, riskSummary,
            buildSceneAdvice(ipType, isProxy, nativeKind, countryCode, -1, -1))
    }
}
