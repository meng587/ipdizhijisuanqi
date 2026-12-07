package com.zmc.ipsubnetcalculator.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.filled.ContentCopy
import androidx.compose.material.icons.filled.Power
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.SettingsInputAntenna
import androidx.compose.material.icons.filled.Wifi
import androidx.compose.material.icons.outlined.Refresh
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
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
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.zmc.ipsubnetcalculator.model.LanHostResult
import com.zmc.ipsubnetcalculator.model.LanScanner
import com.zmc.ipsubnetcalculator.model.getLocalSubnet
import com.zmc.ipsubnetcalculator.model.intToIpText
import com.zmc.ipsubnetcalculator.model.ipBytesToInt
import com.zmc.ipsubnetcalculator.model.parseIpToBytes
import com.zmc.ipsubnetcalculator.model.prefixToMaskInt
import com.zmc.ipsubnetcalculator.ui.CopyFeedback
import com.zmc.ipsubnetcalculator.ui.Haptics
import com.zmc.ipsubnetcalculator.ui.components.AppTextField
import com.zmc.ipsubnetcalculator.ui.components.InputError
import com.zmc.ipsubnetcalculator.ui.components.PanelScaffold
import com.zmc.ipsubnetcalculator.ui.components.SectionLabel
import com.zmc.ipsubnetcalculator.ui.rememberPerformCopy
import com.zmc.ipsubnetcalculator.ui.theme.LocalAppColors
import kotlinx.coroutines.launch

/** 移植自 HarmonyOS LanPanel.ets（局域网扫描） */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun LanScreen(onBack: () -> Unit) {
    val c = LocalAppColors.current
    val view = LocalView.current
    val scope = rememberCoroutineScope()
    val performCopy = rememberPerformCopy()
    val lanScanner = remember { LanScanner() }

    var lanSubnetText by remember { mutableStateOf("") }
    var lanDetecting by remember { mutableStateOf(false) }
    var lanCidrText by remember { mutableStateOf("") }
    var lanCidrError by remember { mutableStateOf("") }
    var lanRunning by remember { mutableStateOf(false) }
    var lanDoneCount by remember { mutableIntStateOf(0) }
    var lanTotalCount by remember { mutableIntStateOf(0) }
    var lanHosts by remember { mutableStateOf(listOf<LanHostResult>()) }
    var lanActionVisible by remember { mutableStateOf(false) }
    var lanActionIp by remember { mutableStateOf("") }
    var lanActionPort by remember { mutableIntStateOf(0) }

    fun copyRowValue(rowId: String, text: String, tapX: Float, tapY: Float) {
        performCopy(CopyFeedback(), rowId, text, tapX, tapY)
    }

    fun refreshLanSubnet() {
        if (lanDetecting) {
            return
        }
        lanDetecting = true
        scope.launch {
            try {
                val info = getLocalSubnet()
                var prefix = info.prefix
                if (prefix < 24) {
                    prefix = 24
                }
                if (prefix > 30) {
                    prefix = 30
                }
                val bytes = parseIpToBytes(info.ip)
                if (bytes.size != 4) {
                    lanDetecting = false
                } else {
                    val networkInt = ipBytesToInt(bytes) and prefixToMaskInt(prefix)
                    lanSubnetText = "${intToIpText(networkInt)}/$prefix"
                    lanCidrText = lanSubnetText
                    lanDetecting = false
                }
            } catch (e: Exception) {
                lanDetecting = false
            }
        }
    }

    fun toggleLanScan() {
        if (lanRunning) {
            lanScanner.cancel()
            lanRunning = false
            return
        }
        val cidr = lanCidrText.trim()
        val parts = cidr.split("/")
        if (parts.size != 2) {
            lanCidrError = "请输入 CIDR 网段，如 192.168.1.0/24"
            return
        }
        val bytes = parseIpToBytes(parts[0])
        if (bytes.size != 4) {
            lanCidrError = "网络地址格式不正确"
            return
        }
        val prefix = parts[1].toIntOrNull()
        if (prefix == null || prefix < 24 || prefix > 30) {
            lanCidrError = "前缀长度仅支持 24 - 30"
            return
        }
        val maskInt = prefixToMaskInt(prefix)
        val networkInt = ipBytesToInt(bytes) and maskInt
        val total = (1L shl (32 - prefix)) - 2
        lanCidrError = ""
        lanDoneCount = 0
        lanRunning = true
        lanHosts = emptyList()
        lanTotalCount = total.toInt()
        val startInt = networkInt + 1
        val endInt = networkInt + total
        scope.launch {
            try {
                lanScanner.scan(startInt, endInt, 500, 24,
                    { doneCount, _ -> lanDoneCount = doneCount },
                    { host -> lanHosts = lanHosts + host })
                lanRunning = false
            } catch (e: Exception) {
                lanRunning = false
            }
        }
    }

    LaunchedEffect(Unit) {
        if (lanCidrText.isEmpty()) {
            refreshLanSubnet()
        }
    }

    DisposableEffect(Unit) {
        onDispose { lanScanner.cancel() }
    }

    PanelScaffold(title = "局域网扫描", onBack = onBack) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(16.dp))
                .background(c.cardBg)
                .border(1.dp, c.cardBorder, RoundedCornerShape(16.dp))
                .padding(12.dp)
        ) {
            SectionLabel(labelText = "本机网段")
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 6.dp)
                    .height(48.dp)
                    .clip(RoundedCornerShape(12.dp))
                    .background(c.inputBg)
                    .padding(horizontal = 14.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text(
                    text = when {
                        lanDetecting -> "获取中…"
                        lanSubnetText.isNotEmpty() -> lanSubnetText
                        else -> "未获取，点击右侧刷新"
                    },
                    fontSize = 16.sp,
                    fontWeight = FontWeight.Bold,
                    color = if (lanSubnetText.isNotEmpty()) c.primary else c.textSecondary,
                    fontFamily = FontFamily.Monospace,
                    modifier = Modifier.weight(1f)
                )
                if (lanDetecting) {
                    CircularProgressIndicator(
                        modifier = Modifier.size(18.dp),
                        color = c.textSecondary,
                        strokeWidth = 2.dp
                    )
                } else {
                    Icon(
                        imageVector = Icons.Outlined.Refresh,
                        contentDescription = null,
                        tint = c.primary,
                        modifier = Modifier
                            .size(16.dp)
                            .clickable {
                                Haptics.tick(view)
                                refreshLanSubnet()
                            }
                    )
                }
            }
            SectionLabel(labelText = "扫描范围（CIDR）")
            AppTextField(
                value = lanCidrText,
                onValueChange = { text ->
                    lanCidrText = Regex("[^0-9./]").replace(text, "")
                    lanCidrError = ""
                },
                placeholder = "例如 192.168.1.0/24",
                isError = lanCidrError.isNotEmpty(),
                modifier = Modifier.padding(top = 6.dp)
            )
            InputError(errorText = lanCidrError)
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 14.dp)
                    .height(48.dp)
                    .clip(RoundedCornerShape(24.dp))
                    .background(Brush.linearGradient(listOf(c.gradientStart, c.gradientEnd)))
                    .clickable { toggleLanScan() },
                contentAlignment = Alignment.Center
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    if (lanRunning) {
                        CircularProgressIndicator(
                            modifier = Modifier.size(18.dp),
                            color = Color.White,
                            strokeWidth = 2.dp
                        )
                    }
                    Text(
                        text = if (lanRunning) "停止扫描" else "开始扫描",
                        fontSize = 16.sp,
                        fontWeight = FontWeight.Medium,
                        color = Color.White
                    )
                }
            }
            if (lanTotalCount > 0) {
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
                            text = if (lanRunning) "扫描中…" else "扫描完成",
                            fontSize = 13.sp,
                            color = c.textSecondary
                        )
                        Spacer(modifier = Modifier.weight(1f))
                        Text(
                            text = "在线 ${lanHosts.size} / 已扫 $lanDoneCount",
                            fontSize = 13.sp,
                            fontWeight = FontWeight.Bold,
                            color = c.primary
                        )
                    }
                    LinearProgressIndicator(
                        progress = { if (lanTotalCount == 0) 0f else lanDoneCount / lanTotalCount.toFloat() },
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(top = 8.dp)
                            .height(6.dp),
                        color = c.primary,
                        trackColor = c.sliderTrack,
                        gapSize = 0.dp,
                        drawStopIndicator = {}
                    )
                    lanHosts.forEach { item ->
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(top = 8.dp)
                                .clip(RoundedCornerShape(12.dp))
                                .background(c.inputBg)
                                .clickable {
                                    Haptics.tick(view)
                                    lanActionIp = item.ip
                                    lanActionPort = item.openPort
                                    lanActionVisible = true
                                }
                                .padding(top = 10.dp, bottom = 10.dp, start = 12.dp, end = 12.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Text(
                                text = item.ip,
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
                                        .background(c.cardBg),
                                    contentAlignment = Alignment.Center
                                ) {
                                    Text(
                                        text = item.serviceName,
                                        fontSize = 11.sp,
                                        color = c.textSecondary,
                                        modifier = Modifier.padding(horizontal = 8.dp)
                                    )
                                }
                            }
                            Spacer(modifier = Modifier.weight(1f))
                            Text(
                                text = "端口 ${item.openPort}",
                                fontSize = 12.sp,
                                color = c.textSecondary,
                                fontFamily = FontFamily.Monospace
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
                    if (!lanRunning && lanHosts.isEmpty()) {
                        Text(
                            text = "未发现在线设备",
                            fontSize = 13.sp,
                            color = c.textSecondary,
                            textAlign = TextAlign.Center,
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(top = 12.dp)
                        )
                    }
                    Text(
                        text = "点击在线设备可选择 端口扫描 / Telnet / Ping / 复制 IP / 添加为 WoL 设备",
                        fontSize = 11.sp,
                        color = c.textSecondary,
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(top = 10.dp)
                    )
                }
            }
            Text(
                text = "系统未开放 ICMP，通过并发 TCP 探测常用端口（SMB / HTTP / HTTPS / SSH 等）判断设备是否在线；任一端口有响应即判定在线，未开放常用端口的设备无法被发现。仅支持 /24 - /30 网段，需与目标设备处于同一局域网。",
                fontSize = 11.sp,
                color = c.textSecondary,
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 10.dp)
            )
        }
    }

    if (lanActionVisible) {
        ModalBottomSheet(onDismissRequest = { lanActionVisible = false }) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(start = 16.dp, end = 16.dp, bottom = 24.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                Text(
                    text = "${lanActionIp} · 选择操作",
                    fontSize = 16.sp,
                    fontWeight = FontWeight.Bold,
                    color = c.textPrimary
                )
                LanActionRow(
                    icon = Icons.Filled.Search,
                    title = "端口扫描",
                    subtitle = "扫描该设备的常用端口"
                ) {
                    lanActionVisible = false
                }
                LanActionRow(
                    icon = Icons.Filled.SettingsInputAntenna,
                    title = "Telnet 连接",
                    subtitle = "连接该设备端口收发数据"
                ) {
                    lanActionVisible = false
                }
                LanActionRow(
                    icon = Icons.Filled.Wifi,
                    title = "Ping 延迟测试",
                    subtitle = "测试该设备端口的连接延迟"
                ) {
                    lanActionVisible = false
                }
                LanActionRow(
                    icon = Icons.Filled.ContentCopy,
                    title = "复制 IP 地址",
                    subtitle = "复制该设备地址到剪贴板"
                ) {
                    lanActionVisible = false
                    copyRowValue("lan_${lanActionIp}", lanActionIp, -1f, -1f)
                }
                LanActionRow(
                    icon = Icons.Filled.Power,
                    title = "添加为 WoL 设备",
                    subtitle = "以该设备 IP 预填唤醒设备表单"
                ) {
                    lanActionVisible = false
                }
            }
        }
    }
}

@Composable
private fun LanActionRow(icon: ImageVector, title: String, subtitle: String, onClick: () -> Unit) {
    val c = LocalAppColors.current
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .height(60.dp)
            .clip(RoundedCornerShape(12.dp))
            .background(c.inputBg)
            .clickable(onClick = onClick)
            .padding(horizontal = 14.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        Icon(
            imageVector = icon,
            contentDescription = null,
            tint = c.primary,
            modifier = Modifier.size(20.dp)
        )
        Column(
            modifier = Modifier.weight(1f),
            verticalArrangement = Arrangement.spacedBy(2.dp)
        ) {
            Text(
                text = title,
                fontSize = 15.sp,
                fontWeight = FontWeight.Bold,
                color = c.primary
            )
            Text(
                text = subtitle,
                fontSize = 11.sp,
                color = c.textSecondary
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
