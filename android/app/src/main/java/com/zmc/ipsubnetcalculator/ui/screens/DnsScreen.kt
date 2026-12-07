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
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.outlined.ContentCopy
import androidx.compose.material.icons.outlined.NetworkPing
import androidx.compose.material.icons.outlined.Search
import androidx.compose.material.icons.outlined.Terminal
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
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
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.zmc.ipsubnetcalculator.model.resolveDomain
import com.zmc.ipsubnetcalculator.model.sanitizeDomainText
import com.zmc.ipsubnetcalculator.model.validateCompleteDomain
import com.zmc.ipsubnetcalculator.model.validateDomainInput
import com.zmc.ipsubnetcalculator.ui.CopyFeedback
import com.zmc.ipsubnetcalculator.ui.Haptics
import com.zmc.ipsubnetcalculator.ui.components.AppTextField
import com.zmc.ipsubnetcalculator.ui.components.ErrorRowArea
import com.zmc.ipsubnetcalculator.ui.components.InputError
import com.zmc.ipsubnetcalculator.ui.components.PanelScaffold
import com.zmc.ipsubnetcalculator.ui.components.SectionLabel
import com.zmc.ipsubnetcalculator.ui.rememberPerformCopy
import com.zmc.ipsubnetcalculator.ui.theme.LocalAppColors
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.launch

/** 移植自 HarmonyOS DnsPanel.ets（域名解析） */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun DnsScreen(onBack: () -> Unit) {
    val c = LocalAppColors.current
    val view = LocalView.current
    val performCopy = rememberPerformCopy()
    val scope = rememberCoroutineScope()

    var dnsHostText by remember { mutableStateOf("") }
    var dnsHostError by remember { mutableStateOf("") }
    var dnsResolving by remember { mutableStateOf(false) }
    var dnsIpv4List by remember { mutableStateOf(listOf<String>()) }
    var dnsIpv6List by remember { mutableStateOf(listOf<String>()) }
    var dnsActionAddress by remember { mutableStateOf("") }
    var dnsActionVisible by remember { mutableStateOf(false) }
    var errorText by remember { mutableStateOf("") }
    var copiedRowId by remember { mutableStateOf("") }

    fun setError(message: String) {
        errorText = message
    }

    fun handleDnsHostChange(text: String) {
        val cleaned = sanitizeDomainText(text)
        if (cleaned == dnsHostText) {
            dnsHostText = ""
        }
        dnsHostText = cleaned
        dnsHostError = validateDomainInput(cleaned)
    }

    fun copyRowValue(rowId: String, text: String) {
        val feedback = CopyFeedback()
        feedback.onCopied = { copiedId -> copiedRowId = copiedId }
        performCopy(feedback, rowId, text, -1f, -1f)
    }

    fun startDnsResolve() {
        if (dnsResolving) {
            return
        }
        var host = dnsHostText.trim()
        if (host.endsWith(".")) {
            host = host.substring(0, host.length - 1)
        }
        val domainError = validateCompleteDomain(host)
        if (domainError.isNotEmpty()) {
            dnsHostError = domainError
            return
        }
        errorText = ""
        dnsIpv4List = listOf()
        dnsIpv6List = listOf()
        dnsResolving = true
        scope.launch {
            try {
                val result = resolveDomain(host)
                dnsResolving = false
                dnsIpv4List = result.ipv4List
                dnsIpv6List = result.ipv6List
                if (result.ipv4List.isEmpty() && result.ipv6List.isEmpty()) {
                    setError("解析失败：未获取到任何 IP 地址")
                } else {
                    Haptics.success(view)
                }
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                dnsResolving = false
                setError("解析失败：${e.message}")
            }
        }
    }

    PanelScaffold(title = "域名解析", onBack = onBack) {
        SectionLabel(labelText = "域名")
        AppTextField(
            value = dnsHostText,
            onValueChange = { text -> handleDnsHostChange(text) },
            placeholder = "例如 www.example.com",
            isError = dnsHostError.isNotEmpty(),
            modifier = Modifier.padding(top = 6.dp)
        )
        InputError(errorText = dnsHostError)
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 14.dp)
                .height(48.dp)
                .clip(RoundedCornerShape(24.dp))
                .background(Brush.linearGradient(listOf(c.gradientStart, c.gradientEnd)))
                .clickable(enabled = !dnsResolving) { startDnsResolve() },
            contentAlignment = Alignment.Center
        ) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                if (dnsResolving) {
                    CircularProgressIndicator(
                        modifier = Modifier.size(18.dp),
                        color = Color.White,
                        strokeWidth = 2.dp
                    )
                }
                Text(
                    text = if (dnsResolving) "解析中…" else "解析",
                    fontSize = 16.sp,
                    fontWeight = FontWeight.Medium,
                    color = Color.White
                )
            }
        }
        ErrorRowArea(errorText = errorText)
        if (dnsIpv4List.isNotEmpty() || dnsIpv6List.isNotEmpty()) {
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
                        text = if (dnsResolving) "解析中…" else "解析结果",
                        fontSize = 13.sp,
                        color = c.textSecondary,
                        modifier = Modifier.weight(1f)
                    )
                    Text(
                        text = "IPv4 ${dnsIpv4List.size} 条 · IPv6 ${dnsIpv6List.size} 条",
                        fontSize = 13.sp,
                        fontWeight = FontWeight.Bold,
                        color = c.primary
                    )
                }
                if (dnsIpv4List.isNotEmpty()) {
                    DnsAddrList(
                        listTitle = "A 记录（IPv4）",
                        addrList = dnsIpv4List,
                        onAddrClick = { addr ->
                            Haptics.tick(view)
                            dnsActionAddress = addr
                            dnsActionVisible = true
                        }
                    )
                }
                if (dnsIpv6List.isNotEmpty()) {
                    DnsAddrList(
                        listTitle = "AAAA 记录（IPv6）",
                        addrList = dnsIpv6List,
                        onAddrClick = { addr ->
                            Haptics.tick(view)
                            dnsActionAddress = addr
                            dnsActionVisible = true
                        }
                    )
                }
                Text(
                    text = "点击解析出的 IP 地址可选择 端口扫描 / Telnet / Ping",
                    fontSize = 11.sp,
                    color = c.textSecondary,
                    textAlign = TextAlign.Center,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 10.dp)
                )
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
                text = "· 通过系统默认网络（含 VPN）的 DNS 服务器解析域名",
                fontSize = 11.sp,
                color = c.textSecondary,
                lineHeight = 17.sp,
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 8.dp)
            )
            Text(
                text = "· 同时返回 A（IPv4）与 AAAA（IPv6）记录，网站常有多条解析结果",
                fontSize = 11.sp,
                color = c.textSecondary,
                lineHeight = 17.sp,
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 4.dp)
            )
            Text(
                text = "· 域名不存在、DNS 被劫持或网络异常时解析会失败",
                fontSize = 11.sp,
                color = c.textSecondary,
                lineHeight = 17.sp,
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 4.dp)
            )
            Text(
                text = "· 点击解析出的 IP 地址（IPv4 / IPv6）可直接发起 端口扫描 / Telnet / Ping",
                fontSize = 11.sp,
                color = c.textSecondary,
                lineHeight = 17.sp,
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 4.dp)
            )
        }
    }

    if (dnsActionVisible) {
        ModalBottomSheet(onDismissRequest = { dnsActionVisible = false }) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(start = 16.dp, end = 16.dp, bottom = 24.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                Text(
                    text = "$dnsActionAddress · 选择操作",
                    fontSize = 16.sp,
                    fontWeight = FontWeight.Bold,
                    color = c.textPrimary
                )
                DnsActionRow(
                    icon = Icons.Outlined.Search,
                    title = "端口扫描",
                    subtitle = "扫描该主机的常用端口"
                ) {
                    dnsActionVisible = false
                }
                DnsActionRow(
                    icon = Icons.Outlined.Terminal,
                    title = "Telnet 连接",
                    subtitle = "连接该主机指定端口收发数据"
                ) {
                    dnsActionVisible = false
                }
                DnsActionRow(
                    icon = Icons.Outlined.NetworkPing,
                    title = "Ping 延迟测试",
                    subtitle = "测试该主机指定端口的连接延迟"
                ) {
                    dnsActionVisible = false
                }
                DnsActionRow(
                    icon = Icons.Outlined.ContentCopy,
                    title = "复制 IP 地址",
                    subtitle = "复制该地址到剪贴板"
                ) {
                    dnsActionVisible = false
                    copyRowValue("dns_$dnsActionAddress", dnsActionAddress)
                }
            }
        }
    }
}

@Composable
private fun DnsAddrList(listTitle: String, addrList: List<String>, onAddrClick: (String) -> Unit) {
    val c = LocalAppColors.current
    Column(modifier = Modifier.fillMaxWidth()) {
        Text(
            text = listTitle,
            fontSize = 12.sp,
            fontWeight = FontWeight.Bold,
            color = c.textSecondary,
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 6.dp)
        )
        addrList.forEach { addr ->
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 6.dp)
                    .clip(RoundedCornerShape(10.dp))
                    .background(c.inputBg)
                    .clickable { onAddrClick(addr) }
                    .padding(top = 8.dp, bottom = 8.dp, start = 12.dp, end = 12.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text(
                    text = addr,
                    fontSize = 13.sp,
                    color = c.textPrimary,
                    fontFamily = FontFamily.Monospace,
                    modifier = Modifier.weight(1f)
                )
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

@Composable
private fun DnsActionRow(icon: ImageVector, title: String, subtitle: String, onClick: () -> Unit) {
    val c = LocalAppColors.current
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .height(60.dp)
            .clip(RoundedCornerShape(12.dp))
            .background(c.inputBg)
            .clickable { onClick() }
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
        Column(modifier = Modifier.weight(1f)) {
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
