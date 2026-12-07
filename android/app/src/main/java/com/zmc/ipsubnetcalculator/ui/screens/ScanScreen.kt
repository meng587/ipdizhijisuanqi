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
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.outlined.ContentCopy
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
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
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.zmc.ipsubnetcalculator.model.COMMON_SCAN_PORTS
import com.zmc.ipsubnetcalculator.model.PortScanner
import com.zmc.ipsubnetcalculator.model.ScanPortResult
import com.zmc.ipsubnetcalculator.model.sanitizeDigitsText
import com.zmc.ipsubnetcalculator.model.sanitizeHostText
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

private val SCAN_STOP_GRADIENT = listOf(Color(0xFF47536B), Color(0xFF252C3B))
private val OPEN_PORT_GREEN = Color(0xFF34C759)

/** 移植自 HarmonyOS ScanPanel.ets（端口扫描） */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ScanScreen(onBack: () -> Unit) {
    val c = LocalAppColors.current
    val view = LocalView.current
    val performCopy = rememberPerformCopy()
    val scope = rememberCoroutineScope()
    val portScanner = remember { PortScanner() }

    var scanHostText by remember { mutableStateOf("") }
    var scanMode by remember { mutableIntStateOf(0) }
    var scanStartText by remember { mutableStateOf("1") }
    var scanEndText by remember { mutableStateOf("1024") }
    var scanRunning by remember { mutableStateOf(false) }
    var scanDoneCount by remember { mutableIntStateOf(0) }
    var scanTotalCount by remember { mutableIntStateOf(0) }
    var scanResults by remember { mutableStateOf(listOf<ScanPortResult>()) }
    var scanOpenCount by remember { mutableIntStateOf(0) }
    var scanActionVisible by remember { mutableStateOf(false) }
    var scanActionPort by remember { mutableIntStateOf(0) }
    var scanHostError by remember { mutableStateOf("") }
    var scanPortRangeError by remember { mutableStateOf("") }
    var errorText by remember { mutableStateOf("") }

    DisposableEffect(Unit) {
        onDispose { portScanner.cancel() }
    }

    fun formatHostPort(host: String, port: Int): String {
        if (host.contains(":")) {
            return "[$host]:$port"
        }
        return "$host:$port"
    }

    fun copyRowValue(rowId: String, text: String) {
        val feedback = CopyFeedback()
        performCopy(feedback, rowId, text, -1f, -1f)
    }

    fun handleScanHostChange(text: String) {
        val cleaned = sanitizeHostText(text)
        scanHostText = cleaned
        scanHostError = validateHostInput(cleaned)
    }

    fun updateScanRangeError() {
        val startText = scanStartText
        val endText = scanEndText
        var error = validatePortInput(startText)
        if (error.isEmpty()) {
            error = validatePortInput(endText)
        }
        if (error.isEmpty() && startText.isNotEmpty() && endText.isNotEmpty()) {
            val startPort = startText.toIntOrNull()
            val endPort = endText.toIntOrNull()
            if (startPort != null && endPort != null) {
                if (startPort > endPort) {
                    error = "起始端口不能大于结束端口"
                } else if (endPort - startPort + 1 > 1024) {
                    error = "单次最多扫描 1024 个端口"
                }
            }
        }
        scanPortRangeError = error
    }

    fun toggleScan() {
        if (scanRunning) {
            portScanner.cancel()
            return
        }
        val host = scanHostText.trim()
        val hostError = validateCompleteHost(host)
        if (hostError.isNotEmpty()) {
            scanHostError = hostError
            return
        }
        val ports: List<Int>
        if (scanMode == 0) {
            ports = COMMON_SCAN_PORTS.toList()
        } else {
            val startPort = scanStartText.toIntOrNull()
            val endPort = scanEndText.toIntOrNull()
            if (startPort == null || endPort == null ||
                startPort < 1 || endPort > 65535 || startPort > endPort
            ) {
                scanPortRangeError = "端口范围无效（1-65535，起始不大于结束）"
                return
            }
            if (endPort - startPort + 1 > 1024) {
                scanPortRangeError = "单次最多扫描 1024 个端口"
                return
            }
            ports = (startPort..endPort).toList()
        }
        errorText = ""
        scanRunning = true
        scanOpenCount = 0
        scanDoneCount = 0
        scanTotalCount = ports.size
        scanResults = emptyList()
        scope.launch {
            try {
                portScanner.scan(
                    host, ports, 800, 24,
                    { done, total ->
                        scope.launch {
                            scanDoneCount = done
                            scanTotalCount = total
                        }
                    },
                    { result ->
                        if (result.open) {
                            scope.launch {
                                scanOpenCount++
                                scanResults = scanResults + result
                            }
                        }
                    }
                )
                scanRunning = false
            } catch (e: Exception) {
                scanRunning = false
                errorText = "扫描失败：${e.message}"
            }
        }
    }

    PanelScaffold(title = "端口扫描", onBack = onBack) {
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
                value = scanHostText,
                onValueChange = { text -> handleScanHostChange(text) },
                placeholder = "例如 192.168.1.1 或 240e::1",
                isError = scanHostError.isNotEmpty(),
                modifier = Modifier.padding(top = 6.dp)
            )
            InputError(errorText = scanHostError)
            SectionLabel(labelText = "扫描范围")
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 6.dp),
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                ScanModeChip(
                    chipLabel = "常用端口",
                    selected = scanMode == 0
                ) {
                    if (scanMode != 0) {
                        Haptics.tick(view)
                        scanMode = 0
                    }
                }
                ScanModeChip(
                    chipLabel = "自定义范围",
                    selected = scanMode == 1
                ) {
                    if (scanMode != 1) {
                        Haptics.tick(view)
                        scanMode = 1
                    }
                }
            }
            if (scanMode == 0) {
                Text(
                    text = "扫描 FTP、SSH、Telnet、HTTP、HTTPS、MySQL 等常用端口",
                    fontSize = 11.sp,
                    color = c.textSecondary,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 10.dp)
                )
            } else {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 6.dp),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    AppTextField(
                        value = scanStartText,
                        onValueChange = { text ->
                            scanStartText = sanitizeDigitsText(text)
                            updateScanRangeError()
                        },
                        placeholder = "起始",
                        isError = scanPortRangeError.isNotEmpty(),
                        modifier = Modifier.weight(1f)
                    )
                    AppTextField(
                        value = scanEndText,
                        onValueChange = { text ->
                            scanEndText = sanitizeDigitsText(text)
                            updateScanRangeError()
                        },
                        placeholder = "结束",
                        isError = scanPortRangeError.isNotEmpty(),
                        modifier = Modifier.weight(1f)
                    )
                }
                InputError(errorText = scanPortRangeError)
                Text(
                    text = "单次最多扫描 1024 个端口",
                    fontSize = 11.sp,
                    color = c.textSecondary,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 10.dp)
                )
            }
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 14.dp)
                    .height(48.dp)
                    .clip(RoundedCornerShape(24.dp))
                    .background(
                        if (scanRunning) {
                            Brush.linearGradient(SCAN_STOP_GRADIENT)
                        } else {
                            Brush.linearGradient(listOf(c.gradientStart, c.gradientEnd))
                        }
                    )
                    .clickable { toggleScan() },
                contentAlignment = Alignment.Center
            ) {
                Text(
                    text = if (scanRunning) "停止扫描" else "开始扫描",
                    fontSize = 16.sp,
                    fontWeight = FontWeight.Medium,
                    color = Color.White
                )
            }
            ErrorRowArea(errorText = errorText)
            ScanResultArea(
                scanRunning = scanRunning,
                scanDoneCount = scanDoneCount,
                scanTotalCount = scanTotalCount,
                scanOpenCount = scanOpenCount,
                scanResults = scanResults,
                onRowClick = { port ->
                    Haptics.tick(view)
                    scanActionPort = port
                    scanActionVisible = true
                }
            )
        }
    }

    if (scanActionVisible) {
        ModalBottomSheet(onDismissRequest = { scanActionVisible = false }) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(start = 16.dp, end = 16.dp, bottom = 24.dp)
            ) {
                Text(
                    text = "端口 $scanActionPort · 选择操作",
                    fontSize = 16.sp,
                    fontWeight = FontWeight.Bold,
                    color = c.textPrimary,
                    modifier = Modifier.padding(bottom = 12.dp)
                )
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(60.dp)
                        .clip(RoundedCornerShape(12.dp))
                        .background(c.inputBg)
                        .clickable {
                            val port = scanActionPort
                            scanActionVisible = false
                            copyRowValue("scanport_$port", formatHostPort(scanHostText.trim(), port))
                        }
                        .padding(horizontal = 14.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    Icon(
                        imageVector = Icons.Outlined.ContentCopy,
                        contentDescription = null,
                        tint = c.primary,
                        modifier = Modifier.size(20.dp)
                    )
                    Column(modifier = Modifier.weight(1f)) {
                        Text(
                            text = "复制 IP 与端口",
                            fontSize = 15.sp,
                            fontWeight = FontWeight.Bold,
                            color = c.primary
                        )
                        Text(
                            text = "复制「主机:端口」到剪贴板",
                            fontSize = 11.sp,
                            color = c.textSecondary,
                            modifier = Modifier.padding(top = 2.dp)
                        )
                    }
                    Icon(
                        imageVector = Icons.AutoMirrored.Filled.KeyboardArrowRight,
                        contentDescription = null,
                        tint = c.textSecondary,
                        modifier = Modifier.size(12.dp)
                    )
                }
            }
        }
    }
}

/** 移植自 ScanPanel 的 ScanModeChip：扫描模式切换胶囊 */
@Composable
private fun RowScope.ScanModeChip(
    chipLabel: String,
    selected: Boolean,
    onClick: () -> Unit
) {
    val c = LocalAppColors.current
    Box(
        modifier = Modifier
            .weight(1f)
            .height(36.dp)
            .clip(RoundedCornerShape(10.dp))
            .background(if (selected) c.primary else c.inputBg)
            .clickable { onClick() },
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

/** 移植自 ScanPanel 的 ScanResultArea：扫描进度 + 开放端口列表 */
@Composable
private fun ScanResultArea(
    scanRunning: Boolean,
    scanDoneCount: Int,
    scanTotalCount: Int,
    scanOpenCount: Int,
    scanResults: List<ScanPortResult>,
    onRowClick: (Int) -> Unit
) {
    val c = LocalAppColors.current
    if (scanTotalCount > 0) {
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
                    text = if (scanRunning) "扫描中…" else "扫描完成",
                    fontSize = 13.sp,
                    color = c.textSecondary,
                    modifier = Modifier.weight(1f)
                )
                Text(
                    text = "开放 $scanOpenCount / 已扫 $scanDoneCount",
                    fontSize = 13.sp,
                    fontWeight = FontWeight.Bold,
                    color = c.primary
                )
            }
            LinearProgressIndicator(
                progress = {
                    if (scanTotalCount > 0) scanDoneCount.toFloat() / scanTotalCount else 0f
                },
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 8.dp)
                    .height(6.dp),
                color = c.primary,
                trackColor = c.sliderTrack
            )
            scanResults.forEach { item ->
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 8.dp)
                        .clip(RoundedCornerShape(12.dp))
                        .background(c.inputBg)
                        .clickable { onRowClick(item.port) }
                        .padding(start = 12.dp, end = 12.dp, top = 10.dp, bottom = 10.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(
                        text = item.port.toString(),
                        fontSize = 15.sp,
                        fontWeight = FontWeight.Bold,
                        color = c.primary,
                        fontFamily = FontFamily.Monospace
                    )
                    if (item.serviceName.isNotEmpty()) {
                        Box(
                            modifier = Modifier
                                .padding(start = 8.dp)
                                .height(18.dp)
                                .clip(RoundedCornerShape(9.dp))
                                .background(c.cardBg)
                                .padding(horizontal = 8.dp),
                            contentAlignment = Alignment.Center
                        ) {
                            Text(
                                text = item.serviceName,
                                fontSize = 11.sp,
                                color = c.textSecondary
                            )
                        }
                    }
                    Spacer(modifier = Modifier.weight(1f))
                    Text(
                        text = "开放",
                        fontSize = 12.sp,
                        color = OPEN_PORT_GREEN
                    )
                    Icon(
                        imageVector = Icons.AutoMirrored.Filled.KeyboardArrowRight,
                        contentDescription = null,
                        tint = c.textSecondary,
                        modifier = Modifier
                            .padding(start = 6.dp)
                            .size(12.dp)
                    )
                }
            }
            Text(
                text = "点击开放端口可选择 Telnet 连接或 Ping 测试",
                fontSize = 11.sp,
                color = c.textSecondary,
                textAlign = TextAlign.Center,
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 10.dp)
            )
        }
    }
}
