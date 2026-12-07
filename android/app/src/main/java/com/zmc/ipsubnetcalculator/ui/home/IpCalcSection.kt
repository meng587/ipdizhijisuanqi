package com.zmc.ipsubnetcalculator.ui.home

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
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
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalView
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
import com.zmc.ipsubnetcalculator.ui.IpSubnetRow
import com.zmc.ipsubnetcalculator.ui.components.AppTextField
import com.zmc.ipsubnetcalculator.ui.components.CalcButtonArea
import com.zmc.ipsubnetcalculator.ui.components.DetailOverlayArea
import com.zmc.ipsubnetcalculator.ui.components.ErrorRowArea
import com.zmc.ipsubnetcalculator.ui.components.InputError
import com.zmc.ipsubnetcalculator.ui.components.ResultCardArea
import com.zmc.ipsubnetcalculator.ui.components.SectionLabel
import com.zmc.ipsubnetcalculator.ui.rememberPerformCopy
import com.zmc.ipsubnetcalculator.ui.theme.LocalAppColors
import java.math.BigInteger
import kotlin.math.roundToInt

/** 主页 IP 计算器区（IPv4/IPv6 子网计算）：移植自 HarmonyOS Index.ets 的 IP 计算部分 */
@Composable
fun IpCalcSection() {
    val c = LocalAppColors.current
    val view = LocalView.current
    val performCopy = rememberPerformCopy()

    var activeMode by remember { mutableIntStateOf(0) }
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
        v4PreviewText = "/$prefix  ${intToIpText(prefixToMaskInt(prefix))}"
    }

    fun updateV6Preview(prefix: Int) {
        v6SliderValue = prefix
        v6PreviewText = "/$prefix  共 2^${128 - prefix} 个地址"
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
        if (activeMode == 1) {
            calculateV6()
        } else if (activeMode == 0) {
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

    fun switchMode(targetMode: Int) {
        if (activeMode == targetMode) {
            return
        }
        Haptics.tick(view)
        activeMode = targetMode
        if (targetMode != 3) {
            doCalculate()
        }
    }

    fun copyRowValue(rowId: String, text: String) {
        val feedback = CopyFeedback()
        feedback.onCopied = { copiedId -> copiedRowId = copiedId }
        performCopy(feedback, rowId, text, -1f, -1f)
    }

    LaunchedEffect(Unit) {
        updateV4Preview(24)
        updateV6Preview(64)
    }

    Column(modifier = Modifier.fillMaxWidth()) {
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 12.dp),
            contentAlignment = Alignment.Center
        ) {
            ModeTabBar(activeMode = activeMode, onModeClick = { targetMode -> switchMode(targetMode) })
        }
        if (activeMode == 0) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 12.dp)
                    .clip(RoundedCornerShape(16.dp))
                    .background(c.cardBg)
                    .border(1.dp, c.cardBorder, RoundedCornerShape(16.dp))
                    .padding(12.dp)
            ) {
                SectionLabel(labelText = "IP 地址")
                AppTextField(
                    value = ipV4Text,
                    onValueChange = { text -> handleIpV4Change(text) },
                    placeholder = "例如 192.168.1.10",
                    isError = v4IpError.isNotEmpty(),
                    modifier = Modifier.padding(top = 6.dp)
                )
                InputError(errorText = v4IpError)
                SectionLabel(labelText = "子网掩码（0-32 或点分十进制）")
                AppTextField(
                    value = v4MaskText,
                    onValueChange = { text -> handleV4MaskChange(text) },
                    placeholder = "例如 24 或 255.255.255.0",
                    isError = v4MaskError.isNotEmpty(),
                    modifier = Modifier.padding(top = 6.dp)
                )
                InputError(errorText = v4MaskError)
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 12.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(
                        text = "拖动滑块快速调整",
                        fontSize = 12.sp,
                        color = c.textSecondary
                    )
                    Text(
                        text = v4PreviewText,
                        fontSize = 16.sp,
                        fontWeight = FontWeight.Bold,
                        color = c.primary,
                        textAlign = TextAlign.End,
                        modifier = Modifier.weight(1f)
                    )
                }
                Slider(
                    value = v4SliderValue.toFloat(),
                    onValueChange = { raw ->
                        val value = raw.roundToInt()
                        if (value != v4SliderValue) {
                            Haptics.tick(view)
                        }
                        v4MaskText = value.toString()
                        updateV4Preview(value)
                        calculateV4()
                    },
                    valueRange = 0f..32f,
                    steps = 31,
                    colors = SliderDefaults.colors(
                        thumbColor = c.primary,
                        activeTrackColor = c.primary,
                        inactiveTrackColor = c.sliderTrack
                    ),
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 2.dp)
                )
            }
            CalcButtonArea(onCalcClick = { doCalculate() })
            ErrorRowArea(errorText = errorText)
            ResultCardArea(
                resultRows = resultList,
                heroVisible = activeMode == 0 && !showDetail,
                copiedRowId = copiedRowId,
                onOpenDetail = { openDetail() },
                onCopyRow = { rowId, text, _, _ -> copyRowValue(rowId, text) }
            )
        } else {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 12.dp)
                    .clip(RoundedCornerShape(16.dp))
                    .background(c.cardBg)
                    .border(1.dp, c.cardBorder, RoundedCornerShape(16.dp))
                    .padding(12.dp)
            ) {
                SectionLabel(labelText = "IPv6 地址")
                AppTextField(
                    value = ipV6Text,
                    onValueChange = { text -> handleIpV6Change(text) },
                    placeholder = "例如 2001:db8::1",
                    isError = v6IpError.isNotEmpty(),
                    modifier = Modifier.padding(top = 6.dp)
                )
                InputError(errorText = v6IpError)
                SectionLabel(labelText = "前缀长度（0-128）")
                AppTextField(
                    value = v6PrefixText,
                    onValueChange = { text -> handleV6PrefixChange(text) },
                    placeholder = "例如 64",
                    isError = v6PrefixError.isNotEmpty(),
                    modifier = Modifier.padding(top = 6.dp)
                )
                InputError(errorText = v6PrefixError)
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 12.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(
                        text = "拖动滑块快速调整",
                        fontSize = 12.sp,
                        color = c.textSecondary
                    )
                    Text(
                        text = v6PreviewText,
                        fontSize = 16.sp,
                        fontWeight = FontWeight.Bold,
                        color = c.primary,
                        textAlign = TextAlign.End,
                        modifier = Modifier.weight(1f)
                    )
                }
                Slider(
                    value = v6SliderValue.toFloat(),
                    onValueChange = { raw ->
                        val value = raw.roundToInt()
                        if (value != v6SliderValue) {
                            Haptics.tick(view)
                        }
                        v6PrefixText = value.toString()
                        updateV6Preview(value)
                        calculateV6()
                    },
                    valueRange = 0f..128f,
                    steps = 127,
                    colors = SliderDefaults.colors(
                        thumbColor = c.primary,
                        activeTrackColor = c.primary,
                        inactiveTrackColor = c.sliderTrack
                    ),
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 2.dp)
                )
            }
            CalcButtonArea(onCalcClick = { doCalculate() })
            ErrorRowArea(errorText = errorText)
            ResultCardArea(
                resultRows = resultList,
                heroVisible = activeMode == 1 && !showDetail,
                copiedRowId = copiedRowId,
                onOpenDetail = { openDetail() },
                onCopyRow = { rowId, text, _, _ -> copyRowValue(rowId, text) }
            )
        }
    }

    if (showDetail) {
        Dialog(
            onDismissRequest = { closeDetail() },
            properties = DialogProperties(usePlatformDefaultWidth = false)
        ) {
            DetailOverlayArea(
                overlayVisible = true,
                resultRows = resultList,
                copiedRowId = copiedRowId,
                onClose = { closeDetail() },
                onCopyRow = { rowId, text, _, _ -> copyRowValue(rowId, text) }
            )
        }
    }
}

@Composable
private fun ModeTabBar(activeMode: Int, onModeClick: (Int) -> Unit) {
    val c = LocalAppColors.current
    Box(
        modifier = Modifier
            .width(164.dp)
            .height(48.dp)
            .clip(RoundedCornerShape(24.dp))
            .background(c.frostedTint)
            .border(1.dp, c.cardBorder, RoundedCornerShape(24.dp))
            .padding(4.dp)
    ) {
        Box(
            modifier = Modifier
                .offset(x = (activeMode * 78).dp)
                .width(78.dp)
                .height(40.dp)
                .clip(RoundedCornerShape(20.dp))
                .background(Brush.linearGradient(listOf(c.gradientStart, c.gradientEnd)))
        )
        Row {
            ModeTabItem(itemLabel = "IPv4", itemSelected = activeMode == 0, onItemClick = { onModeClick(0) })
            ModeTabItem(itemLabel = "IPv6", itemSelected = activeMode == 1, onItemClick = { onModeClick(1) })
        }
    }
}

@Composable
private fun ModeTabItem(itemLabel: String, itemSelected: Boolean, onItemClick: () -> Unit) {
    val c = LocalAppColors.current
    Row(
        modifier = Modifier
            .width(78.dp)
            .height(40.dp)
            .clickable { onItemClick() },
        horizontalArrangement = Arrangement.Center,
        verticalAlignment = Alignment.CenterVertically
    ) {
        Text(
            text = itemLabel,
            fontSize = 13.sp,
            fontWeight = if (itemSelected) FontWeight.Bold else FontWeight.Medium,
            color = if (itemSelected) Color.White else c.textSecondary
        )
    }
}
