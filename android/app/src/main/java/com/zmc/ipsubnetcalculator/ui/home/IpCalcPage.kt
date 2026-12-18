@file:OptIn(androidx.compose.material3.ExperimentalMaterial3Api::class)
package com.zmc.ipsubnetcalculator.ui.home

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.widget.Toast
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.ContentCopy
import androidx.compose.material.icons.outlined.ExpandLess
import androidx.compose.material.icons.outlined.ExpandMore
import androidx.compose.material.icons.outlined.Settings
import androidx.compose.material3.Icon
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.zmc.ipsubnetcalculator.model.bigIntToCompressedIpv6
import com.zmc.ipsubnetcalculator.model.bigIntToFullIpv6
import com.zmc.ipsubnetcalculator.model.getIpCategory
import com.zmc.ipsubnetcalculator.model.getIpUsage
import com.zmc.ipsubnetcalculator.model.getIpv6Type
import com.zmc.ipsubnetcalculator.model.intToBinaryText
import com.zmc.ipsubnetcalculator.model.intToIpText
import com.zmc.ipsubnetcalculator.model.ipBytesToInt
import com.zmc.ipsubnetcalculator.model.parseIpToBytes
import com.zmc.ipsubnetcalculator.model.parseIpv6Prefix
import com.zmc.ipsubnetcalculator.model.parseIpv6ToBigInt
import com.zmc.ipsubnetcalculator.model.parseMaskToPrefix
import com.zmc.ipsubnetcalculator.model.prefixToMaskInt
import com.zmc.ipsubnetcalculator.model.sanitizeDigitsText
import com.zmc.ipsubnetcalculator.model.sanitizeIpV4Text
import com.zmc.ipsubnetcalculator.model.sanitizeIpV6Text
import com.zmc.ipsubnetcalculator.model.validateCompleteIp
import com.zmc.ipsubnetcalculator.ui.CopyFeedback
import com.zmc.ipsubnetcalculator.ui.Haptics
import com.zmc.ipsubnetcalculator.ui.components.EffectSlider
import com.zmc.ipsubnetcalculator.ui.IpSubnetRow
import com.zmc.ipsubnetcalculator.ui.components.AppTextField
import com.zmc.ipsubnetcalculator.ui.components.CalcButtonArea
import com.zmc.ipsubnetcalculator.ui.components.DetailOverlayArea
import com.zmc.ipsubnetcalculator.ui.components.ErrorRowArea
import com.zmc.ipsubnetcalculator.ui.components.InputError
import com.zmc.ipsubnetcalculator.ui.components.ResultCardArea
import com.zmc.ipsubnetcalculator.ui.components.ScrollDeltaReporter
import com.zmc.ipsubnetcalculator.ui.components.SectionLabel
import com.zmc.ipsubnetcalculator.ui.rememberPerformCopy
import com.zmc.ipsubnetcalculator.ui.theme.LocalAppColors
import java.math.BigInteger
import kotlin.math.roundToInt

/** 主页 IPv4 计算页（对应鸿蒙 Index.ets Swiper 第 1 页） */
@Composable
fun IpV4Page(onScrollDelta: (Int) -> Unit, onSwitchMode: (Int) -> Unit = {}) {
    IpCalcPage(isIpv6 = false, onScrollDelta = onScrollDelta, onSwitchMode = onSwitchMode)
}

/** 主页 IPv6 计算页（对应鸿蒙 Index.ets Swiper 第 2 页） */
@Composable
fun IpV6Page(onScrollDelta: (Int) -> Unit, onSwitchMode: (Int) -> Unit = {}) {
    IpCalcPage(isIpv6 = true, onScrollDelta = onScrollDelta, onSwitchMode = onSwitchMode)
}

/** IP 子网计算页（IPv4/IPv6 二合一）：移植自 HarmonyOS Index.ets */
@Composable
private fun IpCalcPage(isIpv6: Boolean, onScrollDelta: (Int) -> Unit, onSwitchMode: (Int) -> Unit = {}) {
    val c = LocalAppColors.current
    val view = LocalView.current
    val context = LocalContext.current
    val performCopy = rememberPerformCopy()

    var ipV4Text by remember { mutableStateOf("192.168.1.10") }
    var ipV6Text by remember { mutableStateOf("2001:db8::1") }
    var v4MaskText by remember { mutableStateOf("24") }
    var v6PrefixText by remember { mutableStateOf("64") }
    var v4SliderValue by remember { mutableIntStateOf(24) }
    var v6SliderValue by remember { mutableIntStateOf(64) }
    var v4PreviewText by remember { mutableStateOf("") }
    var v6PreviewText by remember { mutableStateOf("") }
    var errorText by remember { mutableStateOf("") }
    var resultList by remember { mutableStateOf(listOf<IpSubnetRow>()) }
    var showDetail by remember { mutableStateOf(false) }
    var copiedRowId by remember { mutableStateOf("") }
    var v4IpError by remember { mutableStateOf("") }
    var v4MaskError by remember { mutableStateOf("") }
    var v6IpError by remember { mutableStateOf("") }
    var v6PrefixError by remember { mutableStateOf("") }

    fun updateV4Preview(prefix: Int) {
        v4SliderValue = prefix
        v4PreviewText = "/$prefix"
    }

    fun updateV6Preview(prefix: Int) {
        v6SliderValue = prefix
        v6PreviewText = "/$prefix"
    }

    fun buildIpv6MaskBinary(prefix: Int): String {
        val result = StringBuilder()
        for (i in 0 until 128) {
            result.append(if (i < prefix) '1' else '0')
            if (i % 16 == 15 && i < 127) {
                result.append('.')
            }
        }
        return result.toString()
    }

    fun buildIpv6Binary(value: BigInteger): String {
        val result = StringBuilder()
        for (i in 0 until 128) {
            val bit = value.shiftRight(127 - i).and(BigInteger.ONE)
            result.append(if (bit == BigInteger.ONE) '1' else '0')
            if (i % 16 == 15 && i < 127) {
                result.append('.')
            }
        }
        return result.toString()
    }

    fun calculateV4() {
        v4IpError = ""
        v4MaskError = ""
        if (ipV4Text.trim().isEmpty() || v4MaskText.trim().isEmpty()) {
            errorText = ""
            return
        }
        val ipBytes = parseIpToBytes(ipV4Text)
        if (ipBytes.size != 4) {
            val ipError = validateCompleteIp(ipV4Text)
            v4IpError = if (ipError != "请输入主机地址") ipError else "IP 地址需为 4 段，如 192.168.1.10"
            errorText = ""
            return
        }
        val prefix = parseMaskToPrefix(v4MaskText)
        if (prefix < 0) {
            v4MaskError = "子网掩码需为 0-32 或点分十进制，如 24 或 255.255.255.0"
            errorText = ""
            return
        }
        errorText = ""
        updateV4Preview(prefix)
        val ipInt = ipBytesToInt(ipBytes)
        val maskInt = prefixToMaskInt(prefix)
        val networkInt = ipInt and maskInt
        val broadcastInt = (networkInt or maskInt.inv()) and 0xFFFFFFFFL
        val totalAddresses = 1L shl (32 - prefix)
        var usableHosts = 1L
        var firstHost = networkInt
        var lastHost = broadcastInt
        if (prefix <= 30) {
            usableHosts = totalAddresses - 2
            firstHost = networkInt + 1
            lastHost = broadcastInt - 1
        } else if (prefix == 31) {
            usableHosts = 2
        }
        val rows = mutableListOf(
            IpSubnetRow("network", "网络地址", "${intToIpText(networkInt)}/$prefix"),
            IpSubnetRow("mask", "子网掩码", intToIpText(maskInt)),
            IpSubnetRow("wildcard", "反掩码（Wildcard）", intToIpText(maskInt.inv() and 0xFFFFFFFFL)),
            IpSubnetRow("broadcast", "广播地址", intToIpText(broadcastInt)),
            IpSubnetRow("range", "可用主机范围", "${intToIpText(firstHost)} ~ ${intToIpText(lastHost)}"),
            IpSubnetRow("usable", "可用主机数", usableHosts.toString()),
            IpSubnetRow("total", "地址总数", totalAddresses.toString()),
            IpSubnetRow("category", "地址类别", getIpCategory(ipBytes[0])),
            IpSubnetRow("usage", "地址用途", getIpUsage(ipBytes)),
            IpSubnetRow("ipBinary", "IP 二进制", intToBinaryText(ipInt)),
            IpSubnetRow("maskBinary", "掩码二进制", intToBinaryText(maskInt)),
            IpSubnetRow("wildcardBinary", "反掩码二进制", intToBinaryText(maskInt.inv() and 0xFFFFFFFFL))
        )
        if (prefix == 31) {
            rows.add(IpSubnetRow("note", "说明", "RFC 3021 点对点链路：2 个地址均可用，无广播地址"))
        } else if (prefix == 32) {
            rows.add(IpSubnetRow("note", "说明", "/32 为主机地址，无网络/广播概念"))
        }
        resultList = rows
    }

    fun calculateV6() {
        v6IpError = ""
        v6PrefixError = ""
        if (ipV6Text.trim().isEmpty() || v6PrefixText.trim().isEmpty()) {
            errorText = ""
            return
        }
        val ipValue = parseIpv6ToBigInt(ipV6Text)
        if (ipValue == null) {
            v6IpError = "IPv6 地址格式不正确，如 2001:db8::1"
            errorText = ""
            return
        }
        val prefix = parseIpv6Prefix(v6PrefixText)
        if (prefix < 0) {
            v6PrefixError = "前缀长度需为 0-128，如 64"
            errorText = ""
            return
        }
        errorText = ""
        updateV6Preview(prefix)
        val shiftBits = 128 - prefix
        val totalAddresses = BigInteger.ONE.shiftLeft(shiftBits)
        val networkValue = ipValue.and(BigInteger.ONE.shiftLeft(shiftBits).subtract(BigInteger.ONE).not())
        val lastValue = networkValue.add(totalAddresses).subtract(BigInteger.ONE)
        val totalText = if (totalAddresses > BigInteger.valueOf(4294967295L)) {
            "2^$prefix（$totalAddresses）"
        } else {
            totalAddresses.toString()
        }
        resultList = listOf(
            IpSubnetRow("network", "网络地址", "${bigIntToCompressedIpv6(networkValue)}/$prefix"),
            IpSubnetRow("full", "完整格式", bigIntToFullIpv6(networkValue)),
            IpSubnetRow("first", "起始地址", bigIntToCompressedIpv6(networkValue)),
            IpSubnetRow("last", "结束地址", bigIntToCompressedIpv6(lastValue)),
            IpSubnetRow("total", "地址总数", totalText),
            IpSubnetRow("ipBinary", "IP 二进制", buildIpv6Binary(ipValue)),
            IpSubnetRow("prefixBinary", "前缀二进制", buildIpv6MaskBinary(prefix)),
            IpSubnetRow("type", "地址类型", getIpv6Type(ipValue)),
            IpSubnetRow("compressed", "输入压缩格式", bigIntToCompressedIpv6(ipValue))
        )
    }

    fun doCalculate() {
        if (isIpv6) {
            calculateV6()
        } else {
            calculateV4()
        }
    }

    fun handleIpV4Change(text: String) {
        ipV4Text = sanitizeIpV4Text(text)
        calculateV4()
    }

    fun handleV4MaskChange(text: String) {
        v4MaskText = sanitizeIpV4Text(text)
        calculateV4()
    }

    fun handleIpV6Change(text: String) {
        ipV6Text = sanitizeIpV6Text(text)
        calculateV6()
    }

    fun handleV6PrefixChange(text: String) {
        v6PrefixText = sanitizeDigitsText(text)
        calculateV6()
    }

    fun openDetail() {
        if (showDetail) {
            return
        }
        Haptics.tick(view)
        showDetail = true
    }

    fun closeDetail() {
        if (!showDetail) {
            return
        }
        Haptics.tick(view)
        showDetail = false
    }

    fun copyRowValue(rowId: String, text: String) {
        val feedback = CopyFeedback()
        feedback.onCopied = { copiedId -> copiedRowId = copiedId }
        performCopy(feedback, rowId, text, -1f, -1f)
    }

    fun copyAllResults() {
        if (resultList.isEmpty()) return
        val text = resultList.joinToString("\n") { "${it.rowLabel}：${it.rowValue}" }
        val cm = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
        cm.setPrimaryClip(ClipData.newPlainText("subnet", text))
        Toast.makeText(context, "已复制全部结果", Toast.LENGTH_SHORT).show()
        Haptics.success(view)
        copiedRowId = "all"
    }

    LaunchedEffect(Unit) {
        updateV4Preview(24)
        updateV6Preview(64)
        if (isIpv6) calculateV6() else calculateV4()
    }

    val scrollState = rememberScrollState()
    ScrollDeltaReporter(scrollState = scrollState, onScrollDelta = onScrollDelta)

    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(scrollState)
            .padding(start = 16.dp, end = 16.dp, top = 44.dp, bottom = 104.dp)
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Box(
                modifier = Modifier
                    .size(32.dp)
                    .clip(RoundedCornerShape(10.dp))
                    .background(Brush.linearGradient(listOf(c.logoStart, c.logoEnd))),
                contentAlignment = Alignment.Center
            ) {
                Text(text = "IP", fontSize = 13.sp, fontWeight = FontWeight.Bold, color = c.logoText)
            }
            Text(
                text = "IP 子网计算器",
                fontSize = 14.sp,
                fontWeight = FontWeight.Medium,
                color = c.textPrimary,
                modifier = Modifier.padding(start = 10.dp)
            )
        }
        CalcModeSwitch(active = if (isIpv6) 1 else 0, onSwitch = onSwitchMode)

        ResultCardArea(
            resultRows = resultList,
            heroVisible = true,
            heroOnly = true,
            modeLabel = if (isIpv6) "IPv6" else "IPv4",
            copiedRowId = copiedRowId,
            onOpenDetail = { showDetail = !showDetail },
            onCopyRow = { rowId, text, _, _ -> copyRowValue(rowId, text) }
        )

        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 14.dp)
                .clip(RoundedCornerShape(20.dp))
                .background(c.cardBg)
                .border(1.dp, c.cardBorder, RoundedCornerShape(20.dp))
                .padding(14.dp)
        ) {
            if (!isIpv6) {
                Text("IP 地址", fontSize = 12.sp, fontWeight = FontWeight.Medium, color = c.textSecondary)
                AppTextField(
                    value = ipV4Text,
                    onValueChange = { text -> handleIpV4Change(text) },
                    placeholder = "例如 192.168.1.10",
                    isError = v4IpError.isNotEmpty(),
                    highlightFocus = true,
                    monospace = true,
                    fontSize = 16.sp,
                    modifier = Modifier.padding(top = 6.dp)
                )
                InputError(errorText = v4IpError)
                Row(
                    modifier = Modifier.fillMaxWidth().padding(top = 12.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text("子网掩码", fontSize = 12.sp, fontWeight = FontWeight.Medium, color = c.textSecondary)
                    Spacer(modifier = Modifier.weight(1f))
                    Text(v4PreviewText, fontSize = 20.sp, fontWeight = FontWeight.Bold, color = c.primary, fontFamily = FontFamily.Monospace)
                }
                EffectSlider(
                    value = v4SliderValue.toFloat(),
                    onValueChange = { raw ->
                        val value = raw.roundToInt()
                        if (value != v4SliderValue) Haptics.tick(view)
                        v4MaskText = value.toString()
                        updateV4Preview(value)
                        calculateV4()
                    },
                    valueRange = 0f..32f,
                    steps = 0,
                    modifier = Modifier.padding(top = 4.dp)
                )
                Row(modifier = Modifier.fillMaxWidth().padding(horizontal = 4.dp), verticalAlignment = Alignment.CenterVertically) {
                    listOf("0", "8", "16", "24", "32").forEachIndexed { idx, t ->
                        Text(t, fontSize = 10.sp, color = c.textSecondary)
                        if (idx < 4) Spacer(modifier = Modifier.weight(1f))
                    }
                }
                InputError(errorText = v4MaskError)
                Row(modifier = Modifier.fillMaxWidth().padding(top = 10.dp), horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                    PresetChip("/16") { Haptics.tick(view); v4MaskText = "16"; updateV4Preview(16); calculateV4() }
                    PresetChip("/24") { Haptics.tick(view); v4MaskText = "24"; updateV4Preview(24); calculateV4() }
                    PresetChip("/30") { Haptics.tick(view); v4MaskText = "30"; updateV4Preview(30); calculateV4() }
                    PresetChip("255.255.255.0") { Haptics.tick(view); v4MaskText = "255.255.255.0"; calculateV4() }
                }
            } else {
                Text("IPv6 地址", fontSize = 12.sp, fontWeight = FontWeight.Medium, color = c.textSecondary)
                AppTextField(
                    value = ipV6Text,
                    onValueChange = { text -> handleIpV6Change(text) },
                    placeholder = "例如 2001:db8::1",
                    isError = v6IpError.isNotEmpty(),
                    highlightFocus = true,
                    monospace = true,
                    modifier = Modifier.padding(top = 6.dp)
                )
                InputError(errorText = v6IpError)
                Row(
                    modifier = Modifier.fillMaxWidth().padding(top = 12.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text("前缀长度", fontSize = 12.sp, fontWeight = FontWeight.Medium, color = c.textSecondary)
                    Spacer(modifier = Modifier.weight(1f))
                    Text(v6PreviewText, fontSize = 20.sp, fontWeight = FontWeight.Bold, color = c.primary, fontFamily = FontFamily.Monospace)
                }
                EffectSlider(
                    value = v6SliderValue.toFloat(),
                    onValueChange = { raw ->
                        val value = raw.roundToInt()
                        if (value != v6SliderValue) Haptics.tick(view)
                        v6PrefixText = value.toString()
                        updateV6Preview(value)
                        calculateV6()
                    },
                    valueRange = 0f..128f,
                    steps = 0,
                    modifier = Modifier.padding(top = 4.dp)
                )
                Row(modifier = Modifier.fillMaxWidth().padding(horizontal = 4.dp), verticalAlignment = Alignment.CenterVertically) {
                    listOf("0", "32", "64", "96", "128").forEachIndexed { idx, t ->
                        Text(t, fontSize = 10.sp, color = c.textSecondary)
                        if (idx < 4) Spacer(modifier = Modifier.weight(1f))
                    }
                }
                InputError(errorText = v6PrefixError)
                Row(modifier = Modifier.fillMaxWidth().padding(top = 10.dp), horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                    PresetChip("/48") { Haptics.tick(view); v6PrefixText = "48"; updateV6Preview(48); calculateV6() }
                    PresetChip("/56") { Haptics.tick(view); v6PrefixText = "56"; updateV6Preview(56); calculateV6() }
                    PresetChip("/64") { Haptics.tick(view); v6PrefixText = "64"; updateV6Preview(64); calculateV6() }
                    PresetChip("/128") { Haptics.tick(view); v6PrefixText = "128"; updateV6Preview(128); calculateV6() }
                }
            }
        }

        ErrorRowArea(errorText = errorText)

        Row(
            modifier = Modifier.fillMaxWidth().padding(top = 14.dp),
            horizontalArrangement = Arrangement.spacedBy(10.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Row(
                modifier = Modifier
                    .weight(1f)
                    .height(46.dp)
                    .clip(RoundedCornerShape(14.dp))
                    .background(c.primary)
                    .clickable { copyAllResults() },
                horizontalArrangement = Arrangement.Center,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Icon(Icons.Outlined.ContentCopy, contentDescription = null, tint = c.onPrimary, modifier = Modifier.size(17.dp))
                Text("复制全部结果", fontSize = 15.sp, fontWeight = FontWeight.Medium, color = c.onPrimary, modifier = Modifier.padding(start = 8.dp))
            }
            Box(
                modifier = Modifier
                    .size(46.dp)
                    .clip(RoundedCornerShape(14.dp))
                    .background(c.cardBg)
                    .border(1.dp, c.cardBorder, RoundedCornerShape(14.dp))
                    .clickable { Haptics.tick(view); showDetail = !showDetail },
                contentAlignment = Alignment.Center
            ) {
                Icon(
                    imageVector = if (showDetail) Icons.Outlined.ExpandLess else Icons.Outlined.ExpandMore,
                    contentDescription = "明细",
                    tint = c.primary,
                    modifier = Modifier.size(20.dp)
                )
            }
        }

        AnimatedVisibility(visible = showDetail && resultList.size > 1) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 12.dp)
                    .clip(RoundedCornerShape(20.dp))
                    .background(c.cardBg)
                    .border(1.dp, c.cardBorder, RoundedCornerShape(20.dp))
                    .padding(start = 15.dp, end = 15.dp, top = 12.dp, bottom = 6.dp)
            ) {
                Row(modifier = Modifier.fillMaxWidth().padding(bottom = 4.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text("完整参数明细", fontSize = 14.sp, fontWeight = FontWeight.Bold, color = c.textPrimary)
                    Spacer(modifier = Modifier.weight(1f))
                    Text(
                        "收起",
                        fontSize = 12.sp,
                        color = c.primary,
                        modifier = Modifier.clickable { Haptics.tick(view); showDetail = false }.padding(4.dp)
                    )
                }
                resultList.drop(1).forEach { row ->
                    Spacer(modifier = Modifier.fillMaxWidth().height(1.dp).background(c.divider))
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clickable { copyRowValue(row.rowId, row.rowValue) }
                            .padding(vertical = 10.dp),
                        verticalAlignment = Alignment.Top
                    ) {
                        Column(modifier = Modifier.weight(1f)) {
                            Text(row.rowLabel, fontSize = 11.5.sp, color = c.textSecondary)
                            Text(
                                row.rowValue,
                                fontSize = 13.sp,
                                fontWeight = FontWeight.Medium,
                                color = c.textPrimary,
                                fontFamily = FontFamily.Monospace,
                                modifier = Modifier.padding(top = 2.dp)
                            )
                        }
                        Icon(
                            Icons.Outlined.ContentCopy,
                            contentDescription = "复制",
                            tint = if (copiedRowId == row.rowId) c.primary else c.textSecondary,
                            modifier = Modifier.padding(start = 8.dp, top = 12.dp).size(15.dp)
                        )
                    }
                }
            }
        }
        Spacer(modifier = Modifier.height(8.dp))
    }
}

/** 掩码/前缀快捷标签：纯快捷按钮，不做选中高亮 */
@Composable
private fun PresetChip(label: String, onClick: () -> Unit) {
    val c = LocalAppColors.current
    Text(
        text = label,
        fontSize = 12.sp,
        fontWeight = FontWeight.Medium,
        color = c.textSecondary,
        fontFamily = FontFamily.Monospace,
        modifier = Modifier
            .clip(RoundedCornerShape(19.dp))
            .background(c.inputBg)
            .clickable { onClick() }
            .padding(horizontal = 12.dp, vertical = 6.dp)
    )
}

@Composable
private fun CalcModeSwitch(active: Int, onSwitch: (Int) -> Unit) {
    val c = LocalAppColors.current
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(top = 14.dp, bottom = 16.dp)
            .clip(RoundedCornerShape(20.dp))
            .background(c.inputBg)
            .padding(3.dp)
    ) {
        listOf("IPv4", "IPv6").forEachIndexed { idx, label ->
            val selected = active == idx
            Box(
                modifier = Modifier
                    .weight(1f)
                    .height(34.dp)
                    .clip(RoundedCornerShape(17.dp))
                    .background(if (selected) c.cardBg else Color.Transparent)
                    .clickable { if (!selected) onSwitch(idx) },
                contentAlignment = Alignment.Center
            ) {
                Text(
                    text = label,
                    fontSize = 13.sp,
                    fontWeight = if (selected) FontWeight.Bold else FontWeight.Medium,
                    color = if (selected) c.primary else c.textSecondary
                )
            }
        }
    }
}
