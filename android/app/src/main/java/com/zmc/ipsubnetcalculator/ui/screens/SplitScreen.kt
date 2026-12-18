@file:OptIn(androidx.compose.material3.ExperimentalMaterial3Api::class)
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
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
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
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.zmc.ipsubnetcalculator.model.SplitSubnetInfo
import com.zmc.ipsubnetcalculator.model.buildFlsmSubnets
import com.zmc.ipsubnetcalculator.model.buildVlsmSubnets
import com.zmc.ipsubnetcalculator.model.parseMaskToPrefix
import com.zmc.ipsubnetcalculator.model.sanitizeDigitsText
import com.zmc.ipsubnetcalculator.model.sanitizeIpV4Text
import com.zmc.ipsubnetcalculator.ui.CopyFeedback
import com.zmc.ipsubnetcalculator.ui.Haptics
import com.zmc.ipsubnetcalculator.ui.components.AppTextField
import com.zmc.ipsubnetcalculator.ui.components.CalcButtonArea
import com.zmc.ipsubnetcalculator.ui.components.EffectSlider
import com.zmc.ipsubnetcalculator.ui.components.ErrorRowArea
import com.zmc.ipsubnetcalculator.ui.components.InputError
import com.zmc.ipsubnetcalculator.ui.components.PanelScaffold
import com.zmc.ipsubnetcalculator.ui.components.SectionLabel
import com.zmc.ipsubnetcalculator.ui.rememberPerformCopy
import com.zmc.ipsubnetcalculator.ui.theme.LocalAppColors

/** 移植自 HarmonyOS SplitPanel.ets（子网划分） */
@Composable
fun SplitScreen(onBack: () -> Unit) {
    val c = LocalAppColors.current
    val view = LocalView.current
    val performCopy = rememberPerformCopy()

    var splitNetText by remember { mutableStateOf("192.168.1.0") }
    var splitOrigMaskText by remember { mutableStateOf("24") }
    var splitMode by remember { mutableIntStateOf(0) }
    var splitNewPrefixText by remember { mutableStateOf("26") }
    var splitNewPrefixSlider by remember { mutableIntStateOf(26) }
    var splitSliderMin by remember { mutableIntStateOf(25) }
    var splitRenderLimit by remember { mutableIntStateOf(64) }
    var splitPreviewText by remember { mutableStateOf("") }
    var splitHostsText by remember { mutableStateOf("100, 50, 20") }
    var splitSubnets by remember { mutableStateOf(listOf<SplitSubnetInfo>()) }
    var splitSummary by remember { mutableStateOf("") }
    var errorText by remember { mutableStateOf("") }
    var splitNetError by remember { mutableStateOf("") }
    var splitOrigMaskError by remember { mutableStateOf("") }
    var splitNewPrefixError by remember { mutableStateOf("") }
    var splitHostsError by remember { mutableStateOf("") }

    fun copyRowValue(rowId: String, text: String, tapX: Float, tapY: Float) {
        performCopy(CopyFeedback(), rowId, text, tapX, tapY)
    }

    fun sanitizeHostsText(raw: String): String {
        val result = StringBuilder()
        for (ch in raw) {
            if ((ch in '0'..'9') || ch == ',' || ch == '，' || ch == ' ') {
                result.append(ch)
            }
        }
        return result.toString()
    }

    fun clampSplitNewPrefix() {
        val origPrefix = parseMaskToPrefix(splitOrigMaskText)
        if (origPrefix < 0 || origPrefix >= 32) {
            return
        }
        val minPrefix = origPrefix + 1
        val current = splitNewPrefixText.toIntOrNull()
        if (current == null || current < minPrefix) {
            splitNewPrefixText = minPrefix.toString()
        }
        if (splitNewPrefixSlider < minPrefix) {
            splitNewPrefixSlider = minPrefix
        }
    }

    fun updateSplitPreview() {
        val origPrefix = parseMaskToPrefix(splitOrigMaskText)
        splitSliderMin = if (origPrefix >= 0) minOf(origPrefix + 1, 32) else 1
        val newPrefix = splitNewPrefixText.toIntOrNull()
        if (origPrefix < 0 || newPrefix == null || newPrefix <= origPrefix || newPrefix > 32) {
            splitPreviewText = "/$splitNewPrefixText"
            return
        }
        val subnetCount = 1L shl (newPrefix - origPrefix)
        val usable = if (newPrefix <= 30) (1L shl (32 - newPrefix)) - 2 else if (newPrefix == 31) 2L else 1L
        splitPreviewText = "划分为 $subnetCount 个子网，每个可用 $usable 台"
    }

    fun applySplitFieldError(message: String) {
        when {
            message.startsWith("网络地址") -> splitNetError = message
            message.startsWith("原前缀") -> splitOrigMaskError = message
            message.startsWith("新前缀") -> splitNewPrefixError = message
            message.startsWith("主机数") -> splitHostsError = message
        }
    }

    fun calculateSplit() {
        updateSplitPreview()
        splitNetError = ""
        splitOrigMaskError = ""
        splitNewPrefixError = ""
        splitHostsError = ""
        if (splitNetText.trim().isEmpty() || splitOrigMaskText.trim().isEmpty()) {
            errorText = ""
            return
        }
        if (splitMode == 0) {
            val newPrefix = splitNewPrefixText.toIntOrNull()
            if (newPrefix == null) {
                errorText = ""
                return
            }
            val result = buildFlsmSubnets(splitNetText, splitOrigMaskText, newPrefix)
            if (result.errorText.isNotEmpty()) {
                applySplitFieldError(result.errorText)
                if (splitNetError.isNotEmpty() || splitOrigMaskError.isNotEmpty() ||
                    splitNewPrefixError.isNotEmpty()) {
                    errorText = ""
                } else {
                    errorText = result.errorText
                }
                return
            }
            errorText = ""
            splitSubnets = result.subnets
            splitSummary = result.summaryText
            splitRenderLimit = 64
        } else {
            if (splitHostsText.trim().isEmpty()) {
                errorText = ""
                return
            }
            val result = buildVlsmSubnets(splitNetText, splitOrigMaskText, splitHostsText)
            if (result.errorText.isNotEmpty()) {
                applySplitFieldError(result.errorText)
                if (splitNetError.isNotEmpty() || splitOrigMaskError.isNotEmpty() ||
                    splitHostsError.isNotEmpty()) {
                    errorText = ""
                } else {
                    errorText = result.errorText
                }
                return
            }
            errorText = ""
            splitSubnets = result.subnets
            splitSummary = result.summaryText
            splitRenderLimit = 64
        }
    }

    fun setSplitMode(mode: Int) {
        if (splitMode == mode) {
            return
        }
        Haptics.tick(view)
        splitMode = mode
        calculateSplit()
    }

    fun handleSplitNetChange(text: String) {
        splitNetText = sanitizeIpV4Text(text)
        calculateSplit()
    }

    fun handleSplitOrigMaskChange(text: String) {
        splitOrigMaskText = sanitizeIpV4Text(text)
        clampSplitNewPrefix()
        calculateSplit()
    }

    fun handleSplitNewPrefixChange(text: String) {
        splitNewPrefixText = sanitizeDigitsText(text)
        val parsed = splitNewPrefixText.toIntOrNull()
        if (parsed != null) {
            splitNewPrefixSlider = minOf(maxOf(parsed, splitSliderMin), 32)
        }
        calculateSplit()
    }

    fun handleSplitHostsChange(text: String) {
        splitHostsText = sanitizeHostsText(text)
        calculateSplit()
    }

    LaunchedEffect(Unit) { updateSplitPreview() }

    PanelScaffold(
        title = "子网划分",
        onBack = onBack,
        trailingText = "复制结果",
        onTrailing = {
            if (splitSubnets.isNotEmpty()) {
                copyRowValue(
                    "split_all",
                    splitSubnets.joinToString("\n") { "${it.cidrText}  ${it.rangeText}" },
                    -1f,
                    -1f
                )
            }
        }
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 4.dp, bottom = 12.dp)
                .clip(RoundedCornerShape(20.dp))
                .background(c.inputBg)
                .padding(3.dp),
            horizontalArrangement = Arrangement.spacedBy(2.dp)
        ) {
            SplitModeChip(chipLabel = "等长划分", selected = splitMode == 0) {
                setSplitMode(0)
            }
            SplitModeChip(chipLabel = "按主机数", selected = splitMode == 1) {
                setSplitMode(1)
            }
        }
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(16.dp))
                .background(c.cardBg)
                .border(1.dp, c.cardBorder, RoundedCornerShape(16.dp))
                .padding(12.dp)
        ) {
            SectionLabel(labelText = "网络地址")
            AppTextField(
                value = splitNetText,
                onValueChange = { text -> handleSplitNetChange(text) },
                placeholder = "例如 192.168.1.0",
                isError = splitNetError.isNotEmpty(),
                modifier = Modifier.padding(top = 6.dp)
            )
            InputError(errorText = splitNetError)
            SectionLabel(labelText = "原前缀长度（0-32 或掩码）")
            AppTextField(
                value = splitOrigMaskText,
                onValueChange = { text -> handleSplitOrigMaskChange(text) },
                placeholder = "例如 24 或 255.255.255.0",
                isError = splitOrigMaskError.isNotEmpty(),
                modifier = Modifier.padding(top = 6.dp)
            )
            InputError(errorText = splitOrigMaskError)
            if (splitMode == 0) {
                SectionLabel(labelText = "新前缀长度（需大于原前缀）")
                AppTextField(
                    value = splitNewPrefixText,
                    onValueChange = { text -> handleSplitNewPrefixChange(text) },
                    placeholder = "例如 26",
                    isError = splitNewPrefixError.isNotEmpty(),
                    modifier = Modifier.padding(top = 6.dp)
                )
                InputError(errorText = splitNewPrefixError)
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
                        text = splitPreviewText,
                        fontSize = 14.sp,
                        fontWeight = FontWeight.Bold,
                        color = c.primary,
                        textAlign = TextAlign.End,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                        modifier = Modifier.weight(1f)
                    )
                }
                val sliderMin = minOf(splitSliderMin, 31)
                EffectSlider(
                    value = splitNewPrefixSlider.toFloat(),
                    onValueChange = { value ->
                        val intValue = value.toInt()
                        if (intValue != splitNewPrefixSlider) {
                            Haptics.tick(view)
                        }
                        splitNewPrefixSlider = intValue
                        splitNewPrefixText = intValue.toString()
                        updateSplitPreview()
                        calculateSplit()
                    },
                    valueRange = sliderMin.toFloat()..32f,
                    steps = 32 - sliderMin - 1,
                    modifier = Modifier.padding(top = 2.dp)
                )
            } else {
                SectionLabel(labelText = "各子网主机数（逗号分隔，最多 16 组）")
                AppTextField(
                    value = splitHostsText,
                    onValueChange = { text -> handleSplitHostsChange(text) },
                    placeholder = "例如 100, 50, 20",
                    isError = splitHostsError.isNotEmpty(),
                    modifier = Modifier.padding(top = 6.dp)
                )
                InputError(errorText = splitHostsError)
                Text(
                    text = "按需求从大到小自动规划（VLSM），每组取恰好容纳的最小子网",
                    fontSize = 11.sp,
                    color = c.textSecondary,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 8.dp)
                )
            }
        }
        CalcButtonArea(buttonText = "开始划分", onCalcClick = { calculateSplit() })
        ErrorRowArea(errorText = errorText)
        SplitResultArea(
            subnets = splitSubnets,
            summary = splitSummary,
            renderLimit = splitRenderLimit,
            onShowMore = {
                Haptics.tick(view)
                splitRenderLimit += 64
            },
            onCopySubnet = { subnet ->
                copyRowValue("split_${subnet.subnetIndex}", subnet.cidrText, -1f, -1f)
            }
        )
    }
}

@Composable
private fun RowScope.SplitModeChip(chipLabel: String, selected: Boolean, onClick: () -> Unit) {
    val c = LocalAppColors.current
    Box(
        modifier = Modifier
            .weight(1f)
            .height(34.dp)
            .clip(RoundedCornerShape(17.dp))
            .background(if (selected) c.cardBg else androidx.compose.ui.graphics.Color.Transparent)
            .border(1.dp, if (selected) c.cardBorder else androidx.compose.ui.graphics.Color.Transparent, RoundedCornerShape(17.dp))
            .clickable(onClick = onClick),
        contentAlignment = Alignment.Center
    ) {
        Text(
            text = chipLabel,
            fontSize = 13.sp,
            fontWeight = if (selected) FontWeight.Bold else FontWeight.Medium,
            color = if (selected) c.primary else c.textSecondary
        )
    }
}

@Composable
private fun SplitResultArea(
    subnets: List<SplitSubnetInfo>,
    summary: String,
    renderLimit: Int,
    onShowMore: () -> Unit,
    onCopySubnet: (SplitSubnetInfo) -> Unit
) {
    val c = LocalAppColors.current
    val barPalette = listOf(
        Color(0xFF3D6BFF), Color(0xFF7C5CFF), Color(0xFF0EA5A5),
        Color(0xFFF59E0B), Color(0xFFEF4444)
    )
    val barSoft = listOf(
        Color(0x143D6BFF), Color(0x147C5CFF), Color(0x140EA5A5),
        Color(0x14F59E0B), Color(0x14EF4444)
    )
    fun tagOf(subnet: SplitSubnetInfo): String {
        if (subnet.hostsNeeded > 0) return "供 ${subnet.hostsNeeded} 台"
        if (subnet.cidrText.endsWith("/32")) return "/32 单主机"
        if (subnet.cidrText.endsWith("/31")) return "/31 点对点"
        return "可用 ${subnet.usableCount} 台"
    }
    fun tagIndex(subnet: SplitSubnetInfo, index: Int): Int {
        val tag = tagOf(subnet)
        if (tag.startsWith("/31")) return 3
        if (tag.startsWith("/32")) return 4
        return index % barPalette.size
    }
    if (subnets.isNotEmpty()) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 14.dp)
        ) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(bottom = 6.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text(
                    text = "划分结果",
                    fontSize = 15.sp,
                    fontWeight = FontWeight.Bold,
                    color = c.textPrimary,
                    modifier = Modifier.weight(1f)
                )
                Text(
                    text = "${subnets.size} 个子网",
                    fontSize = 11.sp,
                    fontWeight = FontWeight.Medium,
                    color = c.primary,
                    modifier = Modifier
                        .clip(RoundedCornerShape(9.dp))
                        .background(c.primarySoft)
                        .padding(horizontal = 8.dp, vertical = 3.dp)
                )
            }
            Text(
                text = summary,
                fontSize = 11.sp,
                color = c.textSecondary,
                lineHeight = 17.sp,
                modifier = Modifier.fillMaxWidth()
            )
            subnets.take(renderLimit).forEachIndexed { index, subnet ->
                val tintIdx = tagIndex(subnet, index)
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 7.dp)
                        .clip(RoundedCornerShape(14.dp))
                        .background(c.cardBg)
                        .border(1.dp, c.cardBorder, RoundedCornerShape(14.dp))
                        .clickable { onCopySubnet(subnet) }
                        .padding(10.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Box(
                        modifier = Modifier
                            .width(4.dp)
                            .height(36.dp)
                            .clip(RoundedCornerShape(2.dp))
                            .background(barPalette[index % barPalette.size])
                    )
                    Column(
                        modifier = Modifier
                            .weight(1f)
                            .padding(start = 10.dp)
                    ) {
                        Text(
                            text = subnet.cidrText,
                            fontSize = 15.sp,
                            fontWeight = FontWeight.Bold,
                            color = c.textPrimary,
                            fontFamily = FontFamily.Monospace
                        )
                        Text(
                            text = subnet.rangeText,
                            fontSize = 11.sp,
                            color = c.textSecondary,
                            fontFamily = FontFamily.Monospace,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                            modifier = Modifier.padding(top = 3.dp)
                        )
                    }
                    Text(
                        text = tagOf(subnet),
                        fontSize = 11.sp,
                        fontWeight = FontWeight.Medium,
                        color = barPalette[tintIdx],
                        modifier = Modifier
                            .padding(start = 8.dp)
                            .clip(RoundedCornerShape(8.dp))
                            .background(barSoft[tintIdx])
                            .padding(horizontal = 8.dp, vertical = 4.dp)
                    )
                }
            }
            if (renderLimit < subnets.size) {
                Text(
                    text = "显示更多（剩余 ${subnets.size - renderLimit} 个）",
                    fontSize = 13.sp,
                    color = c.primary,
                    textAlign = TextAlign.Center,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 8.dp)
                        .height(40.dp)
                        .clip(RoundedCornerShape(12.dp))
                        .background(c.inputBg)
                        .clickable { onShowMore() }
                )
            }
            Text(
                text = "点击子网卡可复制 CIDR",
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
