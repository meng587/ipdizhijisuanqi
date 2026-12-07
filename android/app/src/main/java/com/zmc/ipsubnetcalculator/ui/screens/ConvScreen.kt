package com.zmc.ipsubnetcalculator.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.outlined.KeyboardArrowDown
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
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
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.zmc.ipsubnetcalculator.model.parseNumberInBase
import com.zmc.ipsubnetcalculator.model.sanitizeBase32DigitsText
import com.zmc.ipsubnetcalculator.model.sanitizeBase36DigitsText
import com.zmc.ipsubnetcalculator.model.sanitizeHexDigitsText
import com.zmc.ipsubnetcalculator.ui.CopyFeedback
import com.zmc.ipsubnetcalculator.ui.Haptics
import com.zmc.ipsubnetcalculator.ui.IpSubnetRow
import com.zmc.ipsubnetcalculator.ui.components.CalcButtonArea
import com.zmc.ipsubnetcalculator.ui.components.DetailOverlayArea
import com.zmc.ipsubnetcalculator.ui.components.ErrorRowArea
import com.zmc.ipsubnetcalculator.ui.components.InputError
import com.zmc.ipsubnetcalculator.ui.components.PanelScaffold
import com.zmc.ipsubnetcalculator.ui.components.ResultCardArea
import com.zmc.ipsubnetcalculator.ui.components.SectionLabel
import com.zmc.ipsubnetcalculator.ui.components.AppTextField
import com.zmc.ipsubnetcalculator.ui.rememberPerformCopy
import com.zmc.ipsubnetcalculator.ui.theme.LocalAppColors

private val CONV_BASE_LIST = listOf(2, 8, 10, 16, 32, 36)

/** 移植自 HarmonyOS ConvPanel.ets（进制转换） */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ConvScreen(onBack: () -> Unit) {
    val c = LocalAppColors.current
    val view = LocalView.current
    val performCopy = rememberPerformCopy()

    var convInputText by remember { mutableStateOf("255") }
    var convSourceBase by remember { mutableIntStateOf(10) }
    var convMenuVisible by remember { mutableStateOf(false) }
    var convInputError by remember { mutableStateOf("") }
    var errorText by remember { mutableStateOf("") }
    var resultList by remember { mutableStateOf(listOf<IpSubnetRow>()) }
    var showDetail by remember { mutableStateOf(false) }
    var copiedRowId by remember { mutableStateOf("") }

    fun sanitizeConvInput(raw: String): String {
        return if (convSourceBase == 32) {
            sanitizeBase32DigitsText(raw)
        } else if (convSourceBase == 36) {
            sanitizeBase36DigitsText(raw)
        } else {
            sanitizeHexDigitsText(raw)
        }
    }

    fun calculateConv() {
        convInputError = ""
        if (convInputText.trim().isEmpty()) {
            errorText = ""
            return
        }
        val parsedValue = parseNumberInBase(convInputText, convSourceBase)
        if (parsedValue == null) {
            convInputError = "数值与所选 $convSourceBase 进制不匹配"
            errorText = ""
            return
        }
        errorText = ""
        val binaryText = parsedValue.toString(2)
        resultList = listOf(
            IpSubnetRow("bin", "2 进制", binaryText),
            IpSubnetRow("oct", "8 进制", parsedValue.toString(8)),
            IpSubnetRow("dec", "10 进制", parsedValue.toString(10)),
            IpSubnetRow("hex", "16 进制", parsedValue.toString(16).uppercase()),
            IpSubnetRow("base32", "32 进制", parsedValue.toString(32).uppercase()),
            IpSubnetRow("base36", "36 进制", parsedValue.toString(36).uppercase()),
            IpSubnetRow("bitlen", "2 进制位数", binaryText.length.toString())
        )
    }

    LaunchedEffect(Unit) { calculateConv() }

    fun copyRowValue(rowId: String, text: String) {
        val feedback = CopyFeedback()
        feedback.onCopied = { copiedId -> copiedRowId = copiedId }
        performCopy(feedback, rowId, text, -1f, -1f)
    }

    PanelScaffold(title = "进制转换", onBack = onBack) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(16.dp))
                .background(c.cardBg)
                .border(1.dp, c.cardBorder, RoundedCornerShape(16.dp))
                .padding(12.dp)
        ) {
            SectionLabel(labelText = "输入数值")
            AppTextField(
                value = convInputText,
                onValueChange = { text ->
                    convInputText = sanitizeConvInput(text)
                    calculateConv()
                },
                placeholder = "例如 1010、255 或 ff",
                isError = convInputError.isNotEmpty(),
                modifier = Modifier.padding(top = 6.dp)
            )
            InputError(errorText = convInputError)
            SectionLabel(labelText = "选择进制")
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 6.dp)
                    .height(48.dp)
                    .clip(RoundedCornerShape(12.dp))
                    .background(c.inputBg)
                    .clickable {
                        Haptics.tick(view)
                        convMenuVisible = true
                    }
                    .padding(horizontal = 14.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text(
                    text = "$convSourceBase 进制",
                    fontSize = 15.sp,
                    color = c.textPrimary,
                    modifier = Modifier.weight(1f)
                )
                Icon(
                    imageVector = Icons.Outlined.KeyboardArrowDown,
                    contentDescription = null,
                    tint = c.textSecondary,
                    modifier = Modifier.height(18.dp)
                )
            }
        }
        CalcButtonArea(onCalcClick = { calculateConv() })
        ErrorRowArea(errorText = errorText)
        ResultCardArea(
            resultRows = resultList,
            heroVisible = !showDetail,
            copiedRowId = copiedRowId,
            onOpenDetail = {
                Haptics.tick(view)
                showDetail = true
            },
            onCopyRow = { rowId, text, _, _ -> copyRowValue(rowId, text) }
        )
    }

    if (convMenuVisible) {
        ModalBottomSheet(onDismissRequest = { convMenuVisible = false }) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(start = 20.dp, end = 20.dp, bottom = 40.dp)
            ) {
                Text(
                    text = "选择进制",
                    fontSize = 16.sp,
                    fontWeight = FontWeight.Bold,
                    color = c.textPrimary,
                    modifier = Modifier.padding(bottom = 8.dp)
                )
                CONV_BASE_LIST.forEach { base ->
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(top = 6.dp)
                            .height(52.dp)
                            .clip(RoundedCornerShape(12.dp))
                            .background(if (convSourceBase == base) c.primarySoft else androidx.compose.ui.graphics.Color.Transparent)
                            .clickable {
                                Haptics.tick(view)
                                convSourceBase = base
                                convInputText = sanitizeConvInput(convInputText)
                                calculateConv()
                                convMenuVisible = false
                            }
                            .padding(horizontal = 16.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        if (convSourceBase == base) {
                            Text(
                                text = "$base 进制",
                                fontSize = 15.sp,
                                fontWeight = FontWeight.Bold,
                                color = c.primary,
                                modifier = Modifier.weight(1f)
                            )
                            Icon(
                                imageVector = Icons.Filled.Check,
                                contentDescription = null,
                                tint = c.primary,
                                modifier = Modifier.height(16.dp)
                            )
                        } else {
                            Text(
                                text = "$base 进制",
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

    DetailOverlayArea(
        overlayVisible = showDetail,
        resultRows = resultList,
        copiedRowId = copiedRowId,
        onClose = {
            Haptics.tick(view)
            showDetail = false
        },
        onCopyRow = { rowId, text, _, _ -> copyRowValue(rowId, text) }
    )
}
