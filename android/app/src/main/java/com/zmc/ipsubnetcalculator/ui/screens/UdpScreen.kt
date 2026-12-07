package com.zmc.ipsubnetcalculator.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.material3.TextField
import androidx.compose.material3.TextFieldDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.zmc.ipsubnetcalculator.model.UdpResultInfo
import com.zmc.ipsubnetcalculator.model.UdpTester
import com.zmc.ipsubnetcalculator.model.buildHexPayload
import com.zmc.ipsubnetcalculator.model.sanitizeDigitsText
import com.zmc.ipsubnetcalculator.model.sanitizeHexDigitsText
import com.zmc.ipsubnetcalculator.model.sanitizeHostText
import com.zmc.ipsubnetcalculator.model.utf8ToBytes
import com.zmc.ipsubnetcalculator.model.validateCompleteHost
import com.zmc.ipsubnetcalculator.model.validateHostInput
import com.zmc.ipsubnetcalculator.model.validatePortInput
import com.zmc.ipsubnetcalculator.ui.CopyFeedback
import com.zmc.ipsubnetcalculator.ui.Haptics
import com.zmc.ipsubnetcalculator.ui.components.AppTextField
import com.zmc.ipsubnetcalculator.ui.components.ErrorRowArea
import com.zmc.ipsubnetcalculator.ui.components.InputError
import com.zmc.ipsubnetcalculator.ui.components.PanelScaffold
import com.zmc.ipsubnetcalculator.ui.components.SectionLabel
import com.zmc.ipsubnetcalculator.ui.rememberPerformCopy
import com.zmc.ipsubnetcalculator.ui.theme.LocalAppColors
import kotlinx.coroutines.launch
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

private data class UdpLogItem(val timeText: String, val message: String)

/** 移植自 HarmonyOS UdpPanel.ets（UDP 测试） */
@Composable
fun UdpScreen(onBack: () -> Unit) {
    val c = LocalAppColors.current
    val view = LocalView.current
    val scope = rememberCoroutineScope()
    val performCopy = rememberPerformCopy()
    val udpTester = remember { UdpTester() }
    val timeFormat = remember { SimpleDateFormat("HH:mm:ss", Locale.getDefault()) }

    var udpHostText by remember { mutableStateOf("") }
    var udpPortText by remember { mutableStateOf("") }
    var udpLocalPortText by remember { mutableStateOf("") }
    var udpEncodingIdx by remember { mutableIntStateOf(0) }
    var udpPayloadText by remember { mutableStateOf("") }
    var udpTimeoutText by remember { mutableStateOf("3000") }
    var udpRunning by remember { mutableStateOf(false) }
    var udpResult by remember { mutableStateOf<UdpResultInfo?>(null) }
    var udpLogItems by remember { mutableStateOf(listOf<UdpLogItem>()) }
    var udpHostError by remember { mutableStateOf("") }
    var udpPortError by remember { mutableStateOf("") }
    var udpLocalPortError by remember { mutableStateOf("") }
    var errorText by remember { mutableStateOf("") }
    var udpCancelled by remember { mutableStateOf(false) }

    fun cancelUdp() {
        udpCancelled = true
        udpTester.cancel()
        udpRunning = false
    }

    fun nowTimeText(): String {
        return timeFormat.format(Date())
    }

    fun addLog(message: String) {
        udpLogItems = udpLogItems + UdpLogItem(nowTimeText(), message)
    }

    fun clearLog() {
        Haptics.tick(view)
        udpLogItems = emptyList()
        udpResult = null
    }

    fun copyText(rowId: String, text: String) {
        performCopy(CopyFeedback(), rowId, text, -1f, -1f)
    }

    fun copyUdpHex() {
        val result = udpResult ?: return
        copyText("udp_hex", result.replyHex)
    }

    fun copyUdpText() {
        val result = udpResult ?: return
        copyText("udp_text", result.replyText)
    }

    fun handleHostChange(text: String) {
        udpHostText = sanitizeHostText(text)
        udpHostError = validateHostInput(udpHostText)
    }

    fun handlePortChange(text: String) {
        udpPortText = sanitizeDigitsText(text)
        udpPortError = validatePortInput(udpPortText)
    }

    fun handleLocalPortChange(text: String) {
        udpLocalPortText = sanitizeDigitsText(text)
        udpLocalPortError = if (udpLocalPortText.isNotEmpty()) validatePortInput(udpLocalPortText) else ""
    }

    fun handlePayloadChange(text: String) {
        udpPayloadText = if (udpEncodingIdx == 0) sanitizeHexDigitsText(text) else text
    }

    fun setEncoding(idx: Int) {
        if (udpEncodingIdx == idx) {
            return
        }
        Haptics.tick(view)
        udpEncodingIdx = idx
        if (idx == 0) {
            udpPayloadText = sanitizeHexDigitsText(udpPayloadText)
        }
    }

    fun clearSendErrors() {
        udpHostError = ""
        udpPortError = ""
        udpLocalPortError = ""
        errorText = ""
    }

    fun sendUdp() {
        if (udpRunning) {
            return
        }
        clearSendErrors()
        val host = udpHostText.trim()
        val hostError = validateCompleteHost(host)
        if (hostError.isNotEmpty()) {
            udpHostError = hostError
            return
        }
        val port = udpPortText.toIntOrNull()
        if (port == null || port < 1 || port > 65535) {
            udpPortError = "端口范围 1-65535"
            return
        }
        var localPort = 0
        if (udpLocalPortText.isNotEmpty()) {
            val parsedLocalPort = udpLocalPortText.toIntOrNull()
            if (parsedLocalPort == null || parsedLocalPort < 1 || parsedLocalPort > 65535) {
                udpLocalPortError = "本地端口范围 1-65535"
                return
            }
            localPort = parsedLocalPort
        }
        var payload: ByteArray? = null
        if (udpEncodingIdx == 0) {
            payload = buildHexPayload(udpPayloadText)
            if (payload == null) {
                errorText = "Hex 载荷无效：需为偶数个十六进制字符"
                return
            }
        } else {
            if (udpPayloadText.isEmpty()) {
                errorText = "请输入发送内容"
                return
            }
            payload = utf8ToBytes(udpPayloadText)
        }
        var timeoutMs = udpTimeoutText.toIntOrNull()
        if (timeoutMs == null || timeoutMs < 500) {
            timeoutMs = 500
        }
        if (timeoutMs > 30000) {
            timeoutMs = 30000
        }
        val payloadBytes = payload
        udpCancelled = false
        udpRunning = true
        udpResult = null
        addLog("→ 已发送 ${payloadBytes.size} 字节至 $host:$port")
        scope.launch {
            try {
                val result = udpTester.sendAndReceive(host, port, payloadBytes, timeoutMs, localPort)
                udpRunning = false
                if (udpCancelled) {
                    return@launch
                }
                udpResult = result
                addLog("← 收到 ${result.replyLength} 字节 来自 ${result.remoteAddress}:${result.remotePort}（${result.elapsedMs}ms）")
            } catch (e: Exception) {
                udpRunning = false
                if (udpCancelled) {
                    return@launch
                }
                val message = e.message ?: ""
                addLog("✗ $message")
                errorText = message
            }
        }
    }

    DisposableEffect(Unit) {
        onDispose { cancelUdp() }
    }

    PanelScaffold(title = "UDP 测试", onBack = onBack) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(16.dp))
                .background(c.cardBg)
                .border(1.dp, c.cardBorder, RoundedCornerShape(16.dp))
                .padding(12.dp)
        ) {
            SectionLabel(labelText = "目标主机")
            AppTextField(
                value = udpHostText,
                onValueChange = { text -> handleHostChange(text) },
                placeholder = "例如 192.168.1.1 或 240e:e9a:100::35",
                isError = udpHostError.isNotEmpty(),
                modifier = Modifier.padding(top = 6.dp)
            )
            InputError(errorText = udpHostError)
            SectionLabel(labelText = "目标端口")
            AppTextField(
                value = udpPortText,
                onValueChange = { text -> handlePortChange(text) },
                placeholder = "例如 53",
                isError = udpPortError.isNotEmpty(),
                modifier = Modifier.padding(top = 6.dp)
            )
            InputError(errorText = udpPortError)
            SectionLabel(labelText = "本地端口（留空自动分配）")
            AppTextField(
                value = udpLocalPortText,
                onValueChange = { text -> handleLocalPortChange(text) },
                placeholder = "例如 5353",
                isError = udpLocalPortError.isNotEmpty(),
                modifier = Modifier.padding(top = 6.dp)
            )
            InputError(errorText = udpLocalPortError)
            SectionLabel(labelText = "载荷编码")
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 6.dp),
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                UdpEncodingChip(chipLabel = "Hex 编码", selected = udpEncodingIdx == 0) {
                    setEncoding(0)
                }
                UdpEncodingChip(chipLabel = "UTF-8 文本", selected = udpEncodingIdx == 1) {
                    setEncoding(1)
                }
            }
            SectionLabel(labelText = "发送内容")
            UdpPayloadField(
                value = udpPayloadText,
                onValueChange = { text -> handlePayloadChange(text) },
                placeholder = if (udpEncodingIdx == 0) "例如 00010203FF" else "例如 hello",
                monospace = udpEncodingIdx == 0
            )
            SectionLabel(labelText = "超时（500-30000 毫秒）")
            AppTextField(
                value = udpTimeoutText,
                onValueChange = { text -> udpTimeoutText = sanitizeDigitsText(text) },
                placeholder = "例如 3000",
                modifier = Modifier.padding(top = 6.dp)
            )
        }
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 14.dp)
                .height(48.dp)
                .alpha(if (udpRunning) 0.4f else 1f)
                .clip(RoundedCornerShape(24.dp))
                .background(Brush.linearGradient(listOf(c.gradientStart, c.gradientEnd)))
                .clickable(enabled = !udpRunning) { sendUdp() },
            contentAlignment = Alignment.Center
        ) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                if (udpRunning) {
                    CircularProgressIndicator(
                        modifier = Modifier.size(18.dp),
                        color = Color.White,
                        strokeWidth = 2.dp
                    )
                }
                Text(
                    text = if (udpRunning) "等待回包…" else "发送 UDP 报文",
                    fontSize = 16.sp,
                    fontWeight = FontWeight.Medium,
                    color = Color.White
                )
            }
        }
        ErrorRowArea(errorText = errorText)

        if (udpLogItems.isNotEmpty() || udpResult != null) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 12.dp)
                    .clip(RoundedCornerShape(16.dp))
                    .background(c.cardBg)
                    .border(1.dp, c.cardBorder, RoundedCornerShape(16.dp))
                    .padding(12.dp)
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(
                        text = "收发日志",
                        fontSize = 14.sp,
                        fontWeight = FontWeight.Bold,
                        color = c.textPrimary
                    )
                    Spacer(modifier = Modifier.weight(1f))
                    Text(
                        text = "清空",
                        fontSize = 13.sp,
                        color = c.textSecondary,
                        modifier = Modifier.clickable { clearLog() }
                    )
                }
                if (udpLogItems.isNotEmpty()) {
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(top = 8.dp)
                            .heightIn(max = 132.dp)
                            .clip(RoundedCornerShape(12.dp))
                            .background(Color(0xFF1C1C1E))
                            .padding(10.dp)
                            .verticalScroll(rememberScrollState())
                    ) {
                        udpLogItems.forEach { item ->
                            Text(
                                text = "[${item.timeText}] ${item.message}",
                                fontSize = 12.sp,
                                fontFamily = FontFamily.Monospace,
                                color = if (item.message.startsWith("✗")) c.errorText else c.textSecondary,
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(top = 4.dp)
                            )
                        }
                    }
                }
                val result = udpResult
                if (result != null) {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(top = 10.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text(
                            text = "回包结果",
                            fontSize = 14.sp,
                            fontWeight = FontWeight.Bold,
                            color = c.textPrimary
                        )
                        Spacer(modifier = Modifier.weight(1f))
                        Text(
                            text = "耗时 ${result.elapsedMs} ms",
                            fontSize = 13.sp,
                            fontWeight = FontWeight.Bold,
                            color = c.primary
                        )
                    }
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(top = 6.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text(
                            text = "来源",
                            fontSize = 12.sp,
                            color = c.textSecondary
                        )
                        Text(
                            text = "${result.remoteAddress}:${result.remotePort}",
                            fontSize = 12.sp,
                            fontFamily = FontFamily.Monospace,
                            color = c.textPrimary,
                            modifier = Modifier.padding(start = 8.dp)
                        )
                        Spacer(modifier = Modifier.weight(1f))
                        Text(
                            text = "${result.replyLength} 字节",
                            fontSize = 12.sp,
                            color = c.textSecondary
                        )
                    }
                    SectionLabel(labelText = "Hex 内容")
                    Text(
                        text = result.replyHex,
                        fontSize = 12.sp,
                        fontFamily = FontFamily.Monospace,
                        color = c.textPrimary,
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(top = 6.dp)
                            .clip(RoundedCornerShape(12.dp))
                            .background(Color(0xFF1C1C1E))
                            .clickable { copyUdpHex() }
                            .padding(10.dp)
                    )
                    SectionLabel(labelText = "文本内容")
                    Text(
                        text = if (result.replyText.isNotEmpty()) result.replyText else "（无可解码文本）",
                        fontSize = 12.sp,
                        fontFamily = FontFamily.Monospace,
                        color = c.textPrimary,
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(top = 6.dp)
                            .clip(RoundedCornerShape(12.dp))
                            .background(Color(0xFF1C1C1E))
                            .clickable { copyUdpText() }
                            .padding(10.dp)
                    )
                }
            }
        }
    }
}

@Composable
private fun RowScope.UdpEncodingChip(chipLabel: String, selected: Boolean, onClick: () -> Unit) {
    val c = LocalAppColors.current
    Box(
        modifier = Modifier
            .weight(1f)
            .height(34.dp)
            .clip(RoundedCornerShape(9.dp))
            .background(if (selected) c.primary else c.inputBg)
            .clickable(onClick = onClick),
        contentAlignment = Alignment.Center
    ) {
        Text(
            text = chipLabel,
            fontSize = 13.sp,
            fontWeight = if (selected) FontWeight.Bold else FontWeight.Medium,
            color = if (selected) Color.White else c.textSecondary
        )
    }
}

@Composable
private fun UdpPayloadField(
    value: String,
    onValueChange: (String) -> Unit,
    placeholder: String,
    monospace: Boolean
) {
    val c = LocalAppColors.current
    TextField(
        value = value,
        onValueChange = onValueChange,
        modifier = Modifier
            .fillMaxWidth()
            .padding(top = 6.dp)
            .height(72.dp),
        placeholder = {
            Text(text = placeholder, fontSize = 13.sp, color = c.textSecondary)
        },
        textStyle = TextStyle(
            fontSize = 13.sp,
            color = c.textPrimary,
            fontFamily = if (monospace) FontFamily.Monospace else FontFamily.Default
        ),
        shape = RoundedCornerShape(12.dp),
        colors = TextFieldDefaults.colors(
            focusedContainerColor = c.inputBg,
            unfocusedContainerColor = c.inputBg,
            focusedIndicatorColor = Color.Transparent,
            unfocusedIndicatorColor = Color.Transparent,
            cursorColor = c.primary
        )
    )
}
