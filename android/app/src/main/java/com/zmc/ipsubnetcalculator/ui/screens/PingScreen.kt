package com.zmc.ipsubnetcalculator.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.ContentCopy
import androidx.compose.material.icons.outlined.Terminal
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.zmc.ipsubnetcalculator.model.PingResultItem
import com.zmc.ipsubnetcalculator.model.TcpPinger
import com.zmc.ipsubnetcalculator.model.sanitizeDigitsText
import com.zmc.ipsubnetcalculator.model.sanitizeHostText
import com.zmc.ipsubnetcalculator.model.validateCompleteHost
import com.zmc.ipsubnetcalculator.model.validateCountInput
import com.zmc.ipsubnetcalculator.model.validateHostInput
import com.zmc.ipsubnetcalculator.model.validatePortInput
import com.zmc.ipsubnetcalculator.ui.CopyFeedback
import com.zmc.ipsubnetcalculator.ui.components.AppTextField
import com.zmc.ipsubnetcalculator.ui.components.ErrorRowArea
import com.zmc.ipsubnetcalculator.ui.components.InputError
import com.zmc.ipsubnetcalculator.ui.components.PanelScaffold
import com.zmc.ipsubnetcalculator.ui.components.SectionLabel
import com.zmc.ipsubnetcalculator.ui.rememberPerformCopy
import com.zmc.ipsubnetcalculator.ui.theme.LocalAppColors
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.launch

/** 移植自 HarmonyOS PingPanel.ets（Ping 测试） */
@Composable
fun PingScreen(onBack: () -> Unit, initialHost: String = "", initialPort: String = "80") {
    val c = LocalAppColors.current
    val performCopy = rememberPerformCopy()
    val scope = rememberCoroutineScope()

    var pingHostText by remember { mutableStateOf(initialHost) }
    var pingPortText by remember { mutableStateOf(initialPort.ifBlank { "80" }) }
    var pingCountText by remember { mutableStateOf("4") }
    var pingRunning by remember { mutableStateOf(false) }
    var pingItems by remember { mutableStateOf(listOf<PingResultItem>()) }
    var pingDoneCount by remember { mutableIntStateOf(0) }
    var pingTotalCount by remember { mutableIntStateOf(0) }
    var pingOkCount by remember { mutableIntStateOf(0) }
    var pingAvgMs by remember { mutableIntStateOf(0) }
    var pingHostError by remember { mutableStateOf("") }
    var pingPortError by remember { mutableStateOf("") }
    var pingCountError by remember { mutableStateOf("") }
    var errorText by remember { mutableStateOf("") }
    val tcpPinger = remember { TcpPinger() }

    fun formatHostPort(host: String, port: Int): String {
        if (host.contains(":")) {
            return "[$host]:$port"
        }
        return "$host:$port"
    }

    fun copyPingResult() {
        val host = pingHostText.trim()
        val port = pingPortText.toIntOrNull(10) ?: 0
        var text = "Ping ${formatHostPort(host, port)} x${pingCountText}\n"
        for (item in pingItems) {
            text += "#${item.seq} ${if (item.latencyMs >= 0) "${item.latencyMs} ms" else "超时"}\n"
        }
        val lossPercent = Math.round((pingDoneCount - pingOkCount) * 100.0 / pingDoneCount)
        text += "平均 $pingAvgMs ms，丢包率 $lossPercent%"
        val feedback = CopyFeedback()
        performCopy(feedback, "ping_result", text, -1f, -1f)
    }

    fun openTelnetFromPing() {
        tcpPinger.cancel()
        pingRunning = false
    }

    fun handlePingHostChange(text: String) {
        val cleaned = sanitizeHostText(text)
        if (cleaned == pingHostText) {
            pingHostText = ""
        }
        pingHostText = cleaned
        pingHostError = validateHostInput(cleaned)
    }

    fun handlePingPortChange(text: String) {
        pingPortText = sanitizeDigitsText(text)
        pingPortError = validatePortInput(pingPortText)
    }

    fun handlePingCountChange(text: String) {
        pingCountText = sanitizeDigitsText(text)
        pingCountError = validateCountInput(pingCountText, 10)
    }

    fun togglePing() {
        if (pingRunning) {
            tcpPinger.cancel()
            return
        }
        val host = pingHostText.trim()
        val hostError = validateCompleteHost(host)
        if (hostError.isNotEmpty()) {
            pingHostError = hostError
            return
        }
        val port = pingPortText.toIntOrNull(10)
        if (port == null || port < 1 || port > 65535) {
            pingPortError = "端口范围 1-65535"
            return
        }
        val count = pingCountText.toIntOrNull(10)
        if (count == null || count < 1 || count > 10) {
            pingCountError = "测试次数范围 1-10"
            return
        }
        errorText = ""
        pingRunning = true
        pingItems = listOf()
        pingDoneCount = 0
        pingTotalCount = count
        pingOkCount = 0
        pingAvgMs = 0
        scope.launch {
            try {
                var pingTotalMs = 0L
                tcpPinger.ping(host, port, count, 2000) { item ->
                    pingItems = pingItems + item
                    pingDoneCount = item.seq
                    if (item.latencyMs >= 0) {
                        pingOkCount += 1
                        pingTotalMs += item.latencyMs
                        pingAvgMs = Math.round(pingTotalMs.toDouble() / pingOkCount).toInt()
                    }
                }
                pingRunning = false
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                pingRunning = false
                errorText = "测试失败：${e.message}"
            }
        }
    }

    PanelScaffold(title = "Ping 测试", onBack = onBack) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(16.dp))
                .background(c.cardBg)
                .border(1.dp, c.cardBorder, RoundedCornerShape(16.dp))
                .padding(12.dp)
        ) {
            SectionLabel(labelText = "主机地址")
            AppTextField(
                value = pingHostText,
                onValueChange = { text -> handlePingHostChange(text) },
                placeholder = "例如 192.168.1.1 或 240e::1",
                isError = pingHostError.isNotEmpty(),
                modifier = Modifier.padding(top = 6.dp)
            )
            InputError(errorText = pingHostError)
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 2.dp),
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Column(modifier = Modifier.weight(1f)) {
                    SectionLabel(labelText = "端口")
                    AppTextField(
                        value = pingPortText,
                        onValueChange = { text -> handlePingPortChange(text) },
                        placeholder = "例如 80",
                        isError = pingPortError.isNotEmpty(),
                        modifier = Modifier.padding(top = 6.dp)
                    )
                    InputError(errorText = pingPortError)
                }
                Column(modifier = Modifier.weight(1f)) {
                    SectionLabel(labelText = "次数（1-10）")
                    AppTextField(
                        value = pingCountText,
                        onValueChange = { text -> handlePingCountChange(text) },
                        placeholder = "例如 4",
                        isError = pingCountError.isNotEmpty(),
                        modifier = Modifier.padding(top = 6.dp)
                    )
                    InputError(errorText = pingCountError)
                }
            }
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 14.dp)
                    .height(48.dp)
                    .clip(RoundedCornerShape(24.dp))
                    .background(
                        if (pingRunning) {
                            Brush.linearGradient(listOf(Color(0xFF47536B), Color(0xFF252C3B)))
                        } else {
                            Brush.linearGradient(listOf(c.gradientStart, c.gradientEnd))
                        }
                    )
                    .clickable { togglePing() },
                contentAlignment = Alignment.Center
            ) {
                Text(
                    text = if (pingRunning) "停止测试" else "开始测试",
                    fontSize = 16.sp,
                    fontWeight = FontWeight.Medium,
                    color = Color.White
                )
            }
            ErrorRowArea(errorText = errorText)
            if (pingItems.isNotEmpty()) {
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 12.dp)
                        .clip(RoundedCornerShape(16.dp))
                        .background(c.cardBg)
                        .border(1.dp, c.cardBorder, RoundedCornerShape(16.dp))
                        .padding(12.dp)
                ) {
                    Row(modifier = Modifier.fillMaxWidth()) {
                        Text(
                            text = if (pingRunning) "测试中…" else "测试完成",
                            fontSize = 13.sp,
                            color = c.textSecondary,
                            modifier = Modifier.weight(1f)
                        )
                        Text(
                            text = "成功 $pingOkCount/$pingTotalCount",
                            fontSize = 13.sp,
                            fontWeight = FontWeight.Bold,
                            color = c.primary
                        )
                    }
                    pingItems.forEach { item ->
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(top = 6.dp, bottom = 6.dp)
                        ) {
                            Text(
                                text = "#${item.seq}",
                                fontSize = 12.sp,
                                color = c.textSecondary,
                                fontFamily = FontFamily.Monospace,
                                modifier = Modifier.width(36.dp)
                            )
                            Text(
                                text = if (item.latencyMs >= 0) "${item.latencyMs} ms" else "超时",
                                fontSize = 13.sp,
                                color = if (item.latencyMs >= 0) Color(0xFF34C759) else c.errorText,
                                fontFamily = FontFamily.Monospace,
                                modifier = Modifier.weight(1f)
                            )
                            if (item.latencyMs >= 0 && pingAvgMs > 0) {
                                Text(
                                    text = if (item.latencyMs <= pingAvgMs) "正常" else "偏慢",
                                    fontSize = 11.sp,
                                    color = c.textSecondary
                                )
                            }
                        }
                    }
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(top = 8.dp)
                    ) {
                        Text(
                            text = "平均延迟 $pingAvgMs ms",
                            fontSize = 12.sp,
                            color = c.textSecondary,
                            modifier = Modifier.weight(1f)
                        )
                        Text(
                            text = "丢包率 ${Math.round((pingDoneCount - pingOkCount) * 100.0 / pingDoneCount)}%",
                            fontSize = 12.sp,
                            color = c.textSecondary
                        )
                    }
                    if (!pingRunning && pingOkCount > 0) {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(top = 12.dp)
                                .height(40.dp)
                                .clip(RoundedCornerShape(12.dp))
                                .background(c.inputBg)
                                .clickable { openTelnetFromPing() },
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally)
                        ) {
                            Icon(
                                imageVector = Icons.Outlined.Terminal,
                                contentDescription = null,
                                tint = c.primary,
                                modifier = Modifier.size(15.dp)
                            )
                            Text(
                                text = "用 Telnet 连接该主机",
                                fontSize = 13.sp,
                                fontWeight = FontWeight.Medium,
                                color = c.primary
                            )
                        }
                    }
                    if (!pingRunning && pingItems.isNotEmpty()) {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(top = 8.dp)
                                .height(40.dp)
                                .clip(RoundedCornerShape(12.dp))
                                .background(c.inputBg)
                                .clickable { copyPingResult() },
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally)
                        ) {
                            Icon(
                                imageVector = Icons.Outlined.ContentCopy,
                                contentDescription = null,
                                tint = c.primary,
                                modifier = Modifier.size(15.dp)
                            )
                            Text(
                                text = "复制测试结果",
                                fontSize = 13.sp,
                                fontWeight = FontWeight.Medium,
                                color = c.primary
                            )
                        }
                    }
                }
            }
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 12.dp)
                    .clip(RoundedCornerShape(16.dp))
                    .background(c.inputBg)
                    .padding(12.dp)
            ) {
                Text(
                    text = "说明",
                    fontSize = 13.sp,
                    fontWeight = FontWeight.Bold,
                    color = c.textPrimary,
                    modifier = Modifier.fillMaxWidth()
                )
                Text(
                    text = "· 测试与目标主机指定端口建立 TCP 连接（三次握手）的往返时间，用于判断网络连通性与延迟",
                    fontSize = 11.sp,
                    color = c.textSecondary,
                    lineHeight = 17.sp,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 8.dp)
                )
                Text(
                    text = "· 系统未向三方应用开放 ICMP ping，传统 ping 无法实现，此为替代方案",
                    fontSize = 11.sp,
                    color = c.textSecondary,
                    lineHeight = 17.sp,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 4.dp)
                )
                Text(
                    text = "· 延迟参考：<50ms 优，50-150ms 良，150-300ms 一般，>300ms 较差",
                    fontSize = 11.sp,
                    color = c.textSecondary,
                    lineHeight = 17.sp,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 4.dp)
                )
                Text(
                    text = "· 超时可能原因：目标离线、端口未开放或被防火墙拦截",
                    fontSize = 11.sp,
                    color = c.textSecondary,
                    lineHeight = 17.sp,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 4.dp)
                )
                Text(
                    text = "· 每次结果后的「正常 / 偏慢」以本次平均延迟为基准判断",
                    fontSize = 11.sp,
                    color = c.textSecondary,
                    lineHeight = 17.sp,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 4.dp)
                )
            }
        }
    }
}
