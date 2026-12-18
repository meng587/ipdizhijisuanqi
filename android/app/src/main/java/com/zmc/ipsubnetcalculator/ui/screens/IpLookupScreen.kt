package com.zmc.ipsubnetcalculator.ui.screens

import android.graphics.BitmapFactory
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Refresh
import androidx.compose.material.icons.outlined.Search
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.zmc.ipsubnetcalculator.model.DnsLeakResult
import com.zmc.ipsubnetcalculator.model.IpAdviceLevel
import com.zmc.ipsubnetcalculator.model.IpDisplayResult
import com.zmc.ipsubnetcalculator.model.IpInsightReport
import com.zmc.ipsubnetcalculator.model.IpInsightType
import com.zmc.ipsubnetcalculator.model.IpNativeKind
import com.zmc.ipsubnetcalculator.model.IpSceneAdvice
import com.zmc.ipsubnetcalculator.model.RiskSourceResult
import com.zmc.ipsubnetcalculator.model.StunMultiProbeResult
import com.zmc.ipsubnetcalculator.model.buildDisplayResults
import com.zmc.ipsubnetcalculator.model.buildIpInsight
import com.zmc.ipsubnetcalculator.model.buildSceneAdvice
import com.zmc.ipsubnetcalculator.model.commonGeoPrefixTokens
import com.zmc.ipsubnetcalculator.model.fetchAllRiskSources
import com.zmc.ipsubnetcalculator.model.fetchSelfIpv4
import com.zmc.ipsubnetcalculator.model.getLocalIpAddress
import com.zmc.ipsubnetcalculator.model.lookupAllSources
import com.zmc.ipsubnetcalculator.model.probeDnsLeak
import com.zmc.ipsubnetcalculator.model.probeStunAllServers
import com.zmc.ipsubnetcalculator.model.sanitizeIpV4Text
import com.zmc.ipsubnetcalculator.model.validateCompleteIp
import com.zmc.ipsubnetcalculator.model.validateIpInput
import com.zmc.ipsubnetcalculator.ui.CopyFeedback
import com.zmc.ipsubnetcalculator.ui.Haptics
import com.zmc.ipsubnetcalculator.ui.components.AppTextField
import com.zmc.ipsubnetcalculator.ui.components.ErrorRowArea
import com.zmc.ipsubnetcalculator.ui.components.InputError
import com.zmc.ipsubnetcalculator.ui.components.PanelScaffold
import com.zmc.ipsubnetcalculator.ui.components.SectionLabel
import com.zmc.ipsubnetcalculator.ui.rememberPerformCopy
import com.zmc.ipsubnetcalculator.ui.theme.LocalAppColors
import java.net.URL
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlin.math.roundToInt

/** 移植自 HarmonyOS IpLookupPanel.ets（IP 查询） */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun IpLookupScreen(onBack: () -> Unit) {
    val c = LocalAppColors.current
    val view = LocalView.current
    val scope = rememberCoroutineScope()
    val performCopy = rememberPerformCopy()

    var ipTab by remember { mutableStateOf(0) }
    var ipLookupText by remember { mutableStateOf("") }
    var ipLooking by remember { mutableStateOf(false) }
    var localIpText by remember { mutableStateOf("") }
    var ipDisplayResults by remember { mutableStateOf(listOf<IpDisplayResult>()) }
    var ipInsight by remember { mutableStateOf<IpInsightReport?>(null) }
    var sceneAdvices by remember { mutableStateOf(listOf<IpSceneAdvice>()) }
    var insightLoading by remember { mutableStateOf(false) }
    var ipLookupError by remember { mutableStateOf("") }
    var stunChecking by remember { mutableStateOf(false) }
    var stunMulti by remember { mutableStateOf<StunMultiProbeResult?>(null) }
    var httpExitIp by remember { mutableStateOf("") }
    var stunVerdict by remember { mutableStateOf("") }
    var stunVerdictLevel by remember { mutableStateOf(0) }
    var dnsLeak by remember { mutableStateOf<DnsLeakResult?>(null) }
    var dnsChecking by remember { mutableStateOf(false) }
    var riskSources by remember { mutableStateOf(listOf<RiskSourceResult>()) }
    var riskChecking by remember { mutableStateOf(false) }
    var errorText by remember { mutableStateOf("") }
    var copiedRowId by remember { mutableStateOf("") }

    fun setError(message: String) {
        errorText = message
    }

    fun handleIpLookupChange(text: String) {
        val cleaned = sanitizeIpV4Text(text)
        ipLookupText = cleaned
        ipLookupError = validateIpInput(cleaned)
    }

    fun refreshLocalIp() {
        scope.launch {
            try {
                val ip = getLocalIpAddress()
                localIpText = if (ip.isNotEmpty()) ip else "未获取到"
            } catch (error: Exception) {
                localIpText = "未获取到"
            }
        }
    }

    fun rebuildScenes() {
        val report = ipInsight ?: return
        var abuseScore = -1
        var sum = 0
        var count = 0
        for (i in riskSources.indices) {
            val src = riskSources[i]
            if (src.errorText.isEmpty() && src.riskScore >= 0) {
                sum += src.riskScore
                count++
                if (src.sourceName == "AbuseIPDB") {
                    abuseScore = src.riskScore
                }
            }
        }
        val externalRisk = if (count > 0) (sum.toDouble() / count).roundToInt() else -1
        sceneAdvices = buildSceneAdvice(report.ipType, report.proxyTagged,
            report.nativeKind, report.geoCountryCode, abuseScore, externalRisk)
    }

    fun fetchRiskFor(targetIp: String) {
        if (targetIp.isEmpty() || targetIp == "—") {
            riskChecking = false
            return
        }
        scope.launch {
            try {
                val sources = fetchAllRiskSources(targetIp)
                riskChecking = false
                riskSources = sources
                rebuildScenes()
            } catch (error: Exception) {
                riskChecking = false
                riskSources = emptyList()
            }
        }
    }

    fun finalRiskScore(): Int {
        val report = ipInsight ?: return -1
        var total = report.riskScore
        var count = 1
        for (i in riskSources.indices) {
            val src = riskSources[i]
            if (src.errorText.isEmpty() && src.riskScore >= 0) {
                total += src.riskScore
                count++
            }
        }
        return (total.toDouble() / count).roundToInt()
    }

    fun riskSourceValueText(src: RiskSourceResult): String {
        if (src.riskScore >= 0) {
            val detail = if (src.detailText.isNotEmpty()) "（${src.detailText}）" else ""
            return "${src.riskScore} / 100$detail"
        }
        if (!src.configured) {
            return "未配置 key"
        }
        if (src.errorText.lowercase().contains("insufficient credits")) {
            return "本月额度用尽，月初自动重置"
        }
        return "不可用"
    }

    fun riskScoreColor(score: Int): Color {
        if (score >= 0 && score <= 24) {
            return c.successText
        }
        if (score >= 60) {
            return c.errorText
        }
        return c.warnText
    }

    fun riskScoreLabel(score: Int): String {
        if (score >= 0 && score <= 24) {
            return "低风险"
        }
        if (score >= 60) {
            return "高风险"
        }
        return "中风险"
    }

    fun dnsVerdictLevelOf(): Int {
        val r = dnsLeak ?: return 0
        if (r.errorText.isNotEmpty()) {
            return 0
        }
        if (r.dnsGeo.isEmpty() || r.clientGeo.isEmpty()) {
            return 1
        }
        val common = commonGeoPrefixTokens(r.dnsGeo, r.clientGeo)
        if (common == 0) {
            return 1
        }
        if (r.ednsIp.isNotEmpty() && r.ednsGeo.isNotEmpty()
            && commonGeoPrefixTokens(r.ednsGeo, r.clientGeo) == 0) {
            return 1
        }
        return 2
    }

    fun dnsVerdictColorOf(): Color {
        val level = dnsVerdictLevelOf()
        if (level == 2) {
            return c.successText
        }
        if (level == 1) {
            return c.warnText
        }
        return c.errorText
    }

    fun dnsVerdictTextOf(): String {
        val r = dnsLeak ?: return ""
        if (r.errorText.isNotEmpty()) {
            return r.errorText
        }
        if (r.dnsGeo.isEmpty() || r.clientGeo.isEmpty()) {
            return "已获取出口 IP，但归属信息不足，无法判断地区一致性"
        }
        val common = commonGeoPrefixTokens(r.dnsGeo, r.clientGeo)
        val ednsMismatch = r.ednsIp.isNotEmpty() && r.ednsGeo.isNotEmpty()
            && commonGeoPrefixTokens(r.ednsGeo, r.clientGeo) == 0
        if (common == 0) {
            return "DNS 解析出口与 HTTP 出口不在同一地区：若正在使用 VPN，说明 DNS 请求绕过了隧道（DNS 泄露）；否则多为公共 DNS 或分流规则所致"
        }
        if (ednsMismatch) {
            return "DNS 与 HTTP 出口同地区，但 EDNS 携带的子网归属不同，可能暴露真实位置"
        }
        return "DNS 解析出口与 HTTP 出口同地区，未发现 DNS 泄露迹象"
    }

    fun startStunCheck() {
        if (stunChecking) {
            return
        }
        stunChecking = true
        stunMulti = null
        httpExitIp = ""
        stunVerdict = ""
        stunVerdictLevel = 0
        scope.launch {
            try {
                val multi = probeStunAllServers()
                stunMulti = multi
                val httpIp = fetchSelfIpv4()
                stunChecking = false
                httpExitIp = if (httpIp.isNotEmpty()) httpIp else "未获取到"
                if (multi.okCount == 0) {
                    stunVerdict = "所有 STUN 服务器均探测失败，UDP 3478 可能被拦截"
                    stunVerdictLevel = 0
                    return@launch
                }
                if (httpIp.isEmpty()) {
                    stunVerdict = "HTTP 出口未获取到，无法完成出口比对"
                    stunVerdictLevel = 0
                    return@launch
                }
                val exits = multi.distinctIps
                if (exits.size > 1) {
                    stunVerdict = "检测到 ${exits.size} 个不同 UDP 出口：不同 STUN 服务器返回不同出口 IP，可能存在按目的地分流或多重 NAT"
                    stunVerdictLevel = 1
                    return@launch
                }
                if (exits[0] == httpIp) {
                    stunVerdict = "未检测到泄露：所有 STUN 服务器出口一致，且与 HTTP 出口一致"
                    stunVerdictLevel = 2
                } else {
                    stunVerdict = "检测到出口不一致：UDP 与 HTTP 走不同出口，可能存在代理分流或多重 NAT"
                    stunVerdictLevel = 1
                }
            } catch (error: Exception) {
                stunChecking = false
                stunVerdict = "检测失败：${error.message ?: ""}"
                stunVerdictLevel = 0
            }
        }
    }

    fun startIpLookup() {
        if (ipLooking) {
            return
        }
        val ip = ipLookupText.trim()
        if (ip.isNotEmpty()) {
            val ipError = validateCompleteIp(ip)
            if (ipError.isNotEmpty() && ipError != "请输入主机地址") {
                ipLookupError = ipError
                return
            }
        }
        errorText = ""
        ipDisplayResults = emptyList()
        ipInsight = null
        sceneAdvices = emptyList()
        insightLoading = true
        riskSources = emptyList()
        riskChecking = true
        scope.launch {
            try {
                val report = buildIpInsight(ip)
                insightLoading = false
                ipInsight = report
                sceneAdvices = report.scenes
                fetchRiskFor(report.queryIp)
            } catch (error: Exception) {
                insightLoading = false
                ipInsight = null
                sceneAdvices = emptyList()
                if (ip.isNotEmpty()) {
                    fetchRiskFor(ip)
                } else {
                    try {
                        val selfIp = fetchSelfIpv4()
                        fetchRiskFor(selfIp)
                    } catch (error2: Exception) {
                        riskChecking = false
                    }
                }
            }
        }
        startStunCheck()
        dnsLeak = null
        dnsChecking = true
        scope.launch {
            try {
                dnsLeak = probeDnsLeak()
            } catch (error: Exception) {
                dnsLeak = null
            } finally {
                dnsChecking = false
            }
        }
        ipLooking = true
        scope.launch {
            try {
                val results = lookupAllSources(ip)
                ipLooking = false
                ipDisplayResults = buildDisplayResults(results)
                var hasSuccess = false
                for (i in results.indices) {
                    if (results[i].info != null) {
                        hasSuccess = true
                        break
                    }
                }
                if (!hasSuccess) {
                    setError("查询失败：所有数据源均未返回结果，请检查网络后重试")
                }
            } catch (error: Exception) {
                ipLooking = false
                setError("查询失败：${error.message ?: ""}")
            }
        }
    }

    fun copyRowValue(rowId: String, text: String) {
        val feedback = CopyFeedback()
        feedback.onCopied = { copiedId -> copiedRowId = copiedId }
        performCopy(feedback, rowId, text, -1f, -1f)
    }

    fun nativeBadgeText(nativeKind: IpNativeKind): String {
        if (nativeKind == IpNativeKind.NATIVE) {
            return "原生 IP"
        }
        if (nativeKind == IpNativeKind.NON_NATIVE) {
            return "非原生 IP"
        }
        return "原生性未知"
    }

    fun nativeBadgeColor(nativeKind: IpNativeKind): Color {
        if (nativeKind == IpNativeKind.NATIVE) {
            return c.successText
        }
        if (nativeKind == IpNativeKind.NON_NATIVE) {
            return c.warnText
        }
        return c.textSecondary
    }

    fun nativeBadgeBg(nativeKind: IpNativeKind): Color {
        if (nativeKind == IpNativeKind.NATIVE) {
            return c.successSoft
        }
        if (nativeKind == IpNativeKind.NON_NATIVE) {
            return c.warnSoft
        }
        return c.neutralSoft
    }

    fun ipTypeBadgeColor(ipType: IpInsightType): Color {
        if (ipType == IpInsightType.DATACENTER) {
            return c.warnText
        }
        if (ipType == IpInsightType.MOBILE) {
            return c.primary
        }
        if (ipType == IpInsightType.RESIDENTIAL) {
            return c.successText
        }
        return c.textSecondary
    }

    fun ipTypeBadgeBg(ipType: IpInsightType): Color {
        if (ipType == IpInsightType.DATACENTER) {
            return c.warnSoft
        }
        if (ipType == IpInsightType.MOBILE) {
            return c.primarySoft
        }
        if (ipType == IpInsightType.RESIDENTIAL) {
            return c.successSoft
        }
        return c.neutralSoft
    }

    fun adviceTextColor(level: IpAdviceLevel): Color {
        if (level == IpAdviceLevel.RECOMMENDED) {
            return c.successText
        }
        if (level == IpAdviceLevel.NOT_RECOMMENDED) {
            return c.errorText
        }
        return c.warnText
    }

    fun stunVerdictColor(): Color {
        if (stunVerdictLevel == 2) {
            return c.successText
        }
        if (stunVerdictLevel == 1) {
            return c.warnText
        }
        return c.errorText
    }

    val onCopyRow: (String, String) -> Unit = { rowId, text -> copyRowValue(rowId, text) }

    LaunchedEffect(Unit) { refreshLocalIp() }

    PanelScaffold(
        title = "IP 查询",
        onBack = onBack,
        trailingText = "复制报告",
        onTrailing = {
            val lines = ipDisplayResults.mapNotNull { item ->
                item.info?.let { info -> "${info.query} ${info.country} ${info.region} ${info.city}" }
            }
            if (lines.isNotEmpty()) {
                copyRowValue("lookup_report", lines.joinToString("\n"))
            }
        }
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 4.dp),
            horizontalArrangement = Arrangement.spacedBy(8.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            AppTextField(
                value = ipLookupText,
                onValueChange = { text -> handleIpLookupChange(text) },
                placeholder = "输入 IP 地址，如 8.8.8.8",
                isError = ipLookupError.isNotEmpty(),
                highlightFocus = true,
                singleLine = true,
                modifier = Modifier.weight(1f)
            )
            Box(
                modifier = Modifier
                    .size(46.dp)
                    .clip(RoundedCornerShape(14.dp))
                    .background(Brush.linearGradient(listOf(c.gradientStart, c.gradientEnd)))
                    .clickable(enabled = !ipLooking) { startIpLookup() },
                contentAlignment = Alignment.Center
            ) {
                if (ipLooking) {
                    CircularProgressIndicator(
                        modifier = Modifier.size(18.dp),
                        color = Color.White,
                        strokeWidth = 2.dp
                    )
                } else {
                    Icon(
                        imageVector = Icons.Outlined.Search,
                        contentDescription = "查询",
                        tint = Color.White,
                        modifier = Modifier.size(20.dp)
                    )
                }
            }
        }
        InputError(errorText = ipLookupError)
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 8.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text(
                text = "本机内网 IP  ${if (localIpText.isNotEmpty()) localIpText else "获取中…"}",
                fontSize = 11.sp,
                color = c.textSecondary,
                modifier = Modifier.weight(1f)
            )
            Icon(
                imageVector = Icons.Outlined.Refresh,
                contentDescription = null,
                tint = c.textSecondary,
                modifier = Modifier
                    .size(15.dp)
                    .clickable {
                        Haptics.tick(view)
                        localIpText = ""
                        refreshLocalIp()
                    }
            )
        }
        ErrorRowArea(errorText = errorText)
        val heroItem = ipDisplayResults.firstOrNull { it.info != null }
        if (heroItem != null || ipInsight != null) {
            val heroInfo = heroItem?.info
            val heroCity = when {
                heroInfo != null && heroInfo.region.isNotEmpty() && heroInfo.city.isNotEmpty() && heroInfo.region != heroInfo.city -> "${heroInfo.region} · ${heroInfo.city}"
                heroInfo != null && heroInfo.city.isNotEmpty() -> heroInfo.city
                heroInfo != null && heroInfo.region.isNotEmpty() -> heroInfo.region
                heroInfo != null && heroInfo.country.isNotEmpty() -> heroInfo.country
                heroInfo != null -> heroInfo.query
                ipInsight != null -> ipInsight!!.queryIp
                else -> "—"
            }
            val heroIspText = heroItem?.ispText ?: ""
            val heroAsText = ipInsight?.asText ?: ""
            val heroIsp = when {
                heroIspText.isNotEmpty() && heroAsText.isNotEmpty() -> "$heroIspText · $heroAsText"
                heroIspText.isNotEmpty() -> heroIspText
                else -> heroAsText
            }
            val heroScore = finalRiskScore()
            val heroBadges = mutableListOf<Triple<String, Color, Color>>()
            val heroInsight = ipInsight
            if (heroInsight != null) {
                heroBadges.add(Triple(heroInsight.ipTypeText, ipTypeBadgeColor(heroInsight.ipType), ipTypeBadgeBg(heroInsight.ipType)))
                heroBadges.add(Triple(nativeBadgeText(heroInsight.nativeKind), nativeBadgeColor(heroInsight.nativeKind), nativeBadgeBg(heroInsight.nativeKind)))
                if (heroInsight.proxyTagged) {
                    heroBadges.add(Triple("代理 / VPN", c.errorText, c.dangerSoft))
                }
            }
            IpConclusionHero(
                city = heroCity,
                ispLine = heroIsp,
                score = heroScore,
                scoreColor = riskScoreColor(heroScore),
                scoreLabel = riskScoreLabel(heroScore),
                badges = heroBadges
            )
        }
        ipDisplayResults.forEach { item ->
            IpDisplayCard(item = item, onCopy = onCopyRow)
        }
        if (insightLoading || stunChecking || dnsChecking || riskChecking) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 12.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(6.dp)
            ) {
                CircularProgressIndicator(
                    modifier = Modifier.size(14.dp),
                    color = c.primary,
                    strokeWidth = 2.dp
                )
                Text(
                    text = "正在解读 IP 质量并检测出口泄露…",
                    fontSize = 12.sp,
                    color = c.textSecondary
                )
            }
        }
        val insight = ipInsight
        val multi = stunMulti
        val leak = dnsLeak
        if (insight != null || multi != null || stunVerdict.isNotEmpty() || leak != null) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 12.dp)
                    .clip(RoundedCornerShape(16.dp))
                    .background(c.cardBg)
                    .border(1.dp, c.cardBorder, RoundedCornerShape(16.dp))
                    .padding(12.dp)
            ) {
                if (insight != null) {
                    IpTabBar(selected = ipTab, onSelect = { ipTab = it })
                }
                if (insight != null && ipTab == 0) {
                    FlowRow(modifier = Modifier.fillMaxWidth()) {
                        InsightBadge(
                            badgeText = insight.ipTypeText,
                            badgeTextColor = ipTypeBadgeColor(insight.ipType),
                            badgeBgColor = ipTypeBadgeBg(insight.ipType)
                        )
                        InsightBadge(
                            badgeText = nativeBadgeText(insight.nativeKind),
                            badgeTextColor = nativeBadgeColor(insight.nativeKind),
                            badgeBgColor = nativeBadgeBg(insight.nativeKind)
                        )
                        if (insight.proxyTagged) {
                            InsightBadge(
                                badgeText = "代理 / VPN",
                                badgeTextColor = c.errorText,
                                badgeBgColor = c.dangerSoft
                            )
                        }
                    }
                    InfoLine(lineLabel = "ASN", lineValue = insight.asText, onCopy = onCopyRow)
                    InfoLine(lineLabel = "IP 范围", lineValue = insight.ipRangeText, onCopy = onCopyRow)
                    InfoLine(
                        lineLabel = "IP 注册地",
                        lineValue = if (insight.registeredCountry.isNotEmpty()) insight.registeredCountry else "—",
                        onCopy = onCopyRow
                    )
                    InfoLine(lineLabel = "反向解析", lineValue = insight.reverseDns, onCopy = onCopyRow)
                    Text(
                        text = insight.ipTypeDesc,
                        fontSize = 12.sp,
                        color = c.textSecondary,
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(top = 6.dp)
                    )
                    Text(
                        text = insight.nativeDesc,
                        fontSize = 12.sp,
                        color = c.textSecondary,
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(top = 4.dp)
                    )
                    Text(
                        text = insight.riskSummary,
                        fontSize = 12.sp,
                        color = c.textSecondary,
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(top = 4.dp)
                    )
                }
                if (insight != null && ipTab == 1) {
                    val score = finalRiskScore()
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(top = 2.dp, bottom = 4.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text(
                            text = "综合风控分",
                            fontSize = 12.sp,
                            color = c.textSecondary
                        )
                        Spacer(modifier = Modifier.weight(1f))
                        Text(
                            text = if (score >= 0) score.toString() else "…",
                            fontSize = 24.sp,
                            fontWeight = FontWeight.Bold,
                            color = riskScoreColor(score)
                        )
                        Text(
                            text = " / 100 ${riskScoreLabel(score)}",
                            fontSize = 12.sp,
                            color = riskScoreColor(score)
                        )
                    }
                    if (riskSources.isNotEmpty()) {
                        riskSources.forEachIndexed { idx, src ->
                            val srcColor = riskScoreColor(src.riskScore)
                            val srcDesc = if (src.errorText.isNotEmpty()) src.errorText else src.detailText.ifEmpty { "暂无描述" }
                            val srcValue = if (src.riskScore >= 0) src.riskScore.toString() else riskSourceValueText(src)
                            RiskSourceRow(
                                idx = idx,
                                name = src.sourceName,
                                desc = srcDesc,
                                score = src.riskScore,
                                scoreColor = srcColor,
                                valueText = srcValue,
                                onCopy = onCopyRow
                            )
                        }
                    }
                    HorizontalDivider(
                        color = c.divider,
                        modifier = Modifier.padding(top = 8.dp, bottom = 6.dp)
                    )
                    Text(
                        text = "场景建议",
                        fontSize = 12.sp,
                        fontWeight = FontWeight.Medium,
                        color = c.textPrimary,
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(bottom = 2.dp)
                    )
                    sceneAdvices.chunked(3).forEach { rowScenes ->
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(top = 2.dp),
                            horizontalArrangement = Arrangement.spacedBy(8.dp)
                        ) {
                            rowScenes.forEach { scene ->
                                val chipBg = when (scene.adviceLevel) {
                                    IpAdviceLevel.RECOMMENDED -> c.successSoft
                                    IpAdviceLevel.NOT_RECOMMENDED -> c.dangerSoft
                                    else -> c.warnSoft
                                }
                                SceneAdviceChip(
                                    sceneName = scene.sceneName,
                                    adviceText = scene.adviceText,
                                    adviceColor = adviceTextColor(scene.adviceLevel),
                                    chipBg = chipBg,
                                    modifier = Modifier.weight(1f)
                                )
                            }
                            repeat(3 - rowScenes.size) {
                                Spacer(modifier = Modifier.weight(1f))
                            }
                        }
                    }
                }
                if (insight == null || ipTab == 2) {
                if (multi != null || httpExitIp.isNotEmpty() || stunVerdict.isNotEmpty()) {
                    HorizontalDivider(
                        color = c.divider,
                        modifier = Modifier.padding(top = 10.dp, bottom = 6.dp)
                    )
                    Text(
                        text = "泄露检测（UDP / HTTP 出口比对，原理同浏览器 WebRTC 泄露检测）",
                        fontSize = 12.sp,
                        fontWeight = FontWeight.Medium,
                        color = c.textPrimary,
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(bottom = 2.dp)
                    )
                    if (multi != null) {
                        multi.servers.forEach { server ->
                            InfoLine(
                                lineLabel = server.host,
                                lineValue = if (server.stunIp.isNotEmpty()) server.stunIp else "探测失败",
                                onCopy = onCopyRow
                            )
                        }
                    }
                    if (httpExitIp.isNotEmpty()) {
                        InfoLine(lineLabel = "HTTP 出口", lineValue = httpExitIp, onCopy = onCopyRow)
                    }
                    if (stunVerdict.isNotEmpty()) {
                        Text(
                            text = stunVerdict,
                            fontSize = 12.sp,
                            color = stunVerdictColor(),
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(top = 6.dp)
                        )
                    }
                }
                if (leak != null) {
                    HorizontalDivider(
                        color = c.divider,
                        modifier = Modifier.padding(top = 10.dp, bottom = 6.dp)
                    )
                    Text(
                        text = "DNS 泄露检测（解析出口归属比对，原理同 dnsleaktest.com）",
                        fontSize = 12.sp,
                        fontWeight = FontWeight.Medium,
                        color = c.textPrimary,
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(bottom = 2.dp)
                    )
                    if (leak.errorText.isNotEmpty()) {
                        Text(
                            text = leak.errorText,
                            fontSize = 12.sp,
                            color = c.errorText,
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(top = 6.dp)
                        )
                    } else {
                        InfoLine(lineLabel = "DNS 解析出口", lineValue = leak.dnsIp, onCopy = onCopyRow)
                        InfoLine(lineLabel = "解析出口归属", lineValue = leak.dnsGeo, onCopy = onCopyRow)
                        if (leak.ednsIp.isNotEmpty()) {
                            InfoLine(lineLabel = "EDNS 子网", lineValue = leak.ednsIp, onCopy = onCopyRow)
                        }
                        InfoLine(lineLabel = "HTTP 出口归属", lineValue = leak.clientGeo, onCopy = onCopyRow)
                        Text(
                            text = dnsVerdictTextOf(),
                            fontSize = 12.sp,
                            color = dnsVerdictColorOf(),
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(top = 6.dp)
                        )
                    }
                }
                    if (insight != null && multi == null && httpExitIp.isEmpty() && stunVerdict.isEmpty() && leak == null) {
                        Text(
                            text = "泄露检测结果尚未返回或不可用",
                            fontSize = 12.sp,
                            color = c.textSecondary,
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(top = 6.dp)
                        )
                    }
                }
}
        }
        var sourceExpanded by remember { mutableStateOf(false) }
        Column(modifier = Modifier.fillMaxWidth().padding(top = 6.dp)) {
            Row(
                modifier = Modifier.fillMaxWidth().height(28.dp).clickable { sourceExpanded = !sourceExpanded },
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Text("数据说明", fontSize = 11.sp, fontWeight = FontWeight.Medium, color = c.primary)
                Text(
                    "归属与风控信息仅供参考",
                    fontSize = 11.sp,
                    color = c.textSecondary,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.weight(1f)
                )
                Text(if (sourceExpanded) "收起" else "查看来源", fontSize = 11.sp, fontWeight = FontWeight.Medium, color = c.primary)
            }
            if (sourceExpanded) {
                Text(
                    text = "归属数据来自 太平洋 whois / 百度 / ip-api.com / ipinfo.io；解读与检测数据来自 ip-api.com / stat.ripe.net / edns.ip-api.com / proxycheck.io / AbuseIPDB / IPQualityScore / STUN 服务器（cloudflare / bilibili / miwifi / qq），仅供参考",
                    fontSize = 11.sp,
                    color = c.textSecondary,
                    modifier = Modifier.fillMaxWidth()
                )
            }
        }
    }
}

@Composable
private fun InfoLine(lineLabel: String, lineValue: String, onCopy: (String, String) -> Unit) {
    val c = LocalAppColors.current
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clickable { if (lineValue.isNotEmpty()) onCopy("info_$lineLabel", lineValue) }
            .padding(top = 8.dp, bottom = 8.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Text(
            text = lineLabel,
            fontSize = 12.sp,
            color = c.textSecondary
        )
        Spacer(modifier = Modifier.weight(0.4f))
        Text(
            text = if (lineValue.isNotEmpty()) lineValue else "-",
            fontSize = 13.sp,
            color = c.textPrimary,
            fontFamily = FontFamily.Monospace,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.weight(0.6f, fill = false)
        )
    }
}

@Composable
private fun CountryInfoLine(lineLabel: String, lineValue: String, flagCode: String, onCopy: (String, String) -> Unit) {
    val c = LocalAppColors.current
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clickable { if (lineValue.isNotEmpty()) onCopy("country_$lineLabel", lineValue) }
            .padding(top = 8.dp, bottom = 8.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Text(
            text = lineLabel,
            fontSize = 12.sp,
            color = c.textSecondary
        )
        Spacer(modifier = Modifier.weight(0.45f))
        Row(
            modifier = Modifier.weight(0.55f),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(6.dp)
        ) {
            if (flagCode.length == 2) {
                FlagImage(flagCode = flagCode)
            }
            Text(
                text = if (lineValue.isNotEmpty()) lineValue else "-",
                fontSize = 13.sp,
                color = c.textPrimary,
                fontFamily = FontFamily.Monospace,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                modifier = Modifier.weight(1f, fill = false)
            )
        }
    }
}

@Composable
private fun FlagImage(flagCode: String) {
    var bitmap by remember(flagCode) { mutableStateOf<ImageBitmap?>(null) }
    LaunchedEffect(flagCode) {
        bitmap = withContext(Dispatchers.IO) {
            try {
                val url = URL("https://flagcdn.com/w160/${flagCode.lowercase()}.png")
                url.openStream().use { stream ->
                    BitmapFactory.decodeStream(stream)?.asImageBitmap()
                }
            } catch (error: Exception) {
                null
            }
        }
    }
    val bmp = bitmap
    if (bmp != null) {
        Image(
            bitmap = bmp,
            contentDescription = null,
            contentScale = ContentScale.Crop,
            modifier = Modifier
                .width(20.dp)
                .height(14.dp)
                .clip(RoundedCornerShape(2.dp))
        )
    }
}

@Composable
private fun InsightBadge(badgeText: String, badgeTextColor: Color, badgeBgColor: Color) {
    Text(
        text = badgeText,
        fontSize = 11.sp,
        fontWeight = FontWeight.Medium,
        color = badgeTextColor,
        modifier = Modifier
            .clip(RoundedCornerShape(9.dp))
            .background(badgeBgColor)
            .padding(start = 8.dp, top = 3.dp, end = 8.dp, bottom = 3.dp)
    )
}

@Composable
private fun SceneAdviceRow(sceneName: String, adviceText: String, adviceColor: Color) {
    val c = LocalAppColors.current
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(top = 6.dp, bottom = 6.dp)
    ) {
        Text(
            text = sceneName,
            fontSize = 12.sp,
            color = c.textSecondary
        )
        Spacer(modifier = Modifier.weight(1f))
        Text(
            text = adviceText,
            fontSize = 12.sp,
            color = adviceColor
        )
    }
}

@Composable
private fun IpDisplayCard(item: IpDisplayResult, onCopy: (String, String) -> Unit) {
    val c = LocalAppColors.current
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .padding(top = 12.dp)
            .clip(RoundedCornerShape(16.dp))
            .background(c.cardBg)
            .border(1.dp, c.cardBorder, RoundedCornerShape(16.dp))
            .padding(12.dp)
    ) {
        Text(
            text = item.title,
            fontSize = 14.sp,
            fontWeight = FontWeight.Bold,
            color = c.primary,
            modifier = Modifier
                .fillMaxWidth()
                .padding(bottom = if (item.subtitle.isNotEmpty()) 2.dp else 4.dp)
        )
        if (item.subtitle.isNotEmpty()) {
            Text(
                text = item.subtitle,
                fontSize = 11.sp,
                color = c.textSecondary,
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(bottom = 4.dp)
            )
        }
        val info = item.info
        if (info != null) {
            InfoLine(lineLabel = "IP 地址", lineValue = info.query, onCopy = onCopy)
            CountryInfoLine(lineLabel = "国家 / 地区", lineValue = info.country, flagCode = info.countryCode, onCopy = onCopy)
            InfoLine(lineLabel = "省份", lineValue = info.region, onCopy = onCopy)
            InfoLine(lineLabel = "城市", lineValue = info.city, onCopy = onCopy)
            InfoLine(lineLabel = "运营商", lineValue = item.ispText, onCopy = onCopy)
            InfoLine(lineLabel = "时区", lineValue = item.timezoneText, onCopy = onCopy)
        } else {
            Text(
                text = "查询失败：${item.detailText}",
                fontSize = 12.sp,
                color = c.errorText,
                modifier = Modifier.fillMaxWidth()
            )
        }
    }
}

@Composable
private fun IpTabBar(selected: Int, onSelect: (Int) -> Unit) {
    val c = LocalAppColors.current
    val titles = listOf("概览", "风控分", "泄露检测")
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .padding(bottom = 8.dp)
    ) {
        Row(modifier = Modifier.fillMaxWidth()) {
            titles.forEachIndexed { idx, title ->
                val active = selected == idx
                Column(
                    modifier = Modifier
                        .weight(1f)
                        .clickable { onSelect(idx) },
                    horizontalAlignment = Alignment.CenterHorizontally
                ) {
                    Text(
                        text = title,
                        fontSize = 13.sp,
                        fontWeight = if (active) FontWeight.Bold else FontWeight.Normal,
                        color = if (active) c.primary else c.textSecondary
                    )
                    Box(
                        modifier = Modifier
                            .padding(top = 6.dp)
                            .width(20.dp)
                            .height(3.dp)
                            .clip(RoundedCornerShape(2.dp))
                            .background(if (active) c.primary else Color.Transparent)
                    )
                }
            }
        }
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .height(1.dp)
                .background(c.divider)
        )
    }
}

private fun sourceShortName(name: String): String {
    val upper = name.uppercase()
    if (upper.contains("ABUSE")) return "AB"
    if (upper.contains("IPQS") || upper.contains("IPQUALITY")) return "IQ"
    if (upper.contains("PROXY")) return "PX"
    return name.take(2).uppercase()
}

private fun sourceIconBg(idx: Int): Color {
    val palette = listOf(Color(0x1AEF4444), Color(0x1A3D6BFF), Color(0x1A0EA5A5))
    return palette[idx % palette.size]
}

private fun sourceIconColor(idx: Int): Color {
    val palette = listOf(Color(0xFFDC3545), Color(0xFF3D6BFF), Color(0xFF0B8A8A))
    return palette[idx % palette.size]
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun IpConclusionHero(
    city: String,
    ispLine: String,
    score: Int,
    scoreColor: Color,
    scoreLabel: String,
    badges: List<Triple<String, Color, Color>>
) {
    val c = LocalAppColors.current
    val pct = if (score < 0) 0f else (score.coerceIn(0, 100) / 100f)
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .padding(top = 12.dp)
            .clip(RoundedCornerShape(18.dp))
            .background(c.cardBg)
            .border(1.dp, c.cardBorder, RoundedCornerShape(18.dp))
            .padding(16.dp)
    ) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column(modifier = Modifier.weight(1f)) {
                if (badges.isNotEmpty()) {
                    FlowRow(modifier = Modifier.fillMaxWidth()) {
                        badges.forEach { (badgeText, badgeTextColor, badgeBgColor) ->
                            InsightBadge(
                                badgeText = badgeText,
                                badgeTextColor = badgeTextColor,
                                badgeBgColor = badgeBgColor
                            )
                        }
                    }
                }
                Text(
                    text = city,
                    fontSize = 22.sp,
                    fontWeight = FontWeight.Bold,
                    color = c.textPrimary,
                    modifier = Modifier.padding(top = 8.dp)
                )
                if (ispLine.isNotEmpty()) {
                    Text(
                        text = ispLine,
                        fontSize = 12.sp,
                        color = c.textSecondary,
                        maxLines = 2,
                        overflow = TextOverflow.Ellipsis,
                        modifier = Modifier.padding(top = 5.dp)
                    )
                }
            }
            Box(
                modifier = Modifier
                    .padding(start = 12.dp)
                    .size(74.dp),
                contentAlignment = Alignment.Center
            ) {
                CircularProgressIndicator(
                    progress = { pct },
                    modifier = Modifier.size(74.dp),
                    color = scoreColor,
                    trackColor = c.sliderTrack,
                    strokeWidth = 7.dp
                )
                Column(horizontalAlignment = Alignment.CenterHorizontally) {
                    Text(
                        text = if (score >= 0) score.toString() else "…",
                        fontSize = 19.sp,
                        fontWeight = FontWeight.Bold,
                        color = scoreColor
                    )
                    Text(
                        text = scoreLabel,
                        fontSize = 9.sp,
                        color = c.textSecondary
                    )
                }
            }
        }
    }
}

@Composable
private fun RiskSourceRow(
    idx: Int,
    name: String,
    desc: String,
    score: Int,
    scoreColor: Color,
    valueText: String,
    onCopy: (String, String) -> Unit
) {
    val c = LocalAppColors.current
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clickable { onCopy(name, valueText) }
            .padding(top = 7.dp, bottom = 7.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Box(
            modifier = Modifier
                .size(34.dp)
                .clip(RoundedCornerShape(10.dp))
                .background(sourceIconBg(idx)),
            contentAlignment = Alignment.Center
        ) {
            Text(
                text = sourceShortName(name),
                fontSize = 11.sp,
                fontWeight = FontWeight.Bold,
                color = sourceIconColor(idx)
            )
        }
        Column(
            modifier = Modifier
                .weight(1f)
                .padding(start = 10.dp, end = 8.dp)
        ) {
            Text(
                text = name,
                fontSize = 13.sp,
                fontWeight = FontWeight.Medium,
                color = c.textPrimary
            )
            Text(
                text = desc,
                fontSize = 11.sp,
                color = c.textSecondary,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                modifier = Modifier.padding(top = 2.dp)
            )
            val meter = if (score <= 0) 0.04f else (score.coerceIn(0, 100) / 100f)
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 6.dp)
                    .height(4.dp)
                    .clip(RoundedCornerShape(2.dp))
                    .background(c.sliderTrack)
            ) {
                Box(
                    modifier = Modifier
                        .fillMaxWidth(meter)
                        .height(4.dp)
                        .clip(RoundedCornerShape(2.dp))
                        .background(scoreColor)
                )
            }
        }
        Text(
            text = if (score >= 0) score.toString() else "—",
            fontSize = 15.sp,
            fontWeight = FontWeight.Bold,
            color = scoreColor
        )
    }
}

@Composable
private fun SceneAdviceChip(
    sceneName: String,
    adviceText: String,
    adviceColor: Color,
    chipBg: Color,
    modifier: Modifier = Modifier
) {
    Column(
        modifier = modifier
            .clip(RoundedCornerShape(12.dp))
            .background(chipBg)
            .padding(start = 10.dp, end = 10.dp, top = 7.dp, bottom = 7.dp)
    ) {
        Text(
            text = sceneName,
            fontSize = 12.sp,
            fontWeight = FontWeight.Medium,
            color = adviceColor
        )
        Text(
            text = adviceText,
            fontSize = 10.sp,
            color = adviceColor,
            modifier = Modifier.padding(top = 2.dp)
        )
    }
}
