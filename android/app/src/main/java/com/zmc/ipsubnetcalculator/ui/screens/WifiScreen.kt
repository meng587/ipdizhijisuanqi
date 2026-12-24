package com.zmc.ipsubnetcalculator.ui.screens

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.net.ConnectivityManager
import android.net.wifi.WifiManager
import android.os.Build
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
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
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Wifi
import androidx.compose.material.icons.outlined.ContentCopy
import androidx.compose.material.icons.outlined.Router
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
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
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.ContextCompat
import com.zmc.ipsubnetcalculator.ui.CopyFeedback
import com.zmc.ipsubnetcalculator.ui.Haptics
import com.zmc.ipsubnetcalculator.ui.components.PanelScaffold
import com.zmc.ipsubnetcalculator.ui.components.SectionLabel
import com.zmc.ipsubnetcalculator.ui.rememberPerformCopy
import com.zmc.ipsubnetcalculator.ui.theme.LocalAppColors
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

private data class WifiSnapshot(
    val wifiEnabled: Boolean = false,
    val connected: Boolean = false,
    val ssid: String = "",
    val bssid: String = "",
    val rssi: Int = 0,
    val frequency: Int = 0,
    val linkSpeed: Int = 0,
    val ipv4: String = "",
    val prefixLength: Int = -1,
    val gateway: String = "",
    val dns: String = "",
    val ifaceName: String = "",
    val stdText: String = "",
    val widthText: String = "",
    val errorText: String = ""
)

private fun prefixToMask(prefix: Int): String {
    if (prefix < 0 || prefix > 32) return ""
    val mask: Long = if (prefix == 0) 0L else (0xffffffffL shl (32 - prefix)) and 0xffffffffL
    return "${(mask shr 24) and 0xff}.${(mask shr 16) and 0xff}.${(mask shr 8) and 0xff}.${mask and 0xff}"
}

private fun bandText(frequency: Int): String = when {
    frequency <= 0 -> ""
    frequency < 2500 -> "2.4 GHz"
    frequency < 5925 -> "5 GHz"
    else -> "6 GHz"
}

private fun channelText(frequency: Int): String {
    if (frequency <= 0) return ""
    val channel: Int = when {
        frequency == 2484 -> 14
        frequency < 2500 -> Math.round((frequency - 2407) / 5f)
        frequency < 5925 -> Math.round((frequency - 5000) / 5f)
        else -> Math.round((frequency - 5950) / 5f)
    }
    return if (channel > 0) "信道 $channel" else ""
}

private fun signalLevel(rssi: Int): Int = when {
    rssi >= -50 -> 4
    rssi >= -60 -> 3
    rssi >= -70 -> 2
    rssi >= -80 -> 1
    else -> 0
}

private fun levelText(level: Int): String = when (level) {
    4 -> "极强"
    3 -> "强"
    2 -> "中等"
    1 -> "偏弱"
    else -> "很弱"
}

private data class WifiNeighbor(
    val ssid: String,
    val bssid: String,
    val rssi: Int,
    val frequency: Int,
    val security: String,
    val connected: Boolean,
    val stdLabel: String = "",
    val widthText: String = "",
    val hidden: Boolean = false
)

/** ScanResult.wifiStandard / WifiInfo.wifiStandard 枚举值 → 世代 */
private fun standardLabel(standard: Int): String = when (standard) {
    8 -> "Wi-Fi 7"
    6 -> "Wi-Fi 6"
    5 -> "Wi-Fi 5"
    4 -> "Wi-Fi 4"
    7 -> "WiGig"
    else -> ""
}

private fun standardDetail(standard: Int): String = when (standard) {
    8 -> "802.11be"
    6 -> "802.11ax"
    5 -> "802.11ac"
    4 -> "802.11n"
    7 -> "802.11ad"
    else -> ""
}

private fun securityText(capabilities: String): String {
    val caps = capabilities.uppercase()
    return when {
        caps.contains("SAE") || caps.contains("WPA3") -> "WPA3"
        caps.contains("WPA2") -> "WPA2"
        caps.contains("WPA") -> "WPA"
        caps.contains("WEP") -> "WEP"
        caps.contains("OWE") -> "OWE"
        else -> "开放"
    }
}

@Suppress("DEPRECATION")
private fun readWifiNeighbors(context: Context, currentBssid: String): List<WifiNeighbor> {
    val collected = mutableListOf<WifiNeighbor>()
    val wifi = context.applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
        ?: return collected
    try {
        wifi.startScan()
    } catch (_: Exception) {
    }
    try {
        Thread.sleep(900)
    } catch (_: InterruptedException) {
    }
    if (ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_FINE_LOCATION) !=
        PackageManager.PERMISSION_GRANTED
    ) {
        return collected
    }
    val scans = try {
        wifi.scanResults
    } catch (_: Exception) {
        null
    } ?: return collected
    for (info in scans) {
        val rawName = info.SSID ?: ""
        val hidden = rawName.isEmpty() || rawName == "<unknown ssid>"
        if (hidden && (info.BSSID ?: "").isEmpty()) continue
        collected.add(
            WifiNeighbor(
                ssid = if (hidden) "" else rawName,
                bssid = info.BSSID ?: "",
                rssi = info.level,
                frequency = info.frequency,
                security = securityText(info.capabilities ?: ""),
                connected = currentBssid.isNotEmpty() && info.BSSID == currentBssid,
                stdLabel = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) standardLabel(info.wifiStandard) else "",
                widthText = if (info.channelWidth > 0) "${info.channelWidth} MHz" else "",
                hidden = hidden
            )
        )
    }
    val merged = mutableListOf<WifiNeighbor>()
    for (item in collected) {
        val index = merged.indexOfFirst {
            if (item.hidden) it.hidden && it.bssid == item.bssid else !it.hidden && it.ssid == item.ssid
        }
        if (index < 0) {
            merged.add(item)
        } else if (item.rssi > merged[index].rssi) {
            merged[index] = item
        }
    }
    return merged.sortedByDescending { it.rssi }
}

private fun readWifiSnapshot(context: Context): WifiSnapshot {
    var snapshot = WifiSnapshot()
    val wifiManager = context.applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
    val connectivity = context.applicationContext
        .getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
    try {
        if (wifiManager != null) {
            snapshot = snapshot.copy(wifiEnabled = wifiManager.isWifiEnabled)
            @Suppress("DEPRECATION")
            val info = wifiManager.connectionInfo
            if (info != null && info.networkId >= 0) {
                val rawSsid = info.ssid ?: ""
                val cleanSsid = rawSsid.removeSurrounding("\"").let {
                    if (it == "<unknown ssid>") "" else it
                }
                val stdLabel = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) standardLabel(info.wifiStandard) else ""
                val stdDetail = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) standardDetail(info.wifiStandard) else ""
                val linkedScan = try {
                    wifiManager?.scanResults?.firstOrNull { it.BSSID != null && it.BSSID == info.bssid }
                } catch (_: Exception) {
                    null
                }
                val width = linkedScan?.channelWidth ?: 0
                snapshot = snapshot.copy(
                    connected = true,
                    ssid = cleanSsid,
                    bssid = if (info.bssid == "02:00:00:00:00:00") "" else (info.bssid ?: ""),
                    rssi = info.rssi,
                    frequency = info.frequency,
                    linkSpeed = info.linkSpeed,
                    stdText = listOf(stdLabel, stdDetail).filter { it.isNotEmpty() }.joinToString(" · "),
                    widthText = if (width > 0) "$width MHz" else ""
                )
            } else {
                snapshot = snapshot.copy(
                    connected = false,
                    errorText = if (wifiManager.isWifiEnabled) "WiFi 已开启，但当前未连接到热点" else "WiFi 已关闭，当前可能在使用移动网络"
                )
            }
        } else {
            snapshot = snapshot.copy(errorText = "本机不支持 WiFi 信息读取")
        }
    } catch (e: Exception) {
        snapshot = snapshot.copy(errorText = "读取 WiFi 信息失败")
    }
    try {
        val network = connectivity?.activeNetwork
        val linkProperties = if (network != null) connectivity.getLinkProperties(network) else null
        if (linkProperties != null) {
            var ipv4 = ""
            var prefix = -1
            for (addr in linkProperties.linkAddresses) {
                val host = addr.address?.hostAddress ?: continue
                if (!host.contains(":")) {
                    ipv4 = host
                    prefix = addr.prefixLength
                    break
                }
            }
            var gateway = ""
            for (route in linkProperties.routes) {
                val gw = route.gateway?.hostAddress ?: continue
                if (!gw.contains(":") && gw != "0.0.0.0") {
                    gateway = gw
                    break
                }
            }
            val dnsList = linkProperties.dnsServers.mapNotNull { it.hostAddress }.filter { it.isNotEmpty() }
            snapshot = snapshot.copy(
                ipv4 = ipv4,
                prefixLength = prefix,
                gateway = gateway,
                dns = dnsList.joinToString("\n"),
                ifaceName = linkProperties.interfaceName ?: ""
            )
        }
    } catch (e: Exception) {
        if (snapshot.errorText.isEmpty()) {
            snapshot = snapshot.copy(errorText = "未获取到本机网络参数")
        }
    }
    return snapshot
}

/** 与鸿蒙版 WifiPanel.ets 对齐：WiFi 连接状态、信号、频段速率与本机网络参数 */
@Composable
fun WifiScreen(onBack: () -> Unit, onOpenLan: () -> Unit = {}) {
    val c = LocalAppColors.current
    val view = LocalView.current
    val context = LocalContext.current
    val performCopy = rememberPerformCopy()

    var snapshot by remember { mutableStateOf(WifiSnapshot()) }
    var loading by remember { mutableStateOf(false) }
    var copiedRowId by remember { mutableStateOf("") }
    var locationGranted by remember {
        mutableStateOf(
            Build.VERSION.SDK_INT < Build.VERSION_CODES.O_MR1 ||
                ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_FINE_LOCATION) ==
                PackageManager.PERMISSION_GRANTED
        )
    }

    var neighbors by remember { mutableStateOf<List<WifiNeighbor>>(emptyList()) }
    var scanning by remember { mutableStateOf(false) }
    var neighborHint by remember { mutableStateOf("") }
    var bandFilter by remember { mutableStateOf(0) }
    val scope = rememberCoroutineScope()

    fun scanNeighbors() {
        if (scanning) return
        scanning = true
        neighborHint = ""
        Haptics.tick(view)
        val currentBssid = snapshot.bssid
        scope.launch {
            val list = withContext(Dispatchers.IO) { readWifiNeighbors(context, currentBssid) }
            neighbors = list
            scanning = false
            if (list.isEmpty()) {
                neighborHint = if (snapshot.wifiEnabled) {
                    "没扫到热点：系统对扫描有频率限制，过一会儿再点扫描，或先在系统 WLAN 列表里刷新一次"
                } else {
                    "WiFi 未开启，无法扫描附近热点"
                }
            } else {
                Haptics.success(view)
            }
        }
    }

    fun refresh() {
        loading = true
        snapshot = readWifiSnapshot(context)
        loading = false
        scanNeighbors()
    }

    val permissionLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.RequestPermission()
    ) { granted ->
        locationGranted = granted
        refresh()
    }

    LaunchedEffect(Unit) {
        refresh()
        if (!locationGranted && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            permissionLauncher.launch(Manifest.permission.ACCESS_FINE_LOCATION)
        }
    }

    fun copyValue(rowId: String, text: String) {
        if (text.isEmpty()) return
        Haptics.tick(view)
        val feedback = CopyFeedback()
        feedback.onCopied = { copiedRowId = it }
        performCopy(feedback, rowId, text, -1f, -1f)
    }

    val visibleNeighbors = neighbors.filter { item ->
        when (bandFilter) {
            1 -> item.frequency in 1..2499
            2 -> item.frequency >= 2500
            3 -> item.security != "开放"
            else -> true
        }
    }

    val level = signalLevel(snapshot.rssi)
    val levelColor = when {
        level >= 3 -> c.successText
        level == 2 -> c.primary
        else -> c.errorText
    }
    val statusTitle = when {
        snapshot.connected -> snapshot.ssid.ifEmpty { "已连接 WiFi" }
        snapshot.wifiEnabled -> "WiFi 已开启，未连接"
        else -> "WiFi 未连接"
    }
    val bandAndChannel = bandText(snapshot.frequency).let { band ->
        if (band.isEmpty()) "" else {
            val channel = channelText(snapshot.frequency)
            if (channel.isEmpty()) band else "$band · $channel"
        }
    }
    val statusSub = when {
        snapshot.connected -> if (bandText(snapshot.frequency).isNotEmpty()) {
            "${bandText(snapshot.frequency)} 频段 · ${if (snapshot.linkSpeed > 0) "${snapshot.linkSpeed} Mbps" else "速率未知"}"
        } else {
            "已连接到无线网络"
        }
        snapshot.errorText.isNotEmpty() -> snapshot.errorText
        else -> "点击右上角刷新重新读取"
    }

    fun reportText(): String {
        val sb = StringBuilder()
        sb.append("WiFi 状态：").append(statusTitle).append('\n')
        if (snapshot.bssid.isNotEmpty()) sb.append("接入点 BSSID：").append(snapshot.bssid).append('\n')
        if (snapshot.rssi != 0) sb.append("信号强度：").append(snapshot.rssi).append(" dBm（").append(levelText(level)).append("）\n")
        if (snapshot.frequency > 0) sb.append("频段 / 信道：").append(bandAndChannel).append('\n')
        if (snapshot.linkSpeed > 0) sb.append("链路速率：").append(snapshot.linkSpeed).append(" Mbps\n")
        if (snapshot.ipv4.isNotEmpty()) {
            sb.append("本机 IP：").append(snapshot.ipv4).append('\n')
            sb.append("子网掩码：").append(prefixToMask(snapshot.prefixLength)).append('\n')
        }
        if (snapshot.gateway.isNotEmpty()) sb.append("默认网关：").append(snapshot.gateway).append('\n')
        val stdLine = listOf(snapshot.stdText, snapshot.widthText).filter { it.isNotEmpty() }.joinToString(" · ")
        if (stdLine.isNotEmpty()) sb.append("协议标准：").append(stdLine).append('\n')
        if (snapshot.dns.isNotEmpty()) sb.append("DNS：").append(snapshot.dns).append('\n')
        return sb.toString()
    }

    PanelScaffold(
        title = "WiFi 信息",
        onBack = onBack,
        trailingText = if (loading) "读取中" else "刷新",
        onTrailing = {
            Haptics.tick(view)
            refresh()
        }
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 4.dp)
                .clip(RoundedCornerShape(18.dp))
                .background(c.cardBg)
                .border(1.dp, c.cardBorder, RoundedCornerShape(18.dp))
                .padding(14.dp)
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(
                    modifier = Modifier
                        .size(46.dp)
                        .clip(RoundedCornerShape(15.dp))
                        .background(c.primarySoft),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(
                        imageVector = Icons.Outlined.Wifi,
                        contentDescription = null,
                        tint = if (snapshot.connected) c.primary else c.textSecondary,
                        modifier = Modifier.size(24.dp)
                    )
                }
                Column(
                    modifier = Modifier
                        .weight(1f)
                        .padding(start = 12.dp)
                ) {
                    Text(
                        text = statusTitle,
                        fontSize = 16.sp,
                        fontWeight = FontWeight.Bold,
                        color = c.textPrimary,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                    Text(
                        text = statusSub,
                        fontSize = 11.5.sp,
                        color = c.textSecondary,
                        maxLines = 2,
                        modifier = Modifier.padding(top = 3.dp)
                    )
                }
                if (snapshot.connected) {
                    Column(horizontalAlignment = Alignment.End) {
                        Row(
                            verticalAlignment = Alignment.Bottom,
                            horizontalArrangement = Arrangement.spacedBy(3.dp)
                        ) {
                            for (index in 0 until 4) {
                                Box(
                                    modifier = Modifier
                                        .width(5.dp)
                                        .height((8 + index * 5).dp)
                                        .clip(RoundedCornerShape(2.dp))
                                        .background(if (level > index) levelColor else c.divider)
                                )
                            }
                        }
                        Text(
                            text = if (snapshot.rssi == 0) "-" else "${snapshot.rssi} dBm",
                            fontSize = 12.sp,
                            fontWeight = FontWeight.Medium,
                            color = levelColor,
                            modifier = Modifier.padding(top = 4.dp)
                        )
                    }
                }
            }
            if (snapshot.connected) {
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 12.dp)
                        .height(1.dp)
                        .background(c.divider)
                )
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 10.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text("信号 ${levelText(level)}", fontSize = 11.sp, color = c.textSecondary)
                    Box(modifier = Modifier.weight(1f))
                    Text(bandAndChannel, fontSize = 11.sp, color = c.textSecondary)
                    Box(modifier = Modifier.weight(1f))
                    Text(
                        if (snapshot.linkSpeed > 0) "${snapshot.linkSpeed} Mbps" else "速率未知",
                        fontSize = 11.sp,
                        color = c.textSecondary
                    )
                }
            }
        }

        if (!locationGranted && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 10.dp)
                    .clip(RoundedCornerShape(14.dp))
                    .background(c.warnSoft)
                    .clickable {
                        permissionLauncher.launch(Manifest.permission.ACCESS_FINE_LOCATION)
                    }
                    .padding(horizontal = 12.dp, vertical = 10.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text(
                    text = "授予定位权限后可显示 WiFi 名称与 BSSID（系统限制，不读取位置）",
                    fontSize = 11.sp,
                    color = c.warnText,
                    modifier = Modifier.weight(1f)
                )
            }
        }

        if (snapshot.connected) {
            SectionLabel(labelText = "连接信息")
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(16.dp))
                    .background(c.cardBg)
                    .border(1.dp, c.cardBorder, RoundedCornerShape(16.dp))
                    .padding(horizontal = 14.dp, vertical = 4.dp)
            ) {
                WifiInfoRow("wifi_ssid", "网络名称 SSID", snapshot.ssid, copiedRowId = copiedRowId, onCopy = { rid, txt -> copyValue(rid, txt) })
                WifiInfoRow("wifi_bssid", "接入点 BSSID", snapshot.bssid, copiedRowId = copiedRowId, onCopy = { rid, txt -> copyValue(rid, txt) })
                WifiInfoRow(
                    "wifi_rssi",
                    "信号强度",
                    if (snapshot.rssi != 0) "${snapshot.rssi} dBm · ${levelText(level)}" else ""
                , copiedRowId = copiedRowId, onCopy = { rid, txt -> copyValue(rid, txt) })
                WifiInfoRow("wifi_band", "频段 / 信道", bandAndChannel, copiedRowId = copiedRowId, onCopy = { rid, txt -> copyValue(rid, txt) })
                WifiInfoRow(
                    "wifi_std",
                    "协议标准",
                    listOf(snapshot.stdText, snapshot.widthText).filter { it.isNotEmpty() }.joinToString("\n"),
                    copiedRowId = copiedRowId, onCopy = { rid, txt -> copyValue(rid, txt) }
                )
                WifiInfoRow("wifi_speed", "链路速率", if (snapshot.linkSpeed > 0) "${snapshot.linkSpeed} Mbps" else "", copiedRowId = copiedRowId, onCopy = { rid, txt -> copyValue(rid, txt) })
            }
        }

        if (snapshot.ipv4.isNotEmpty()) {
            SectionLabel(labelText = "本机网络")
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(16.dp))
                    .background(c.cardBg)
                    .border(1.dp, c.cardBorder, RoundedCornerShape(16.dp))
                    .padding(horizontal = 14.dp, vertical = 4.dp)
            ) {
                WifiInfoRow("wifi_ip", "IP 地址", snapshot.ipv4, copiedRowId = copiedRowId, onCopy = { rid, txt -> copyValue(rid, txt) })
                WifiInfoRow(
                    "wifi_mask",
                    "子网掩码",
                    if (snapshot.prefixLength >= 0) "${prefixToMask(snapshot.prefixLength)}  /${snapshot.prefixLength}" else ""
                , copiedRowId = copiedRowId, onCopy = { rid, txt -> copyValue(rid, txt) })
                WifiInfoRow("wifi_gateway", "默认网关", snapshot.gateway, copiedRowId = copiedRowId, onCopy = { rid, txt -> copyValue(rid, txt) })
                WifiInfoRow("wifi_dns", "DNS 服务器", snapshot.dns, copiedRowId = copiedRowId, onCopy = { rid, txt -> copyValue(rid, txt) })
                WifiInfoRow("wifi_iface", "网络接口", snapshot.ifaceName, copiedRowId = copiedRowId, onCopy = { rid, txt -> copyValue(rid, txt) })
            }
        }

        SectionLabel("附近的 WiFi")
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(16.dp))
                .background(c.cardBg)
                .border(1.dp, c.cardBorder, RoundedCornerShape(16.dp))
                .padding(start = 14.dp, end = 14.dp, top = 12.dp, bottom = 6.dp)
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(
                    text = if (neighbors.isEmpty()) {
                        "看周围都有哪些 WiFi，点右侧扫描"
                    } else if (bandFilter == 0) {
                        val hiddenCount = neighbors.count { it.hidden }
                        if (hiddenCount > 0) "扫到 ${neighbors.size} 个热点（含 $hiddenCount 个隐藏）"
                        else "扫到 ${neighbors.size} 个热点"
                    } else {
                        "${visibleNeighbors.size} / ${neighbors.size} 个热点"
                    },
                    fontSize = 11.5.sp,
                    color = c.textSecondary,
                    modifier = Modifier.weight(1f)
                )
                Row(
                    modifier = Modifier
                        .clip(RoundedCornerShape(14.dp))
                        .background(c.primarySoft)
                        .clickable { scanNeighbors() }
                        .padding(horizontal = 10.dp, vertical = 5.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(
                        text = if (scanning) "扫描中" else "扫描",
                        fontSize = 12.5.sp,
                        fontWeight = FontWeight.Medium,
                        color = c.primary
                    )
                }
            }
            if (neighborHint.isNotEmpty()) {
                Text(
                    text = neighborHint,
                    fontSize = 11.sp,
                    color = c.textSecondary,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 6.dp)
                )
            }
            if (neighbors.isNotEmpty()) {
                Row(
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                    modifier = Modifier.padding(top = 8.dp)
                ) {
                    val chips = listOf(0 to "全部", 1 to "2.4G", 2 to "5G/6G", 3 to "加密网")
                    for ((value, label) in chips) {
                        val active = bandFilter == value
                        Text(
                            text = label,
                            fontSize = 11.5.sp,
                            fontWeight = if (active) FontWeight.Bold else FontWeight.Normal,
                            color = if (active) Color.White else c.textSecondary,
                            modifier = Modifier
                                .clip(RoundedCornerShape(11.dp))
                                .background(if (active) c.primary else c.inputBg)
                                .border(1.dp, if (active) c.primary else c.cardBorder, RoundedCornerShape(11.dp))
                                .clickable {
                                    Haptics.tick(view)
                                    bandFilter = value
                                }
                                .padding(horizontal = 10.dp, vertical = 4.dp)
                        )
                    }
                }
            }
            for (item in visibleNeighbors) {
                NeighborRow(
                    item = item,
                    copiedRowId = copiedRowId,
                    onCopy = { rid, txt -> copyValue(rid, txt) }
                )
            }
        }

        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 14.dp),
            horizontalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            if (snapshot.ipv4.isNotEmpty()) {
                Row(
                    modifier = Modifier
                        .weight(1f)
                        .height(44.dp)
                        .clip(RoundedCornerShape(22.dp))
                        .background(c.primarySoft)
                        .clickable {
                            Haptics.tick(view)
                            onOpenLan()
                        },
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.Center
                ) {
                    Icon(
                        imageVector = Icons.Outlined.Router,
                        contentDescription = null,
                        tint = c.primary,
                        modifier = Modifier.size(16.dp)
                    )
                    Text(
                        text = "扫描本网段",
                        fontSize = 13.sp,
                        fontWeight = FontWeight.Medium,
                        color = c.primary,
                        modifier = Modifier.padding(start = 6.dp)
                    )
                }
            }
            Row(
                modifier = Modifier
                    .weight(1f)
                    .height(44.dp)
                    .clip(RoundedCornerShape(22.dp))
                    .background(c.inputBg)
                    .border(1.dp, c.cardBorder, RoundedCornerShape(22.dp))
                    .clickable { copyValue("wifi_report", reportText()) },
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.Center
            ) {
                Icon(
                    imageVector = Icons.Outlined.ContentCopy,
                    contentDescription = null,
                    tint = c.textPrimary,
                    modifier = Modifier.size(16.dp)
                )
                Text(
                    text = "复制参数",
                    fontSize = 13.sp,
                    fontWeight = FontWeight.Medium,
                    color = c.textPrimary,
                    modifier = Modifier.padding(start = 6.dp)
                )
            }
        }

        Text(
            text = "· 信号强度 dBm 越接近 0 越好，低于 -75 dBm 容易出现丢包与卡顿",
            fontSize = 11.sp,
            color = c.textSecondary,
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 14.dp)
        )
        Text(
            text = "· 频段与信道由路由器下发，5 GHz 速度快、2.4 GHz 穿墙好",
            fontSize = 11.sp,
            color = c.textSecondary,
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 4.dp)
        )
        Text(
            text = "· 点击任意一行即可复制该项内容",
            fontSize = 11.sp,
            color = c.textSecondary,
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 4.dp, bottom = 24.dp)
        )
    }
}

@Composable
private fun WifiInfoRow(
    rowId: String,
    label: String,
    value: String,
    copiedRowId: String,
    onCopy: (String, String) -> Unit
) {
    val c = LocalAppColors.current
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clickable { onCopy(rowId, value) }
            .padding(vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Text(text = label, fontSize = 12.sp, color = c.textSecondary)
        Box(modifier = Modifier.weight(1f))
        Text(
            text = if (value.isEmpty()) "-" else value,
            fontSize = 13.sp,
            color = if (copiedRowId == rowId) c.primary else c.textPrimary,
            fontFamily = FontFamily.Monospace,
            maxLines = 3,
            textAlign = TextAlign.End,
            overflow = TextOverflow.Ellipsis
        )
    }
}

private fun neighborSubText(item: WifiNeighbor): String {
    val parts = mutableListOf<String>()
    val band = bandText(item.frequency)
    if (band.isNotEmpty()) parts.add(band)
    val channel = channelText(item.frequency)
    if (channel.isNotEmpty()) parts.add(channel)
    if (item.widthText.isNotEmpty()) parts.add(item.widthText)
    parts.add(item.security)
    return parts.joinToString(" · ")
}

@Composable
private fun NeighborRow(
    item: WifiNeighbor,
    copiedRowId: String,
    onCopy: (String, String) -> Unit
) {
    val c = LocalAppColors.current
    val level = signalLevel(item.rssi)
    val levelColor = when {
        level >= 3 -> c.successText
        level == 2 -> c.primary
        else -> c.errorText
    }
    val rowId = "wifi_near_${item.bssid}"
    Column(modifier = Modifier.fillMaxWidth()) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .clickable {
                    val name = if (item.hidden) "隐藏网络 ${item.bssid}" else item.ssid
                    onCopy(rowId, "$name  ${item.rssi} dBm  ${neighborSubText(item)}")
                }
                .padding(vertical = 9.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column(modifier = Modifier.weight(1f)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(
                        text = if (item.hidden) "隐藏网络" else item.ssid,
                        fontSize = 13.5.sp,
                        fontWeight = FontWeight.Medium,
                        fontStyle = if (item.hidden) FontStyle.Italic else FontStyle.Normal,
                        color = if (copiedRowId == rowId) c.primary else c.textPrimary,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                        modifier = Modifier.weight(1f, fill = false)
                    )
                    if (item.stdLabel.isNotEmpty()) {
                        Text(
                            text = item.stdLabel,
                            fontSize = 10.sp,
                            color = c.textSecondary,
                            modifier = Modifier
                                .padding(start = 6.dp)
                                .clip(RoundedCornerShape(6.dp))
                                .background(c.inputBg)
                                .padding(horizontal = 6.dp, vertical = 1.dp)
                        )
                    }
                    if (item.connected) {
                        Text(
                            text = "已连接",
                            fontSize = 10.sp,
                            color = c.primary,
                            modifier = Modifier
                                .padding(start = 6.dp)
                                .clip(RoundedCornerShape(6.dp))
                                .background(c.primarySoft)
                                .padding(horizontal = 6.dp, vertical = 1.dp)
                        )
                    }
                }
                Text(
                    text = neighborSubText(item),
                    fontSize = 11.sp,
                    color = c.textSecondary,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.padding(top = 3.dp)
                )
                if (item.hidden && item.bssid.isNotEmpty()) {
                    Text(
                        text = item.bssid,
                        fontSize = 10.sp,
                        color = c.textSecondary,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                        modifier = Modifier.padding(top = 1.dp)
                    )
                }
            }
            Row(
                verticalAlignment = Alignment.Bottom,
                horizontalArrangement = Arrangement.spacedBy(2.dp),
                modifier = Modifier.padding(end = 8.dp)
            ) {
                for (barIndex in 0..3) {
                    Box(
                        modifier = Modifier
                            .width(4.dp)
                            .height((7 + barIndex * 4).dp)
                            .clip(RoundedCornerShape(1.5.dp))
                            .background(if (level > barIndex) levelColor else c.divider)
                    )
                }
            }
            Column(
                horizontalAlignment = Alignment.End,
                modifier = Modifier.padding(start = 10.dp)
            ) {
                Text(
                    text = "${item.rssi} dBm",
                    fontSize = 12.5.sp,
                    fontWeight = FontWeight.Medium,
                    color = levelColor
                )
                Text(
                    text = levelText(level),
                    fontSize = 10.sp,
                    color = c.textSecondary,
                    modifier = Modifier.padding(top = 2.dp)
                )
            }
        }
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .height(1.dp)
                .background(c.divider)
        )
    }
}
