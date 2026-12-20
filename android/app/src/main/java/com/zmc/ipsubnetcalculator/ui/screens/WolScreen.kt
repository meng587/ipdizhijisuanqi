package com.zmc.ipsubnetcalculator.ui.screens

import android.widget.Toast
import androidx.compose.animation.core.Animatable
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.Power
import androidx.compose.material.icons.outlined.Computer
import androidx.compose.material3.CircularProgressIndicator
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
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.zmc.ipsubnetcalculator.model.WakeOnLan
import com.zmc.ipsubnetcalculator.model.WolDevice
import com.zmc.ipsubnetcalculator.model.WolDeviceStore
import com.zmc.ipsubnetcalculator.model.parseMacBytes
import com.zmc.ipsubnetcalculator.model.sanitizeDigitsText
import com.zmc.ipsubnetcalculator.model.sanitizeIpV4Text
import com.zmc.ipsubnetcalculator.model.validateCompleteIp
import com.zmc.ipsubnetcalculator.model.validateIpInput
import com.zmc.ipsubnetcalculator.model.validatePortInput
import com.zmc.ipsubnetcalculator.ui.Haptics
import com.zmc.ipsubnetcalculator.ui.components.AppTextField
import com.zmc.ipsubnetcalculator.ui.components.InputError
import com.zmc.ipsubnetcalculator.ui.components.PanelScaffold
import com.zmc.ipsubnetcalculator.ui.theme.LocalAppColors
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlin.math.roundToInt

/** 移植自 HarmonyOS WoLPanel.ets（WoL 唤醒） */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun WolScreen(onBack: () -> Unit, initialHost: String = "") {
    val c = LocalAppColors.current
    val view = LocalView.current
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    var wolMacParts by remember { mutableStateOf(List(6) { "" }) }
    var wolMacError by remember { mutableStateOf("") }
    var wolHostText by remember { mutableStateOf(initialHost.ifBlank { "255.255.255.255" }) }
    var wolHostError by remember { mutableStateOf("") }
    var wolPortText by remember { mutableStateOf("9") }
    var wolPortError by remember { mutableStateOf("") }
    var wolSending by remember { mutableStateOf(false) }
    var wolLogLines by remember { mutableStateOf(listOf<String>()) }
    var wolLastHost by remember { mutableStateOf("") }
    var wolNameText by remember { mutableStateOf("") }
    var wolDevices by remember { mutableStateOf(listOf<WolDevice>()) }
    var wolAddVisible by remember { mutableStateOf(false) }
    var wolEditingIndex by remember { mutableIntStateOf(-1) }
    var revealedDeviceIndex by remember { mutableIntStateOf(-1) }
    val macFocusRequesters = remember { List(6) { FocusRequester() } }

    fun sanitizeWolHexPair(raw: String): String {
        var result = ""
        for (i in 0 until raw.length) {
            if (result.length >= 2) {
                break
            }
            val ch = raw[i]
            if ("0123456789abcdefABCDEF".indexOf(ch) >= 0) {
                result += ch.uppercaseChar()
            }
        }
        return result
    }

    fun getJoinedWolMacHex(): String {
        var joined = ""
        for (i in wolMacParts.indices) {
            joined += wolMacParts[i]
        }
        return joined
    }

    fun getWolMacColonText(): String {
        return "${wolMacParts[0]}:${wolMacParts[1]}:${wolMacParts[2]}:${wolMacParts[3]}:${wolMacParts[4]}:${wolMacParts[5]}"
    }

    fun extractWolMacHex(raw: String): String {
        var hex = ""
        for (i in 0 until raw.length) {
            val ch = raw[i]
            if ("0123456789abcdefABCDEF".indexOf(ch) >= 0) {
                hex += ch.uppercaseChar()
            }
        }
        return hex
    }

    fun isWolMacComplete(): Boolean {
        for (i in wolMacParts.indices) {
            if (wolMacParts[i].length != 2) {
                return false
            }
        }
        return true
    }

    fun setWolMacPartsFromText(text: String) {
        val hex = extractWolMacHex(text).take(12)
        val parts = MutableList(6) { "" }
        for (i in 0 until 6) {
            parts[i] = hex.substring(i * 2, minOf(i * 2 + 2, hex.length))
        }
        wolMacParts = parts
    }

    fun focusWolMacSegment(segIdx: Int) {
        try {
            macFocusRequesters[segIdx].requestFocus()
        } catch (error: Exception) {
        }
    }

    fun handleWolMacPaste(segIdx: Int, value: String) {
        var hex = extractWolMacHex(value)
        if (hex.isEmpty()) {
            return
        }
        if (hex.length > 12) {
            hex = hex.take(12)
        }
        val parts = wolMacParts.toMutableList()
        val startIdx = if (hex.length == 12) 0 else segIdx
        var pos = 0
        var lastFilled = startIdx
        var i = startIdx
        while (i < 6 && pos < hex.length) {
            parts[i] = hex.substring(pos, minOf(pos + 2, hex.length))
            lastFilled = i
            pos += 2
            i++
        }
        wolMacParts = parts
        wolMacError = ""
        if (lastFilled < 5) {
            focusWolMacSegment(lastFilled + 1)
        }
    }

    fun handleWolMacSegmentChange(segIdx: Int, text: String) {
        val hex = extractWolMacHex(text)
        if (hex.length > 2) {
            handleWolMacPaste(segIdx, text)
            return
        }
        val sanitized = sanitizeWolHexPair(text)
        if (sanitized == wolMacParts[segIdx]) {
            return
        }
        wolMacParts = wolMacParts.toMutableList().also { it[segIdx] = sanitized }
        wolMacError = ""
        if (sanitized.length == 2 && segIdx < 5) {
            focusWolMacSegment(segIdx + 1)
        }
    }

    fun handleWolHostChange(text: String) {
        val cleaned = sanitizeIpV4Text(text)
        wolHostText = cleaned
        wolHostError = validateIpInput(cleaned)
    }

    fun handleWolPortChange(text: String) {
        wolPortText = sanitizeDigitsText(text)
        wolPortError = validatePortInput(wolPortText)
    }

    fun wakeWolDevice(index: Int) {
        if (wolSending) {
            return
        }
        if (index < 0 || index >= wolDevices.size) {
            return
        }
        val device = wolDevices[index]
        val macBytes = parseMacBytes(device.mac)
        scope.launch {
            wolSending = true
            wolLastHost = device.host
            val logLines = mutableListOf("正在唤醒 ${device.name}（${device.mac}）…")
            wolLogLines = logLines.toList()
            var okCount = 0
            val totalAttempts = 3
            for (i in 0 until totalAttempts) {
                try {
                    WakeOnLan.sendMagicPacket(macBytes, device.host, device.port)
                    okCount++
                    logLines.add("第 ${i + 1}/$totalAttempts 个唤醒包已发送")
                } catch (error: Exception) {
                    logLines.add("第 ${i + 1}/$totalAttempts 个发送失败：${error.message ?: ""}")
                }
                wolLogLines = logLines.toList()
                if (i < totalAttempts - 1) {
                    delay(200)
                }
            }
            if (okCount > 0) {
                Haptics.success(view)
                logLines.add("已向 ${device.host}:${device.port} 发送 $okCount 个唤醒包")
            } else {
                logLines.add("发送失败，请检查网络连接")
            }
            wolLogLines = logLines.toList()
            wolSending = false
        }
    }

    fun saveWolDevice() {
        if (!isWolMacComplete()) {
            wolMacError = "请补全 6 组十六进制字符（每组 2 位）"
            return
        }
        wolMacError = ""
        val mac = getWolMacColonText()
        val host = wolHostText.trim()
        val hostError = validateCompleteIp(host)
        if (hostError.isNotEmpty()) {
            wolHostError = hostError
            return
        }
        val port = wolPortText.toIntOrNull()
        if (port == null || port < 1 || port > 65535) {
            wolPortError = "端口范围 1-65535"
            return
        }
        var name = wolNameText.trim()
        if (name.isEmpty()) {
            name = "设备 $mac"
        }
        if (name.length > 20) {
            name = name.take(20)
        }
        val newDevice = WolDevice(name, mac, host, port)
        val newList = wolDevices.toMutableList()
        if (wolEditingIndex >= 0 && wolEditingIndex < newList.size) {
            newList[wolEditingIndex] = newDevice
        } else {
            var replaced = false
            val newMacHex = getJoinedWolMacHex()
            for (i in newList.indices) {
                if (extractWolMacHex(newList[i].mac) == newMacHex) {
                    newList[i] = newDevice
                    replaced = true
                    break
                }
            }
            if (!replaced) {
                newList.add(0, newDevice)
            }
        }
        while (newList.size > 20) {
            newList.removeAt(newList.size - 1)
        }
        scope.launch {
            try {
                WolDeviceStore.saveDevices(context, newList)
                wolDevices = newList
                wolAddVisible = false
                Haptics.success(view)
                Toast.makeText(context, "已保存", Toast.LENGTH_SHORT).show()
            } catch (error: Exception) {
                Toast.makeText(context, "保存失败", Toast.LENGTH_SHORT).show()
            }
        }
    }

    fun openAddWolDevice() {
        Haptics.tick(view)
        wolEditingIndex = -1
        wolNameText = ""
        wolMacParts = List(6) { "" }
        wolMacError = ""
        wolHostText = "255.255.255.255"
        wolHostError = ""
        wolPortText = "9"
        wolPortError = ""
        wolAddVisible = true
    }

    fun openEditWolDevice(index: Int) {
        Haptics.tick(view)
        val device = wolDevices[index]
        wolEditingIndex = index
        wolNameText = device.name
        setWolMacPartsFromText(device.mac)
        wolMacError = ""
        wolHostText = device.host
        wolHostError = ""
        wolPortText = "${device.port}"
        wolPortError = ""
        wolAddVisible = true
    }

    fun deleteWolDevice(index: Int) {
        Haptics.tick(view)
        val newList = wolDevices.toMutableList()
        newList.removeAt(index)
        scope.launch {
            try {
                WolDeviceStore.saveDevices(context, newList)
                wolDevices = newList
            } catch (error: Exception) {
                Toast.makeText(context, "删除失败", Toast.LENGTH_SHORT).show()
            }
        }
    }

    LaunchedEffect(Unit) {
        try {
            wolDevices = WolDeviceStore.loadDevices(context)
        } catch (error: Exception) {
        }
    }

    PanelScaffold(title = "WoL 唤醒", onBack = onBack) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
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
                    text = "已保存设备",
                    fontSize = 12.sp,
                    fontWeight = FontWeight.Bold,
                    color = c.textSecondary
                )
                Spacer(modifier = Modifier.weight(1f))
                Row(
                    modifier = Modifier
                        .height(30.dp)
                        .clip(RoundedCornerShape(15.dp))
                        .background(c.inputBg)
                        .clickable { openAddWolDevice() }
                        .padding(horizontal = 12.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(4.dp)
                ) {
                    Icon(
                        imageVector = Icons.Filled.Add,
                        contentDescription = null,
                        tint = c.primary,
                        modifier = Modifier.size(12.dp)
                    )
                    Text(
                        text = "添加设备",
                        fontSize = 12.sp,
                        fontWeight = FontWeight.Bold,
                        color = c.primary
                    )
                }
            }
            if (wolDevices.isEmpty()) {
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 10.dp)
                        .clip(RoundedCornerShape(16.dp))
                        .background(c.inputBg)
                        .padding(top = 28.dp, bottom = 28.dp, start = 20.dp, end = 20.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    Icon(
                        imageVector = Icons.Outlined.Computer,
                        contentDescription = null,
                        tint = c.textSecondary,
                        modifier = Modifier.size(30.dp)
                    )
                    Text(
                        text = "还没有唤醒设备",
                        fontSize = 14.sp,
                        fontWeight = FontWeight.Bold,
                        color = c.textPrimary
                    )
                    Text(
                        text = "先添加设备（名称 + MAC 地址），保存后点击唤醒按钮即可一键唤醒",
                        fontSize = 12.sp,
                        color = c.textSecondary,
                        textAlign = TextAlign.Center
                    )
                }
            }
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 10.dp),
                verticalArrangement = Arrangement.spacedBy(6.dp)
            ) {
                wolDevices.forEachIndexed { index, device ->
                    WolDeviceRow(
                        device = device,
                        isRevealed = revealedDeviceIndex == index,
                        onRevealChange = { revealed ->
                            revealedDeviceIndex = if (revealed) index else -1
                        },
                        onEdit = {
                            revealedDeviceIndex = -1
                            openEditWolDevice(index)
                        },
                        onDelete = {
                            revealedDeviceIndex = -1
                            deleteWolDevice(index)
                        },
                        onWake = { wakeWolDevice(index) }
                    )
                }
            }
            if (wolLogLines.isNotEmpty()) {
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
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        Text(
                            text = "唤醒记录",
                            fontSize = 13.sp,
                            fontWeight = FontWeight.Bold,
                            color = c.textPrimary
                        )
                        if (wolSending) {
                            CircularProgressIndicator(
                                modifier = Modifier.size(14.dp),
                                color = c.textSecondary,
                                strokeWidth = 2.dp
                            )
                        }
                    }
                    wolLogLines.forEach { line ->
                        Text(
                            text = line,
                            fontSize = 12.sp,
                            fontFamily = FontFamily.Monospace,
                            color = c.textPrimary,
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(top = 6.dp)
                        )
                    }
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
                    text = "· 点击唤醒按钮发送唤醒包；左滑设备卡可查厂商/编辑/删除，设备长期保存",
                    fontSize = 12.sp,
                    color = c.textSecondary,
                    lineHeight = 17.sp,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 4.dp)
                )
                Text(
                    text = "· 目标设备需支持并在 BIOS / 系统设置中开启 WoL（网络唤醒）功能",
                    fontSize = 12.sp,
                    color = c.textSecondary,
                    lineHeight = 17.sp,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 4.dp)
                )
                Text(
                    text = "· 手机需与目标设备处于同一局域网，部分路由器会隔离广播流量",
                    fontSize = 12.sp,
                    color = c.textSecondary,
                    lineHeight = 17.sp,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 4.dp)
                )
                Text(
                    text = "· 受限广播 255.255.255.255 不通时，可改用子网广播地址（如 192.168.1.255）或设备 IP",
                    fontSize = 12.sp,
                    color = c.textSecondary,
                    lineHeight = 17.sp,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 4.dp)
                )
                Text(
                    text = "· 连发 3 个唤醒包提高成功率；设备启动需数秒，可用 Ping 验证是否已开机",
                    fontSize = 12.sp,
                    color = c.textSecondary,
                    lineHeight = 17.sp,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 4.dp)
                )
            }
        }
    }

    if (wolAddVisible) {
        ModalBottomSheet(onDismissRequest = { wolAddVisible = false }) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .verticalScroll(rememberScrollState())
                    .padding(start = 16.dp, end = 16.dp, top = 8.dp, bottom = 32.dp)
            ) {
                Text(
                    text = if (wolEditingIndex >= 0) "编辑设备" else "添加设备",
                    fontSize = 16.sp,
                    fontWeight = FontWeight.Bold,
                    color = c.textPrimary,
                    modifier = Modifier.padding(bottom = 8.dp)
                )
                WolSheetLabel(text = "设备名称（别名）")
                AppTextField(
                    value = wolNameText,
                    onValueChange = { text -> wolNameText = text },
                    placeholder = "如 办公室电脑"
                )
                WolSheetLabel(text = "MAC 地址", modifier = Modifier.padding(top = 4.dp))
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 6.dp),
                    horizontalArrangement = Arrangement.spacedBy(4.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    WolMacSegmentField(
                        value = wolMacParts[0],
                        onValueChange = { text -> handleWolMacSegmentChange(0, text) },
                        focusRequester = macFocusRequesters[0],
                        modifier = Modifier.weight(1f)
                    )
                    Text(
                        text = ":",
                        fontSize = 14.sp,
                        fontWeight = FontWeight.Bold,
                        color = c.textSecondary
                    )
                    WolMacSegmentField(
                        value = wolMacParts[1],
                        onValueChange = { text -> handleWolMacSegmentChange(1, text) },
                        focusRequester = macFocusRequesters[1],
                        modifier = Modifier.weight(1f)
                    )
                    Text(
                        text = ":",
                        fontSize = 14.sp,
                        fontWeight = FontWeight.Bold,
                        color = c.textSecondary
                    )
                    WolMacSegmentField(
                        value = wolMacParts[2],
                        onValueChange = { text -> handleWolMacSegmentChange(2, text) },
                        focusRequester = macFocusRequesters[2],
                        modifier = Modifier.weight(1f)
                    )
                    Text(
                        text = ":",
                        fontSize = 14.sp,
                        fontWeight = FontWeight.Bold,
                        color = c.textSecondary
                    )
                    WolMacSegmentField(
                        value = wolMacParts[3],
                        onValueChange = { text -> handleWolMacSegmentChange(3, text) },
                        focusRequester = macFocusRequesters[3],
                        modifier = Modifier.weight(1f)
                    )
                    Text(
                        text = ":",
                        fontSize = 14.sp,
                        fontWeight = FontWeight.Bold,
                        color = c.textSecondary
                    )
                    WolMacSegmentField(
                        value = wolMacParts[4],
                        onValueChange = { text -> handleWolMacSegmentChange(4, text) },
                        focusRequester = macFocusRequesters[4],
                        modifier = Modifier.weight(1f)
                    )
                    Text(
                        text = ":",
                        fontSize = 14.sp,
                        fontWeight = FontWeight.Bold,
                        color = c.textSecondary
                    )
                    WolMacSegmentField(
                        value = wolMacParts[5],
                        onValueChange = { text -> handleWolMacSegmentChange(5, text) },
                        focusRequester = macFocusRequesters[5],
                        modifier = Modifier.weight(1f)
                    )
                }
                Text(
                    text = "粘贴完整 MAC 地址可自动填入全部分组",
                    fontSize = 11.sp,
                    color = c.textSecondary,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 6.dp)
                )
                InputError(errorText = wolMacError)
                WolSheetLabel(text = "发送地址（广播或指定 IP）", modifier = Modifier.padding(top = 4.dp))
                AppTextField(
                    value = wolHostText,
                    onValueChange = { text -> handleWolHostChange(text) },
                    placeholder = "255.255.255.255",
                    isError = wolHostError.isNotEmpty()
                )
                InputError(errorText = wolHostError)
                WolSheetLabel(text = "端口（常用 9 或 7）", modifier = Modifier.padding(top = 4.dp))
                AppTextField(
                    value = wolPortText,
                    onValueChange = { text -> handleWolPortChange(text) },
                    placeholder = "例如 9",
                    isError = wolPortError.isNotEmpty()
                )
                InputError(errorText = wolPortError)
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 10.dp),
                    horizontalArrangement = Arrangement.spacedBy(10.dp)
                ) {
                    Box(
                        modifier = Modifier
                            .weight(1f)
                            .height(48.dp)
                            .clip(RoundedCornerShape(24.dp))
                            .background(c.inputBg)
                            .clickable { wolAddVisible = false },
                        contentAlignment = Alignment.Center
                    ) {
                        Text(
                            text = "取消",
                            fontSize = 16.sp,
                            fontWeight = FontWeight.Medium,
                            color = c.textPrimary
                        )
                    }
                    Box(
                        modifier = Modifier
                            .weight(1f)
                            .height(48.dp)
                            .clip(RoundedCornerShape(24.dp))
                            .background(Brush.linearGradient(listOf(c.gradientStart, c.gradientEnd)))
                            .clickable { saveWolDevice() },
                        contentAlignment = Alignment.Center
                    ) {
                        Text(
                            text = "保存",
                            fontSize = 16.sp,
                            fontWeight = FontWeight.Medium,
                            color = Color.White
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun WolSheetLabel(text: String, modifier: Modifier = Modifier) {
    val c = LocalAppColors.current
    Text(
        text = text,
        fontSize = 12.sp,
        fontWeight = FontWeight.Bold,
        color = c.textSecondary,
        modifier = modifier.fillMaxWidth()
    )
}

@Composable
private fun WolMacSegmentField(
    value: String,
    onValueChange: (String) -> Unit,
    focusRequester: FocusRequester,
    modifier: Modifier = Modifier
) {
    val c = LocalAppColors.current
    TextField(
        value = value,
        onValueChange = onValueChange,
        modifier = modifier
            .height(46.dp)
            .focusRequester(focusRequester),
        textStyle = TextStyle(
            fontSize = 16.sp,
            fontWeight = FontWeight.Medium,
            fontFamily = FontFamily.Monospace,
            textAlign = TextAlign.Center,
            color = c.textPrimary
        ),
        singleLine = true,
        shape = RoundedCornerShape(10.dp),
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

@Composable
private fun WolSwipeActionButton(label: String, icon: ImageVector, bgColor: Color, fgColor: Color, onClick: () -> Unit) {
    Column(
        modifier = Modifier
            .width(56.dp)
            .height(56.dp)
            .clip(RoundedCornerShape(14.dp))
            .background(bgColor)
            .clickable { onClick() },
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center
    ) {
        Icon(
            imageVector = icon,
            contentDescription = null,
            tint = fgColor,
            modifier = Modifier.size(17.dp)
        )
        Spacer(modifier = Modifier.height(3.dp))
        Text(
            text = label,
            fontSize = 11.sp,
            color = fgColor
        )
    }
}

@Composable
private fun WolDeviceRow(
    device: WolDevice,
    isRevealed: Boolean,
    onRevealChange: (Boolean) -> Unit,
    onEdit: () -> Unit,
    onDelete: () -> Unit,
    onWake: () -> Unit
) {
    val c = LocalAppColors.current
    val scope = rememberCoroutineScope()
    val actionWidthPx = with(LocalDensity.current) { 128.dp.toPx() }
    val offsetX = remember { Animatable(0f) }

    LaunchedEffect(isRevealed) {
        offsetX.snapTo(if (isRevealed) -actionWidthPx else 0f)
    }

    Box(modifier = Modifier.fillMaxWidth()) {
        Row(
            modifier = Modifier
                .matchParentSize()
                .padding(end = 8.dp),
            horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.End),
            verticalAlignment = Alignment.CenterVertically
        ) {
            WolSwipeActionButton(
                label = "编辑",
                icon = Icons.Filled.Edit,
                bgColor = c.primary,
                fgColor = c.onPrimary,
                onClick = onEdit
            )
            WolSwipeActionButton(
                label = "删除",
                icon = Icons.Filled.Delete,
                bgColor = c.errorText,
                fgColor = c.onError,
                onClick = onDelete
            )
        }
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .offset { IntOffset(offsetX.value.roundToInt(), 0) }
                .clip(RoundedCornerShape(12.dp))
                .background(c.cardBg)
                .border(1.dp, c.cardBorder, RoundedCornerShape(12.dp))
                .pointerInput(Unit) {
                    detectHorizontalDragGestures(
                        onDragEnd = { onRevealChange(offsetX.value < -actionWidthPx / 2) },
                        onDragCancel = { onRevealChange(offsetX.value < -actionWidthPx / 2) }
                    ) { change, dragAmount ->
                        change.consume()
                        scope.launch {
                            offsetX.snapTo((offsetX.value + dragAmount).coerceIn(-actionWidthPx, 0f))
                        }
                    }
                }
                .clickable { if (offsetX.value != 0f) onRevealChange(false) }
                .padding(12.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column(
                modifier = Modifier.weight(1f),
                verticalArrangement = Arrangement.spacedBy(2.dp)
            ) {
                Text(
                    text = device.name,
                    fontSize = 14.sp,
                    fontWeight = FontWeight.Bold,
                    color = c.textPrimary
                )
                Text(
                    text = device.mac,
                    fontSize = 11.sp,
                    color = c.textSecondary,
                    fontFamily = FontFamily.Monospace
                )
            }
            Row(
                modifier = Modifier
                    .height(36.dp)
                    .clip(RoundedCornerShape(18.dp))
                    .background(Brush.linearGradient(listOf(c.gradientStart, c.gradientEnd)))
                    .clickable { onWake() }
                    .padding(horizontal = 14.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(4.dp)
            ) {
                Icon(
                    imageVector = Icons.Filled.Power,
                    contentDescription = null,
                    tint = Color.White,
                    modifier = Modifier.size(14.dp)
                )
                Text(
                    text = "唤醒",
                    fontSize = 13.sp,
                    fontWeight = FontWeight.Medium,
                    color = Color.White
                )
            }
        }
    }
}
