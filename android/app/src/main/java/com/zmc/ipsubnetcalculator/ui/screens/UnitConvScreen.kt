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
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.outlined.KeyboardArrowDown
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.TextField
import androidx.compose.material3.TextFieldDefaults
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
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.zmc.ipsubnetcalculator.model.RATE_UNIT_LIST
import com.zmc.ipsubnetcalculator.model.STORAGE_UNIT_LIST
import com.zmc.ipsubnetcalculator.model.base64OfText
import com.zmc.ipsubnetcalculator.model.bytesToDecimalList
import com.zmc.ipsubnetcalculator.model.bytesToHexPairs
import com.zmc.ipsubnetcalculator.model.codePointsText
import com.zmc.ipsubnetcalculator.model.formatConvNumber
import com.zmc.ipsubnetcalculator.model.parseDecimalValue
import com.zmc.ipsubnetcalculator.model.sanitizeDecimalText
import com.zmc.ipsubnetcalculator.model.urlEncodedOf
import com.zmc.ipsubnetcalculator.model.utf8BytesOf
import com.zmc.ipsubnetcalculator.ui.CopyFeedback
import com.zmc.ipsubnetcalculator.ui.Haptics
import com.zmc.ipsubnetcalculator.ui.IpSubnetRow
import com.zmc.ipsubnetcalculator.ui.components.AppTextField
import com.zmc.ipsubnetcalculator.ui.components.CalcButtonArea
import com.zmc.ipsubnetcalculator.ui.components.DetailOverlayArea
import com.zmc.ipsubnetcalculator.ui.components.ErrorRowArea
import com.zmc.ipsubnetcalculator.ui.components.InputError
import com.zmc.ipsubnetcalculator.ui.components.PanelScaffold
import com.zmc.ipsubnetcalculator.ui.components.ResultCardArea
import com.zmc.ipsubnetcalculator.ui.components.SectionLabel
import com.zmc.ipsubnetcalculator.ui.rememberPerformCopy
import com.zmc.ipsubnetcalculator.ui.theme.LocalAppColors

/** 移植自 HarmonyOS UnitConvPanel.ets（数值转换） */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun UnitConvScreen(onBack: () -> Unit) {
    val c = LocalAppColors.current
    val view = LocalView.current
    val performCopy = rememberPerformCopy()

    var subMode by remember { mutableIntStateOf(0) }
    var storageValueText by remember { mutableStateOf("1") }
    var storageUnitIndex by remember { mutableIntStateOf(6) }
    var rateValueText by remember { mutableStateOf("100") }
    var rateUnitIndex by remember { mutableIntStateOf(2) }
    var encodeText by remember { mutableStateOf("Hello 网络") }
    var unitSheetVisible by remember { mutableStateOf(false) }
    var inputError by remember { mutableStateOf("") }
    var errorText by remember { mutableStateOf("") }
    var resultList by remember { mutableStateOf(listOf<IpSubnetRow>()) }
    var showDetail by remember { mutableStateOf(false) }
    var copiedRowId by remember { mutableStateOf("") }

    fun getSubModeLabel(mode: Int): String {
        return when (mode) {
            0 -> "数据容量"
            1 -> "带宽速率"
            else -> "文本编码"
        }
    }

    fun getSubModeDesc(mode: Int): String {
        return when (mode) {
            0 -> "bit / B / KB 与 KiB 系列互转（1000 与 1024 双进制）"
            1 -> "bps / Kbps / Mbps / Gbps / Tbps 与字节速率换算"
            else -> "文本转 Hex / 十进制 / Unicode / Base64 / URL 编码"
        }
    }

    fun calculateStorage() {
        inputError = ""
        if (storageValueText.trim().isEmpty()) {
            resultList = emptyList()
            errorText = ""
            return
        }
        val value = parseDecimalValue(storageValueText)
        if (value == null) {
            inputError = "请输入有效数值"
            resultList = emptyList()
            return
        }
        val sourceUnit = STORAGE_UNIT_LIST[storageUnitIndex]
        val totalBits = value * sourceUnit.bitsPerUnit
        resultList = STORAGE_UNIT_LIST.map { unit ->
            IpSubnetRow(
                rowId = "store_${unit.unitId}",
                rowLabel = unit.unitLabel,
                rowValue = formatConvNumber(totalBits / unit.bitsPerUnit)
            )
        }
        errorText = ""
    }

    fun calculateRate() {
        inputError = ""
        if (rateValueText.trim().isEmpty()) {
            resultList = emptyList()
            errorText = ""
            return
        }
        val value = parseDecimalValue(rateValueText)
        if (value == null) {
            inputError = "请输入有效数值"
            resultList = emptyList()
            return
        }
        val sourceUnit = RATE_UNIT_LIST[rateUnitIndex]
        val bitsPerSec = value * sourceUnit.bitsPerUnit
        resultList = listOf(
            IpSubnetRow("rate_mbps", "Mbps", formatConvNumber(bitsPerSec / 1000000)),
            IpSubnetRow("rate_bps", "bps", formatConvNumber(bitsPerSec)),
            IpSubnetRow("rate_kbps", "Kbps", formatConvNumber(bitsPerSec / 1000)),
            IpSubnetRow("rate_gbps", "Gbps", formatConvNumber(bitsPerSec / 1000000000)),
            IpSubnetRow("rate_tbps", "Tbps", formatConvNumber(bitsPerSec / 1000000000000)),
            IpSubnetRow("rate_byteps", "B/s", formatConvNumber(bitsPerSec / 8)),
            IpSubnetRow("rate_kbyteps", "KB/s", formatConvNumber(bitsPerSec / 8192)),
            IpSubnetRow("rate_mbyteps", "MB/s", formatConvNumber(bitsPerSec / 8388608)),
            IpSubnetRow("rate_gbyteps", "GB/s", formatConvNumber(bitsPerSec / 8589934592))
        )
        errorText = ""
    }

    fun calculateEncode() {
        val text = encodeText
        if (text.isEmpty()) {
            resultList = emptyList()
            errorText = ""
            return
        }
        val bytes = utf8BytesOf(text)
        resultList = listOf(
            IpSubnetRow("enc_hex", "UTF-8 Hex", bytesToHexPairs(bytes)),
            IpSubnetRow("enc_bytes", "UTF-8 字节数", bytes.size.toString()),
            IpSubnetRow("enc_chars", "字符数", text.length.toString()),
            IpSubnetRow("enc_dec", "UTF-8 十进制", bytesToDecimalList(bytes)),
            IpSubnetRow("enc_unicode", "Unicode 码点", codePointsText(text)),
            IpSubnetRow("enc_base64", "Base64 编码", base64OfText(text)),
            IpSubnetRow("enc_url", "URL 编码", urlEncodedOf(text))
        )
        errorText = ""
    }

    fun recalculate() {
        if (subMode == 0) {
            calculateStorage()
        } else if (subMode == 1) {
            calculateRate()
        } else {
            calculateEncode()
        }
    }

    fun copyRowValue(rowId: String, text: String, tapX: Float, tapY: Float) {
        val feedback = CopyFeedback()
        feedback.onCopied = { copiedId -> copiedRowId = copiedId }
        performCopy(feedback, rowId, text, tapX, tapY)
    }

    LaunchedEffect(Unit) { recalculate() }

    PanelScaffold(title = "数值转换", onBack = onBack) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally)
        ) {
            listOf(0, 1, 2).forEach { mode ->
                Box(
                    modifier = Modifier
                        .height(36.dp)
                        .clip(RoundedCornerShape(18.dp))
                        .background(if (subMode == mode) c.primary else c.inputBg)
                        .clickable {
                            if (subMode != mode) {
                                Haptics.tick(view)
                                subMode = mode
                                recalculate()
                            }
                        }
                        .padding(start = 14.dp, end = 14.dp),
                    contentAlignment = Alignment.Center
                ) {
                    Text(
                        text = getSubModeLabel(mode),
                        fontSize = 13.sp,
                        fontWeight = if (subMode == mode) FontWeight.Bold else FontWeight.Normal,
                        color = if (subMode == mode) Color.White else c.textSecondary
                    )
                }
            }
        }
        Text(
            text = getSubModeDesc(subMode),
            fontSize = 11.sp,
            color = c.textSecondary,
            textAlign = TextAlign.Center,
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 8.dp)
        )

        if (subMode == 0 || subMode == 1) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 12.dp)
                    .clip(RoundedCornerShape(16.dp))
                    .background(c.cardBg)
                    .border(1.dp, c.cardBorder, RoundedCornerShape(16.dp))
                    .padding(12.dp)
            ) {
                SectionLabel(labelText = "输入数值")
                AppTextField(
                    value = if (subMode == 0) storageValueText else rateValueText,
                    onValueChange = { text ->
                        if (subMode == 0) {
                            storageValueText = sanitizeDecimalText(text)
                        } else {
                            rateValueText = sanitizeDecimalText(text)
                        }
                        recalculate()
                    },
                    placeholder = "例如 1.5 或 1024",
                    isError = inputError.isNotEmpty(),
                    modifier = Modifier.padding(top = 6.dp)
                )
                InputError(errorText = inputError)
                SectionLabel(labelText = "选择单位")
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 6.dp)
                        .height(48.dp)
                        .clip(RoundedCornerShape(12.dp))
                        .background(c.inputBg)
                        .clickable {
                            Haptics.tick(view)
                            unitSheetVisible = true
                        }
                        .padding(horizontal = 14.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(
                        text = if (subMode == 0) {
                            STORAGE_UNIT_LIST[storageUnitIndex].unitLabel
                        } else {
                            RATE_UNIT_LIST[rateUnitIndex].unitLabel
                        },
                        fontSize = 15.sp,
                        color = c.textPrimary,
                        modifier = Modifier.weight(1f)
                    )
                    Icon(
                        imageVector = Icons.Outlined.KeyboardArrowDown,
                        contentDescription = null,
                        tint = c.textSecondary,
                        modifier = Modifier.size(16.dp)
                    )
                }
            }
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
                SectionLabel(labelText = "输入文本")
                EncodeTextArea(
                    value = encodeText,
                    onValueChange = { text ->
                        encodeText = text
                        recalculate()
                    },
                    placeholder = "输入任意文本，如 Hello 或 你好",
                    modifier = Modifier.padding(top = 6.dp)
                )
            }
        }

        CalcButtonArea(onCalcClick = { recalculate() })
        ErrorRowArea(errorText = errorText)
        ResultCardArea(
            resultRows = resultList,
            heroVisible = !showDetail,
            copiedRowId = copiedRowId,
            onOpenDetail = {
                Haptics.tick(view)
                showDetail = true
            },
            onCopyRow = { rowId, text, tapX, tapY -> copyRowValue(rowId, text, tapX, tapY) }
        )
    }

    if (unitSheetVisible) {
        ModalBottomSheet(onDismissRequest = { unitSheetVisible = false }) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(start = 20.dp, end = 20.dp, bottom = 40.dp)
            ) {
                Text(
                    text = "选择单位",
                    fontSize = 16.sp,
                    fontWeight = FontWeight.Bold,
                    color = c.textPrimary,
                    modifier = Modifier.padding(bottom = 8.dp)
                )
                val unitList = if (subMode == 0) STORAGE_UNIT_LIST else RATE_UNIT_LIST
                val selectedIndex = if (subMode == 0) storageUnitIndex else rateUnitIndex
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .verticalScroll(rememberScrollState())
                ) {
                    unitList.forEachIndexed { index, unit ->
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(top = 6.dp)
                                .height(52.dp)
                                .clip(RoundedCornerShape(12.dp))
                                .background(if (selectedIndex == index) c.primarySoft else Color.Transparent)
                                .clickable {
                                    Haptics.tick(view)
                                    if (subMode == 0) {
                                        storageUnitIndex = index
                                    } else {
                                        rateUnitIndex = index
                                    }
                                    unitSheetVisible = false
                                    recalculate()
                                }
                                .padding(horizontal = 16.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            if (selectedIndex == index) {
                                Text(
                                    text = unit.unitLabel,
                                    fontSize = 15.sp,
                                    fontWeight = FontWeight.Bold,
                                    color = c.primary,
                                    modifier = Modifier.weight(1f)
                                )
                                Icon(
                                    imageVector = Icons.Filled.Check,
                                    contentDescription = null,
                                    tint = c.primary,
                                    modifier = Modifier.size(16.dp)
                                )
                            } else {
                                Text(
                                    text = unit.unitLabel,
                                    fontSize = 15.sp,
                                    color = c.textPrimary,
                                    modifier = Modifier.weight(1f)
                                )
                            }
                        }
                    }
                    Spacer(modifier = Modifier.height(8.dp))
                }
            }
        }
    }

    DetailOverlayArea(
        overlayVisible = showDetail,
        resultRows = resultList,
        copiedRowId = copiedRowId,
        onClose = {
            Haptics.tick(view)
            showDetail = false
        },
        onCopyRow = { rowId, text, tapX, tapY -> copyRowValue(rowId, text, tapX, tapY) }
    )
}

/** 移植自 UnitConvPanel 的 TextArea（文本编码输入）：高 88、圆角 12、输入底色 */
@Composable
private fun EncodeTextArea(
    value: String,
    onValueChange: (String) -> Unit,
    placeholder: String,
    modifier: Modifier = Modifier
) {
    val c = LocalAppColors.current
    TextField(
        value = value,
        onValueChange = onValueChange,
        modifier = modifier
            .fillMaxWidth()
            .height(88.dp),
        placeholder = {
            Text(text = placeholder, fontSize = 15.sp, color = c.textSecondary)
        },
        textStyle = TextStyle(fontSize = 15.sp, color = c.textPrimary),
        shape = RoundedCornerShape(12.dp),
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
