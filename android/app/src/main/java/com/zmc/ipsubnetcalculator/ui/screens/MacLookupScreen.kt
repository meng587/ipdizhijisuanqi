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
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.ContentCopy
import androidx.compose.material.icons.outlined.HelpOutline
import androidx.compose.material.icons.outlined.QrCodeScanner
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.input.key.KeyEvent
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.input.key.key
import androidx.compose.ui.input.key.onPreviewKeyEvent
import androidx.compose.ui.input.key.type
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.zmc.ipsubnetcalculator.model.MacOuiStore
import com.zmc.ipsubnetcalculator.model.parseMacBytes
import com.zmc.ipsubnetcalculator.ui.CopyFeedback
import com.zmc.ipsubnetcalculator.ui.Haptics
import com.zmc.ipsubnetcalculator.ui.components.ErrorRowArea
import com.zmc.ipsubnetcalculator.ui.components.InputError
import com.zmc.ipsubnetcalculator.ui.components.PanelScaffold
import com.zmc.ipsubnetcalculator.ui.components.SectionLabel
import com.zmc.ipsubnetcalculator.ui.rememberPerformCopy
import com.zmc.ipsubnetcalculator.ui.theme.LocalAppColors

private const val MAC_HEX_CHARS = "0123456789abcdefABCDEF"

/** 移植自 HarmonyOS MacLookupPanel.ets（MAC 厂商查询） */
@Composable
fun MacLookupScreen(onBack: () -> Unit) {
    val c = LocalAppColors.current
    val view = LocalView.current
    val context = LocalContext.current
    val performCopy = rememberPerformCopy()
    val ouiStore = remember { MacOuiStore.getInstance() }
    val focusRequesters = remember { List(6) { FocusRequester() } }

    var macParts by remember { mutableStateOf(List(6) { "" }) }
    var macError by remember { mutableStateOf("") }
    var lookupVendor by remember { mutableStateOf("") }
    var lookupBlockType by remember { mutableStateOf("") }
    var macColon by remember { mutableStateOf("") }
    var macDash by remember { mutableStateOf("") }
    var macDot by remember { mutableStateOf("") }
    var macBare by remember { mutableStateOf("") }
    var localAdminText by remember { mutableStateOf("") }
    var multicastText by remember { mutableStateOf("") }
    var hasLookupResult by remember { mutableStateOf(false) }
    var lookupNotFound by remember { mutableStateOf(false) }
    var dbLoading by remember { mutableStateOf(true) }
    var errorText by remember { mutableStateOf("") }

    fun sanitizeHexPair(raw: String): String {
        val result = StringBuilder()
        var i = 0
        while (i < raw.length && result.length < 2) {
            val ch = raw[i]
            if (MAC_HEX_CHARS.indexOf(ch) >= 0) {
                result.append(ch.uppercaseChar())
            }
            i++
        }
        return result.toString()
    }

    fun getJoinedMacHex(): String {
        return macParts.joinToString("")
    }

    fun isMacComplete(): Boolean {
        return macParts.all { it.length == 2 }
    }

    fun byteToHex(value: Int): String {
        val hex = (value and 0xFF).toString(16).uppercase()
        return if (hex.length < 2) "0$hex" else hex
    }

    fun startLookup(isAuto: Boolean) {
        if (dbLoading) {
            return
        }
        errorText = ""
        if (!isMacComplete()) {
            if (!isAuto) {
                macError = "请补全 6 组十六进制字符（每组 2 位）"
                hasLookupResult = false
                lookupNotFound = false
            }
            return
        }
        macError = ""
        if (!isAuto) {
            Haptics.tick(view)
        }
        val joined = getJoinedMacHex()
        val bytes = parseMacBytes(joined)
        val pairs = bytes.map { byteToHex(it) }
        macColon = "${pairs[0]}:${pairs[1]}:${pairs[2]}:${pairs[3]}:${pairs[4]}:${pairs[5]}"
        macDash = "${pairs[0]}-${pairs[1]}-${pairs[2]}-${pairs[3]}-${pairs[4]}-${pairs[5]}"
        macDot = "${pairs[0]}${pairs[1]}.${pairs[2]}${pairs[3]}.${pairs[4]}${pairs[5]}"
        macBare = pairs.joinToString("")
        val firstByte = bytes[0]
        localAdminText = if ((firstByte and 0x02) != 0) {
            "是（本地管理地址）"
        } else {
            "否（全局唯一，厂商分配）"
        }
        multicastText = if ((firstByte and 0x01) != 0) {
            "是（组播 / 广播地址）"
        } else {
            "否（单播地址）"
        }
        val result = ouiStore.lookup(joined)
        if (result != null) {
            lookupVendor = result.vendor
            lookupBlockType = result.blockType
            hasLookupResult = true
            lookupNotFound = false
        } else {
            lookupVendor = ""
            lookupBlockType = ""
            hasLookupResult = false
            lookupNotFound = true
        }
    }

    fun handleMacPaste(segIdx: Int, value: String) {
        val hexBuilder = StringBuilder()
        for (ch in value) {
            if (MAC_HEX_CHARS.indexOf(ch) >= 0) {
                hexBuilder.append(ch.uppercaseChar())
            }
        }
        if (hexBuilder.isEmpty()) {
            return
        }
        var hex = hexBuilder.toString()
        if (hex.length > 12) {
            hex = hex.substring(0, 12)
        }
        val startIdx = if (hex.length == 12) 0 else segIdx
        val parts = macParts.toMutableList()
        var pos = 0
        var lastFilled = startIdx
        var i = startIdx
        while (i < 6 && pos < hex.length) {
            parts[i] = hex.substring(pos, minOf(pos + 2, hex.length))
            lastFilled = i
            pos += 2
            i++
        }
        macParts = parts
        macError = ""
        if (isMacComplete()) {
            startLookup(true)
        } else if (lastFilled < 5) {
            focusRequesters[lastFilled + 1].requestFocus()
        }
    }

    fun handleMacSegmentChange(segIdx: Int, text: String) {
        var hexCount = 0
        for (ch in text) {
            if (MAC_HEX_CHARS.indexOf(ch) >= 0) {
                hexCount++
            }
        }
        if (hexCount > 2) {
            // 超过 2 位十六进制视为整段粘贴，走 paste 分发逻辑
            handleMacPaste(segIdx, text)
            return
        }
        val sanitized = sanitizeHexPair(text)
        if (sanitized == macParts[segIdx]) {
            return
        }
        val parts = macParts.toMutableList()
        parts[segIdx] = sanitized
        macParts = parts
        macError = ""
        if (sanitized.length == 2) {
            if (segIdx < 5) {
                focusRequesters[segIdx + 1].requestFocus()
            }
            if (isMacComplete()) {
                startLookup(true)
            }
        }
    }

    fun copyText(rowId: String, text: String) {
        if (text.isEmpty()) {
            return
        }
        val feedback = CopyFeedback()
        performCopy(feedback, rowId, text, -1f, -1f)
    }

    LaunchedEffect(Unit) {
        if (ouiStore.isLoaded()) {
            dbLoading = false
        } else {
            try {
                val ok = ouiStore.ensureLoaded(context)
                dbLoading = false
                if (!ok) {
                    errorText = "OUI 数据库加载异常"
                }
            } catch (e: Exception) {
                dbLoading = false
                errorText = "OUI 数据库加载异常"
            }
        }
    }

    PanelScaffold(title = "MAC 厂商查询", onBack = onBack) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(16.dp))
                .background(c.cardBg)
                .border(1.dp, c.cardBorder, RoundedCornerShape(16.dp))
                .padding(12.dp)
        ) {
            SectionLabel(labelText = "MAC 地址")
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 6.dp),
                horizontalArrangement = Arrangement.spacedBy(4.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                for (segIdx in 0..5) {
                    MacSegmentField(
                        value = macParts[segIdx],
                        onValueChange = { text -> handleMacSegmentChange(segIdx, text) },
                        onBackspaceOnEmpty = { event: KeyEvent ->
                            if (event.type == KeyEventType.KeyDown &&
                                event.key == Key.Backspace &&
                                segIdx > 0 &&
                                macParts[segIdx].isEmpty()
                            ) {
                                focusRequesters[segIdx - 1].requestFocus()
                                true
                            } else {
                                false
                            }
                        },
                        focusRequester = focusRequesters[segIdx],
                        modifier = Modifier.weight(1f)
                    )
                    if (segIdx < 5) {
                        Text(
                            text = ":",
                            fontSize = 14.sp,
                            fontWeight = FontWeight.Bold,
                            color = c.textSecondary
                        )
                    }
                }
            }
            Text(
                text = "粘贴完整 MAC 地址可自动填入全部分组",
                fontSize = 11.sp,
                color = c.textSecondary,
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 6.dp)
            )
            InputError(errorText = macError)
        }
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 14.dp)
                .height(48.dp)
                .clip(RoundedCornerShape(24.dp))
                .background(Brush.linearGradient(listOf(c.gradientStart, c.gradientEnd)))
                .clickable(enabled = !dbLoading) { startLookup(false) },
            contentAlignment = Alignment.Center
        ) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                if (dbLoading) {
                    CircularProgressIndicator(
                        modifier = Modifier.size(18.dp),
                        color = Color.White,
                        strokeWidth = 2.dp
                    )
                }
                Text(
                    text = if (dbLoading) "数据库加载中…" else "查 询",
                    fontSize = 16.sp,
                    fontWeight = FontWeight.Medium,
                    color = Color.White
                )
            }
        }
        ErrorRowArea(errorText = errorText)

        if (hasLookupResult) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 12.dp)
                    .clip(RoundedCornerShape(16.dp))
                    .background(c.cardBg)
                    .border(1.dp, c.cardBorder, RoundedCornerShape(16.dp))
                    .padding(12.dp),
                horizontalAlignment = Alignment.Start
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Icon(
                        imageVector = Icons.Outlined.QrCodeScanner,
                        contentDescription = null,
                        tint = c.primary,
                        modifier = Modifier.size(22.dp)
                    )
                    Text(
                        text = "厂商信息",
                        fontSize = 14.sp,
                        fontWeight = FontWeight.Bold,
                        color = c.textPrimary,
                        modifier = Modifier.padding(start = 6.dp)
                    )
                    Spacer(modifier = Modifier.weight(1f))
                    Text(
                        text = lookupBlockType,
                        fontSize = 11.sp,
                        color = c.primary,
                        modifier = Modifier
                            .clip(RoundedCornerShape(8.dp))
                            .background(c.inputBg)
                            .padding(start = 8.dp, end = 8.dp, top = 3.dp, bottom = 3.dp)
                    )
                }
                Text(
                    text = lookupVendor,
                    fontSize = 16.sp,
                    fontWeight = FontWeight.Bold,
                    color = c.textPrimary,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 10.dp)
                        .clip(RoundedCornerShape(10.dp))
                        .background(c.inputBg)
                        .clickable { copyText("mac_vendor", lookupVendor) }
                        .padding(10.dp)
                )
                SectionLabel(labelText = "常用格式（点击复制）")
                CopyRowArea(rowLabel = "冒号格式", rowValue = macColon, onCopy = { copyText("mac_colon", macColon) })
                CopyRowArea(rowLabel = "连字符格式", rowValue = macDash, onCopy = { copyText("mac_dash", macDash) })
                CopyRowArea(rowLabel = "点分格式", rowValue = macDot, onCopy = { copyText("mac_dot", macDot) })
                CopyRowArea(rowLabel = "裸十六进制", rowValue = macBare, onCopy = { copyText("mac_bare", macBare) })
                SectionLabel(labelText = "地址属性")
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 8.dp)
                ) {
                    Text(
                        text = "本地管理位",
                        fontSize = 12.sp,
                        color = c.textSecondary,
                        modifier = Modifier.width(88.dp)
                    )
                    Text(
                        text = localAdminText,
                        fontSize = 13.sp,
                        color = c.textPrimary,
                        modifier = Modifier.weight(1f)
                    )
                }
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 6.dp)
                ) {
                    Text(
                        text = "多播标识位",
                        fontSize = 12.sp,
                        color = c.textSecondary,
                        modifier = Modifier.width(88.dp)
                    )
                    Text(
                        text = multicastText,
                        fontSize = 13.sp,
                        color = c.textPrimary,
                        modifier = Modifier.weight(1f)
                    )
                }
            }
        }

        if (lookupNotFound) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 12.dp)
                    .clip(RoundedCornerShape(16.dp))
                    .background(c.cardBg)
                    .border(1.dp, c.cardBorder, RoundedCornerShape(16.dp))
                    .padding(12.dp),
                horizontalAlignment = Alignment.Start
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    Icon(
                        imageVector = Icons.Outlined.HelpOutline,
                        contentDescription = null,
                        tint = c.textSecondary,
                        modifier = Modifier.size(18.dp)
                    )
                    Text(
                        text = "未在 OUI 数据库中找到该前缀的厂商信息，可能为本地管理地址或未登记前缀",
                        fontSize = 13.sp,
                        color = c.textSecondary,
                        modifier = Modifier.weight(1f)
                    )
                }
                SectionLabel(labelText = "常用格式（点击复制）")
                CopyRowArea(rowLabel = "冒号格式", rowValue = macColon, onCopy = { copyText("mac_colon", macColon) })
                CopyRowArea(rowLabel = "连字符格式", rowValue = macDash, onCopy = { copyText("mac_dash", macDash) })
                CopyRowArea(rowLabel = "点分格式", rowValue = macDot, onCopy = { copyText("mac_dot", macDot) })
                CopyRowArea(rowLabel = "裸十六进制", rowValue = macBare, onCopy = { copyText("mac_bare", macBare) })
                SectionLabel(labelText = "地址属性")
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 8.dp)
                ) {
                    Text(
                        text = "本地管理位",
                        fontSize = 12.sp,
                        color = c.textSecondary,
                        modifier = Modifier.width(88.dp)
                    )
                    Text(
                        text = localAdminText,
                        fontSize = 13.sp,
                        color = c.textPrimary,
                        modifier = Modifier.weight(1f)
                    )
                }
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 6.dp)
                ) {
                    Text(
                        text = "多播标识位",
                        fontSize = 12.sp,
                        color = c.textSecondary,
                        modifier = Modifier.width(88.dp)
                    )
                    Text(
                        text = multicastText,
                        fontSize = 13.sp,
                        color = c.textPrimary,
                        modifier = Modifier.weight(1f)
                    )
                }
            }
        }
    }
}

/** MAC 地址分段输入框：高 46、等宽字体、居中、2 位十六进制 */
@Composable
private fun MacSegmentField(
    value: String,
    onValueChange: (String) -> Unit,
    onBackspaceOnEmpty: (KeyEvent) -> Boolean,
    focusRequester: FocusRequester,
    modifier: Modifier = Modifier
) {
    val c = LocalAppColors.current
    BasicTextField(
        value = value,
        onValueChange = onValueChange,
        singleLine = true,
        textStyle = TextStyle(
            fontSize = 16.sp,
            fontWeight = FontWeight.Medium,
            fontFamily = FontFamily.Monospace,
            color = c.textPrimary,
            textAlign = TextAlign.Center
        ),
        cursorBrush = SolidColor(c.primary),
        modifier = modifier
            .focusRequester(focusRequester)
            .onPreviewKeyEvent(onBackspaceOnEmpty)
            .height(46.dp)
            .clip(RoundedCornerShape(10.dp))
            .background(c.inputBg),
        decorationBox = { innerTextField ->
            Box(
                modifier = Modifier.fillMaxWidth(),
                contentAlignment = Alignment.Center
            ) {
                innerTextField()
            }
        }
    )
}

/** 移植自 MacLookupPanel 的 CopyRowArea：标签 + 等宽值 + 复制图标 */
@Composable
private fun CopyRowArea(rowLabel: String, rowValue: String, onCopy: () -> Unit) {
    val c = LocalAppColors.current
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(top = 6.dp)
            .height(36.dp)
            .clip(RoundedCornerShape(10.dp))
            .background(c.inputBg)
            .padding(start = 10.dp, end = 10.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Text(
            text = rowLabel,
            fontSize = 12.sp,
            color = c.textSecondary,
            modifier = Modifier.width(72.dp)
        )
        Text(
            text = rowValue,
            fontSize = 13.sp,
            fontFamily = FontFamily.Monospace,
            color = c.textPrimary,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.weight(1f)
        )
        Icon(
            imageVector = Icons.Outlined.ContentCopy,
            contentDescription = null,
            tint = c.textSecondary,
            modifier = Modifier
                .size(15.dp)
                .clickable { onCopy() }
        )
    }
}
