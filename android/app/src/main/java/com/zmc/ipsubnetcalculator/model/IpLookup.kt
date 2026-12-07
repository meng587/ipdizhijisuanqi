package com.zmc.ipsubnetcalculator.model

import android.util.Log
import java.io.IOException
import java.net.Inet4Address
import java.net.NetworkInterface
import java.nio.charset.Charset
import java.util.concurrent.TimeUnit
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.withContext
import okhttp3.OkHttpClient
import okhttp3.Request
import org.json.JSONObject

/** 移植自 HarmonyOS IpLookup.ets */

private const val TAG = "IpLookup"

private val BAIDU_FOREIGN_COUNTRIES = listOf("日本", "韩国", "朝鲜", "蒙古", "越南", "老挝", "柬埔寨",
    "泰国", "缅甸", "马来西亚", "新加坡", "印度尼西亚", "印尼", "菲律宾", "印度", "巴基斯坦",
    "孟加拉国", "尼泊尔", "斯里兰卡", "哈萨克斯坦", "伊朗", "伊拉克", "沙特阿拉伯", "阿联酋",
    "以色列", "土耳其", "俄罗斯", "乌克兰", "英国", "法国", "德国", "意大利", "西班牙",
    "葡萄牙", "荷兰", "比利时", "瑞士", "奥地利", "瑞典", "挪威", "芬兰", "丹麦", "波兰",
    "捷克", "匈牙利", "爱尔兰", "美国", "加拿大", "墨西哥", "巴西", "阿根廷", "智利",
    "澳大利亚", "新西兰", "南非", "埃及")

private val CHINESE_COUNTRY_NAMES = listOf("中国", "香港", "台湾", "澳门") + BAIDU_FOREIGN_COUNTRIES
private val CHINESE_COUNTRY_CODES = listOf("CN", "HK", "TW", "MO",
    "JP", "KR", "KP", "MN", "VN", "LA", "KH",
    "TH", "MM", "MY", "SG", "ID", "ID", "PH", "IN", "PK",
    "BD", "NP", "LK", "KZ", "IR", "IQ", "SA", "AE",
    "IL", "TR", "RU", "UA", "GB", "FR", "DE", "IT", "ES",
    "PT", "NL", "BE", "CH", "AT", "SE", "NO", "FI", "DK", "PL",
    "CZ", "HU", "IE", "US", "CA", "MX", "BR", "AR", "CL",
    "AU", "NZ", "ZA", "EG")

private fun chineseCountryToCode(name: String): String {
    val v = name.trim()
    for (i in CHINESE_COUNTRY_NAMES.indices) {
        if (v.startsWith(CHINESE_COUNTRY_NAMES[i])) {
            return CHINESE_COUNTRY_CODES[i]
        }
    }
    return "—"
}

class IpLocationInfo(
    val query: String,
    val country: String,
    val region: String,
    val city: String,
    val isp: String,
    val timezone: String,
    val countryCode: String
)

class IpSourceResult(
    val sourceName: String,
    val info: IpLocationInfo?,
    val errorText: String
)

class IpDisplayResult(
    val title: String,
    val subtitle: String,
    val info: IpLocationInfo?,
    val detailText: String,
    val ispText: String,
    val timezoneText: String
)

private class LocationGroup {
    val infos: ArrayList<IpLocationInfo> = ArrayList()
    val names: ArrayList<String> = ArrayList()
}

private fun normalizeText(value: String): String {
    return value.trim().lowercase()
}

private fun normalizeCountry(value: String): String {
    val v = normalizeText(value)
    if (v == "cn" || v == "china" || v == "中国") {
        return "中国"
    }
    if (v == "us" || v == "usa" || v == "united states" || v == "美国") {
        return "美国"
    }
    return v
}

private fun normalizeRegion(value: String): String {
    val v = value.trim()
    val suffixes = listOf("壮族自治区", "回族自治区", "维吾尔自治区", "特别行政区", "自治区", "省", "市")
    for (i in suffixes.indices) {
        if (v.endsWith(suffixes[i]) && v.length > suffixes[i].length) {
            return v.substring(0, v.length - suffixes[i].length).lowercase()
        }
    }
    return normalizeText(v)
}

private fun normalizeCity(value: String): String {
    val v = value.trim()
    if (v.endsWith("市") && v.length > 1) {
        return v.substring(0, v.length - 1).lowercase()
    }
    return normalizeText(v)
}

private fun isMissing(value: String): Boolean {
    val v = value.trim()
    return v.isEmpty() || v == "—"
}

private fun fieldCompatible(a: String, b: String, normalizer: (value: String) -> String): Boolean {
    if (isMissing(a) || isMissing(b)) {
        return true
    }
    return normalizer(a) == normalizer(b)
}

private fun resultsCompatible(a: IpLocationInfo, b: IpLocationInfo): Boolean {
    if (isMissing(a.country) || isMissing(b.country)) {
        return false
    }
    if (normalizeCountry(a.country) != normalizeCountry(b.country)) {
        return false
    }
    if (!fieldCompatible(a.region, b.region, ::normalizeRegion)) {
        return false
    }
    return fieldCompatible(a.city, b.city, ::normalizeCity)
}

private fun groupCompatible(group: LocationGroup, info: IpLocationInfo): Boolean {
    for (i in group.infos.indices) {
        if (!resultsCompatible(group.infos[i], info)) {
            return false
        }
    }
    return true
}

private fun firstKnown(values: List<String>): String {
    for (i in values.indices) {
        if (!isMissing(values[i])) {
            return values[i]
        }
    }
    return "—"
}

fun buildDisplayResults(results: List<IpSourceResult>): List<IpDisplayResult> {
    val display = ArrayList<IpDisplayResult>()
    val groups = ArrayList<LocationGroup>()
    for (i in results.indices) {
        val item = results[i]
        if (item.info == null) {
            display.add(IpDisplayResult(item.sourceName, "", null, item.errorText, "", ""))
            continue
        }
        var matched: LocationGroup? = null
        for (j in groups.indices) {
            if (groupCompatible(groups[j], item.info)) {
                matched = groups[j]
                break
            }
        }
        if (matched == null) {
            val group = LocationGroup()
            group.infos.add(item.info)
            group.names.add(item.sourceName)
            groups.add(group)
        } else {
            matched.infos.add(item.info)
            matched.names.add(item.sourceName)
        }
    }
    for (i in groups.indices) {
        val group = groups[i]
        val countries = ArrayList<String>()
        val regions = ArrayList<String>()
        val cities = ArrayList<String>()
        val queries = ArrayList<String>()
        val isps = ArrayList<String>()
        val timezones = ArrayList<String>()
        val codes = ArrayList<String>()
        for (j in group.infos.indices) {
            val info = group.infos[j]
            queries.add(info.query)
            countries.add(info.country)
            regions.add(info.region)
            cities.add(info.city)
            codes.add(info.countryCode)
            if (!isMissing(info.isp) && !isps.contains(info.isp)) {
                isps.add(info.isp)
            }
            if (!isMissing(info.timezone) && !timezones.contains(info.timezone)) {
                timezones.add(info.timezone)
            }
        }
        val mergedInfo = IpLocationInfo(firstKnown(queries), firstKnown(countries),
            firstKnown(regions), firstKnown(cities), "", "", firstKnown(codes))
        val title = if (group.infos.size == 1) {
            group.names[0]
        } else {
            "${group.infos.size} 个数据源结果一致"
        }
        val subtitle = if (group.infos.size == 1) "" else group.names.joinToString("、")
        display.add(IpDisplayResult(title, subtitle, mergedInfo, "",
            if (isps.isNotEmpty()) isps.joinToString(" / ") else "—",
            if (timezones.isNotEmpty()) timezones.joinToString(" / ") else "—"))
    }
    return display
}

private fun orDash(value: String): String {
    return if (value.isNotEmpty()) value else "—"
}

private fun extractJsonBody(raw: String): String {
    val start = raw.indexOf('{')
    val end = raw.lastIndexOf('}')
    if (start < 0 || end <= start) {
        return ""
    }
    return raw.substring(start, end + 1)
}

private fun extractIspFromAddr(addr: String): String {
    val trimmed = addr.trim()
    val lastSpace = trimmed.lastIndexOf(' ')
    if (lastSpace < 0) {
        return ""
    }
    return trimmed.substring(lastSpace + 1)
}

private val client = OkHttpClient.Builder()
    .connectTimeout(5, TimeUnit.SECONDS)
    .readTimeout(5, TimeUnit.SECONDS)
    .build()

private suspend fun fetchPconline(ip: String): IpLocationInfo {
    return withContext(Dispatchers.IO) {
        val url = if (ip.isNotEmpty()) {
            "https://whois.pconline.com.cn/ipJson.jsp?ip=$ip&json=true"
        } else {
            "https://whois.pconline.com.cn/ipJson.jsp?json=true"
        }
        Log.i(TAG, "pconline request")
        val request = Request.Builder().url(url).build()
        client.newCall(request).execute().use { resp ->
            if (!resp.isSuccessful) {
                throw IOException("pconline 返回 ${resp.code}")
            }
            val bodyBytes = resp.body?.bytes() ?: ByteArray(0)
            val body = String(bodyBytes, Charset.forName("GBK"))
            val raw = JSONObject(extractJsonBody(body))
            val err = raw.optString("err", "")
            if (err.isNotEmpty() && err != "noprovince") {
                throw IOException(err)
            }
            val rawIp = raw.optString("ip", "")
            val queryIp = if (orDash(rawIp) == "—") ip else rawIp
            if (err == "noprovince") {
                val countryText = raw.optString("addr", "").trim()
                return@use IpLocationInfo(queryIp,
                    if (countryText.isNotEmpty()) countryText else "境外", "—", "—", "—", "—",
                    chineseCountryToCode(countryText))
            }
            val ispText = extractIspFromAddr(raw.optString("addr", ""))
            IpLocationInfo(queryIp, "中国", orDash(raw.optString("pro", "")), orDash(raw.optString("city", "")),
                if (ispText.isNotEmpty()) ispText else "—", "—", "CN")
        }
    }
}

private suspend fun fetchIpApi(ip: String): IpLocationInfo {
    return withContext(Dispatchers.IO) {
        val base = if (ip.isNotEmpty()) "http://ip-api.com/json/$ip" else "http://ip-api.com/json/"
        val url = "$base?lang=zh-CN&fields=status,message,query,country,countryCode,regionName,city,isp,timezone"
        Log.i(TAG, "ip-api request")
        val request = Request.Builder().url(url).build()
        client.newCall(request).execute().use { resp ->
            if (!resp.isSuccessful) {
                throw IOException("服务返回 ${resp.code}")
            }
            val body = resp.body?.string() ?: ""
            val raw = JSONObject(body)
            if (raw.optString("status", "") != "success") {
                val message = raw.optString("message", "")
                throw IOException(if (message.isNotEmpty()) message else "查询失败")
            }
            IpLocationInfo(
                orDash(raw.optString("query", "")),
                orDash(raw.optString("country", "")),
                orDash(raw.optString("regionName", "")),
                orDash(raw.optString("city", "")),
                orDash(raw.optString("isp", "")),
                orDash(raw.optString("timezone", "")),
                orDash(raw.optString("countryCode", "")).uppercase()
            )
        }
    }
}

private suspend fun fetchIpInfo(ip: String): IpLocationInfo {
    return withContext(Dispatchers.IO) {
        val url = if (ip.isNotEmpty()) "https://ipinfo.io/$ip/json" else "https://ipinfo.io/json"
        Log.i(TAG, "ipinfo request")
        val request = Request.Builder().url(url).build()
        client.newCall(request).execute().use { resp ->
            if (!resp.isSuccessful) {
                throw IOException("服务返回 ${resp.code}")
            }
            val body = resp.body?.string() ?: ""
            val raw = JSONObject(body)
            val country = raw.optString("country", "")
            IpLocationInfo(
                orDash(raw.optString("ip", "")),
                orDash(country),
                orDash(raw.optString("region", "")),
                orDash(raw.optString("city", "")),
                orDash(raw.optString("org", "")),
                orDash(raw.optString("timezone", "")),
                if (country.length == 2) country.uppercase() else "—"
            )
        }
    }
}

suspend fun fetchSelfIpv4(): String {
    return withContext(Dispatchers.IO) {
        var result = ""
        try {
            val request = Request.Builder().url("https://ip.3322.net").build()
            client.newCall(request).execute().use { resp ->
                if (resp.isSuccessful) {
                    val body = resp.body?.string() ?: ""
                    val ip = body.trim()
                    if (ip.isNotEmpty() && ip.contains('.')) {
                        result = ip
                    }
                }
            }
        } catch (error: Exception) {
            Log.w(TAG, "3322 failed: msg=${error.message}")
        }
        if (result.isEmpty()) {
            try {
                val request = Request.Builder().url("http://ip-api.com/json/?fields=status,query").build()
                client.newCall(request).execute().use { resp ->
                    if (resp.isSuccessful) {
                        val body = resp.body?.string() ?: ""
                        val raw = JSONObject(body)
                        if (raw.optString("status", "") == "success") {
                            val query = raw.optString("query", "")
                            if (query.contains('.')) {
                                result = query
                            }
                        }
                    }
                }
            } catch (error: Exception) {
                Log.w(TAG, "ip-api self failed: msg=${error.message}")
            }
        }
        result
    }
}

private fun parseBaiduLocation(location: String, queryIp: String): IpLocationInfo {
    val rawParts = location.split(' ')
    val parts = ArrayList<String>()
    for (i in rawParts.indices) {
        val p = rawParts[i].trim()
        if (p.isNotEmpty()) {
            parts.add(p)
        }
    }
    if (parts.isEmpty()) {
        throw IOException("无归属结果")
    }
    val place = parts[0]
    val isp = if (parts.size >= 2) parts[parts.size - 1] else "—"
    val shengIdx = place.indexOf('省')
    if (shengIdx >= 0) {
        val city = place.substring(shengIdx + 1)
        return IpLocationInfo(queryIp, "中国", place.substring(0, shengIdx + 1),
            if (city.isNotEmpty()) city else "—", isp, "—", "CN")
    }
    val zizhiIdx = place.indexOf("自治区")
    if (zizhiIdx >= 0) {
        val city = place.substring(zizhiIdx + 3)
        return IpLocationInfo(queryIp, "中国", place.substring(0, zizhiIdx + 3),
            if (city.isNotEmpty()) city else "—", isp, "—", "CN")
    }
    val tebieIdx = place.indexOf("特别行政区")
    if (tebieIdx >= 0) {
        val city = place.substring(tebieIdx + 5)
        return IpLocationInfo(queryIp, "中国", place.substring(0, tebieIdx + 5),
            if (city.isNotEmpty()) city else "—", isp, "—", "CN")
    }
    val shiIdx = place.indexOf('市')
    if (shiIdx in 1..2) {
        val city = place.substring(shiIdx + 1)
        return IpLocationInfo(queryIp, "中国", place.substring(0, shiIdx + 1),
            if (city.isNotEmpty()) city else "—", isp, "—", "CN")
    }
    for (i in BAIDU_FOREIGN_COUNTRIES.indices) {
        val c = BAIDU_FOREIGN_COUNTRIES[i]
        if (place.startsWith(c) && place.length > c.length) {
            return IpLocationInfo(queryIp, c, "—", place.substring(c.length), "—", "—",
                chineseCountryToCode(c))
        }
    }
    return IpLocationInfo(queryIp, place, "—", "—", "—", "—", chineseCountryToCode(place))
}

private suspend fun fetchBaidu(ip: String): IpLocationInfo {
    return withContext(Dispatchers.IO) {
        var queryIp = ip
        if (queryIp.isEmpty()) {
            queryIp = fetchSelfIpv4()
        }
        val url = "https://opendata.baidu.com/api.php?query=$queryIp&co=&resource_id=6006&oe=utf8"
        Log.i(TAG, "baidu request")
        val request = Request.Builder().url(url)
            .header("User-Agent", "Mozilla/5.0 (Linux; Android 10) AppleWebKit/537.36")
            .build()
        client.newCall(request).execute().use { resp ->
            if (!resp.isSuccessful) {
                throw IOException("服务返回 ${resp.code}")
            }
            val body = resp.body?.string() ?: ""
            val raw = JSONObject(body)
            val msg = raw.optString("msg", "")
            val data = raw.optJSONArray("data")
            if (raw.optString("status", "") != "0" || data == null || data.length() == 0) {
                throw IOException(if (msg.isNotEmpty()) msg else "无归属结果")
            }
            val locationText = data.optJSONObject(0)?.optString("location", "") ?: ""
            parseBaiduLocation(locationText, queryIp)
        }
    }
}

private suspend fun wrapSource(sourceName: String, task: suspend () -> IpLocationInfo): IpSourceResult {
    return try {
        IpSourceResult(sourceName, task(), "")
    } catch (error: Exception) {
        Log.w(TAG, "$sourceName failed: msg=${error.message}")
        IpSourceResult(sourceName, null, error.message ?: "")
    }
}

suspend fun lookupAllSources(ip: String): List<IpSourceResult> {
    return withContext(Dispatchers.IO) {
        coroutineScope {
            val tasks = listOf(
                async { wrapSource("太平洋 whois（国内）") { fetchPconline(ip) } },
                async { wrapSource("百度 opendata（国内）") { fetchBaidu(ip) } },
                async { wrapSource("ip-api.com") { fetchIpApi(ip) } },
                async { wrapSource("ipinfo.io") { fetchIpInfo(ip) } }
            )
            tasks.awaitAll()
        }
    }
}

suspend fun getLocalIpAddress(): String {
    return withContext(Dispatchers.IO) {
        var result = ""
        try {
            val interfaces = NetworkInterface.getNetworkInterfaces()
            if (interfaces != null) {
                while (interfaces.hasMoreElements()) {
                    val nic = interfaces.nextElement() ?: continue
                    val usable = try {
                        nic.isUp && !nic.isLoopback
                    } catch (error: Exception) {
                        false
                    }
                    if (!usable) {
                        continue
                    }
                    for (addr in nic.inetAddresses) {
                        if (result.isEmpty() || addr is Inet4Address) {
                            val hostAddr = addr.hostAddress
                            if (hostAddr != null) {
                                result = hostAddr
                            }
                            if (addr is Inet4Address) {
                                break
                            }
                        }
                    }
                    if (result.contains('.')) {
                        break
                    }
                }
            }
        } catch (error: Exception) {
            result = ""
        }
        result
    }
}
