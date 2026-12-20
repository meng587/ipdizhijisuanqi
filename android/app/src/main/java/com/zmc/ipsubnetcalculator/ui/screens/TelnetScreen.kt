package com.zmc.ipsubnetcalculator.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.NetworkPing
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.TextField
import androidx.compose.material3.TextFieldDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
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
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.zmc.ipsubnetcalculator.model.TelnetClient
import com.zmc.ipsubnetcalculator.model.sanitizeDigitsText
import com.zmc.ipsubnetcalculator.model.sanitizeHostText
import com.zmc.ipsubnetcalculator.model.validateCompleteHost
import com.zmc.ipsubnetcalculator.model.validateHostInput
import com.zmc.ipsubnetcalculator.model.validatePortInput
import com.zmc.ipsubnetcalculator.ui.components.AppTextField
import com.zmc.ipsubnetcalculator.ui.components.ErrorRowArea
import com.zmc.ipsubnetcalculator.ui.components.InputError
import com.zmc.ipsubnetcalculator.ui.components.PanelScaffold
import com.zmc.ipsubnetcalculator.ui.components.SectionLabel
import com.zmc.ipsubnetcalculator.ui.theme.LocalAppColors
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.launch

/** 移植自 HarmonyOS TelnetPanel.ets（Telnet） */
@Composable
fun TelnetScreen(onBack: () -> Unit, initialHost: String = "", initialPort: String = "23") {
    val c = LocalAppColors.current
    val scope = rememberCoroutineScope()

    var telnetHostText by remember { mutableStateOf(initialHost) }
    var telnetPortText by remember { mutableStateOf(initialPort.ifBlank { "23" }) }
    var telnetConnected by remember { mutableStateOf(false) }
    var telnetConnecting by remember { mutableStateOf(false) }
    var telnetLogText by remember { mutableStateOf("") }
    var telnetSendText by remember { mutableStateOf("") }
    var telnetHostError by remember { mutableStateOf("") }
    var telnetPortError by remember { mutableStateOf("") }
    var errorText by remember { mutableStateOf("") }
    val telnetClient = remember { TelnetClient() }
    val logBuffer = remember { StringBuilder() }

    fun setError(message: String) {
        errorText = message
    }

    fun appendTelnetLog(text: String) {
        synchronized(logBuffer) {
            logBuffer.append(text)
            val len = logBuffer.length
            if (len > 16384) {
                logBuffer.delete(0, len - 16384)
            }
            telnetLogText = logBuffer.toString()
        }
    }

    fun handleTelnetHostChange(text: String) {
        val cleaned = sanitizeHostText(text)
        if (cleaned == telnetHostText) {
            telnetHostText = ""
        }
        telnetHostText = cleaned
        telnetHostError = validateHostInput(cleaned)
    }

    fun handleTelnetPortChange(text: String) {
        telnetPortText = sanitizeDigitsText(text)
        telnetPortError = validatePortInput(telnetPortText)
    }

    fun disconnectTelnet() {
        if (telnetConnected) {
            appendTelnetLog("[已断开]\n")
        }
        telnetClient.disconnect()
        telnetConnected = false
        telnetConnecting = false
    }

    fun toggleTelnetConnection() {
        if (telnetConnected || telnetConnecting) {
            disconnectTelnet()
            return
        }
        val host = telnetHostText.trim()
        val hostError = validateCompleteHost(host)
        if (hostError.isNotEmpty()) {
            telnetHostError = hostError
            return
        }
        val port = telnetPortText.toIntOrNull(10)
        if (port == null || port < 1 || port > 65535) {
            telnetPortError = "端口范围 1-65535"
            return
        }
        errorText = ""
        telnetConnecting = true
        appendTelnetLog("[正在连接 $host:$port…]\n")
        telnetClient.setCallbacks(
            { text -> appendTelnetLog(text) },
            { reason ->
                telnetConnected = false
                telnetConnecting = false
                appendTelnetLog("\n[$reason]\n")
            }
        )
        scope.launch {
            try {
                telnetClient.connect(host, port, 5000)
                telnetConnecting = false
                telnetConnected = true
                appendTelnetLog("[已连接 $host:$port]\n")
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                telnetConnecting = false
                setError("连接失败：${e.message}")
                appendTelnetLog("[连接失败：${e.message}]\n")
            }
        }
    }

    fun sendTelnetCommand() {
        val text = telnetSendText
        if (text.isEmpty()) {
            return
        }
        if (!telnetConnected) {
            setError("请先建立连接")
            return
        }
        errorText = ""
        scope.launch {
            try {
                telnetClient.send("$text\n")
                appendTelnetLog("> $text\n")
                telnetSendText = ""
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                setError("发送失败：${e.message}")
            }
        }
    }

    DisposableEffect(Unit) {
        onDispose {
            telnetClient.disconnect()
        }
    }

    val logLines = remember(telnetLogText) {
        if (telnetLogText.isEmpty()) listOf() else telnetLogText.split('\n')
    }
    val logListState = rememberLazyListState()
    LaunchedEffect(telnetLogText) {
        if (logLines.isNotEmpty()) {
            logListState.scrollToItem(logLines.size - 1)
        }
    }

    PanelScaffold(title = "Telnet", onBack = onBack) {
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
                value = telnetHostText,
                onValueChange = { text -> handleTelnetHostChange(text) },
                placeholder = "例如 192.168.1.1 或 240e::1",
                isError = telnetHostError.isNotEmpty(),
                modifier = Modifier.padding(top = 6.dp)
            )
            InputError(errorText = telnetHostError)
            SectionLabel(labelText = "端口（1-65535）")
            AppTextField(
                value = telnetPortText,
                onValueChange = { text -> handleTelnetPortChange(text) },
                placeholder = "例如 23",
                isError = telnetPortError.isNotEmpty(),
                modifier = Modifier.padding(top = 6.dp)
            )
            InputError(errorText = telnetPortError)
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 14.dp)
                    .height(48.dp)
                    .clip(RoundedCornerShape(24.dp))
                    .background(
                        if (telnetConnected) {
                            Brush.linearGradient(listOf(Color(0xFF47536B), Color(0xFF252C3B)))
                        } else {
                            Brush.linearGradient(listOf(c.gradientStart, c.gradientEnd))
                        }
                    )
                    .clickable(enabled = !telnetConnecting) { toggleTelnetConnection() },
                contentAlignment = Alignment.Center
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    if (telnetConnecting) {
                        CircularProgressIndicator(
                            modifier = Modifier.size(18.dp),
                            color = Color.White,
                            strokeWidth = 2.dp
                        )
                    }
                    Text(
                        text = if (telnetConnected) "断开连接" else if (telnetConnecting) "连接中…" else "连接",
                        fontSize = 16.sp,
                        fontWeight = FontWeight.Medium,
                        color = Color.White
                    )
                }
            }
            ErrorRowArea(errorText = errorText)
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 14.dp)
                    .height(260.dp)
                    .clip(RoundedCornerShape(12.dp))
                    .background(Color(0xFF1C1C1E))
                    .padding(12.dp)
            ) {
                if (telnetLogText.isEmpty()) {
                    Text(
                        text = "连接后此处显示交互数据",
                        fontSize = 12.sp,
                        fontFamily = FontFamily.Monospace,
                        color = Color(0xFF7A7A7E)
                    )
                } else {
                    LazyColumn(
                        state = logListState,
                        modifier = Modifier.fillMaxSize()
                    ) {
                        items(logLines.size) { index ->
                            Text(
                                text = logLines[index],
                                fontSize = 12.sp,
                                fontFamily = FontFamily.Monospace,
                                color = Color(0xFF7EE787)
                            )
                        }
                    }
                }
            }
            if (telnetConnected) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 12.dp),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    TelnetSendField(
                        value = telnetSendText,
                        onValueChange = { text -> telnetSendText = text },
                        onSubmit = { sendTelnetCommand() },
                        modifier = Modifier.weight(1f)
                    )
                    Box(
                        modifier = Modifier
                            .width(72.dp)
                            .height(48.dp)
                            .clip(RoundedCornerShape(24.dp))
                            .background(c.primary)
                            .clickable { sendTelnetCommand() },
                        contentAlignment = Alignment.Center
                    ) {
                        Text(
                            text = "发送",
                            fontSize = 15.sp,
                            fontWeight = FontWeight.Medium,
                            color = c.onPrimary
                        )
                    }
                }
            }
            Text(
                text = "仅支持 IP 直连，数据以 UTF-8 文本显示",
                fontSize = 11.sp,
                color = c.textSecondary,
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 10.dp)
            )
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 12.dp)
                    .height(40.dp)
                    .clip(RoundedCornerShape(12.dp))
                    .background(c.inputBg)
                    .clickable { },
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally)
            ) {
                Icon(
                    imageVector = Icons.Outlined.NetworkPing,
                    contentDescription = null,
                    tint = c.primary,
                    modifier = Modifier.size(15.dp)
                )
                Text(
                    text = "Ping 检测连通性",
                    fontSize = 13.sp,
                    fontWeight = FontWeight.Medium,
                    color = c.primary
                )
            }
        }
    }
}

@Composable
private fun TelnetSendField(
    value: String,
    onValueChange: (String) -> Unit,
    onSubmit: () -> Unit,
    modifier: Modifier = Modifier
) {
    val c = LocalAppColors.current
    TextField(
        value = value,
        onValueChange = onValueChange,
        modifier = modifier
            .fillMaxWidth()
            .height(48.dp),
        placeholder = {
            Text(text = "输入要发送的内容", fontSize = 15.sp, color = c.textSecondary)
        },
        textStyle = TextStyle(fontSize = 15.sp, color = c.textPrimary),
        singleLine = true,
        shape = RoundedCornerShape(12.dp),
        keyboardOptions = KeyboardOptions(imeAction = ImeAction.Send),
        keyboardActions = KeyboardActions(onSend = { onSubmit() }),
        colors = TextFieldDefaults.colors(
            focusedContainerColor = c.inputBg,
            unfocusedContainerColor = c.inputBg,
            focusedIndicatorColor = Color.Transparent,
            unfocusedIndicatorColor = Color.Transparent,
            cursorColor = c.primary,
            focusedTextColor = c.textPrimary,
            unfocusedTextColor = c.textPrimary
        )
    )
}
