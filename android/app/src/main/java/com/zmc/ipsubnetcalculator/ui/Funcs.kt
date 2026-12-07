package com.zmc.ipsubnetcalculator.ui

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.CallSplit
import androidx.compose.material.icons.outlined.DeviceHub
import androidx.compose.material.icons.outlined.Dns
import androidx.compose.material.icons.outlined.Http
import androidx.compose.material.icons.outlined.ManageSearch
import androidx.compose.material.icons.outlined.Memory
import androidx.compose.material.icons.outlined.NetworkPing
import androidx.compose.material.icons.outlined.Numbers
import androidx.compose.material.icons.outlined.PowerSettingsNew
import androidx.compose.material.icons.outlined.Radar
import androidx.compose.material.icons.outlined.SwapHoriz
import androidx.compose.material.icons.outlined.SwapVert
import androidx.compose.material.icons.outlined.Terminal
import androidx.compose.material.icons.outlined.TravelExplore
import androidx.compose.material.icons.outlined.Verified
import androidx.compose.ui.graphics.vector.ImageVector

/** 功能注册表：与鸿蒙版 FUNC_LABELS 一致（默认顺序 = DEFAULT_FUNC_ORDER） */
data class FuncDef(
    val id: Int,
    val label: String,
    val route: String,
    val icon: ImageVector
)

val FUNCS: List<FuncDef> = listOf(
    FuncDef(0, "进制转换", "conv", Icons.Outlined.Numbers),
    FuncDef(1, "子网划分", "split", Icons.Outlined.CallSplit),
    FuncDef(2, "域名解析", "dns", Icons.Outlined.Dns),
    FuncDef(8, "局域网扫描", "lan", Icons.Outlined.DeviceHub),
    FuncDef(6, "WoL 唤醒", "wol", Icons.Outlined.PowerSettingsNew),
    FuncDef(3, "端口扫描", "scan", Icons.Outlined.Radar),
    FuncDef(4, "Telnet", "telnet", Icons.Outlined.Terminal),
    FuncDef(5, "Ping 测试", "ping", Icons.Outlined.NetworkPing),
    FuncDef(7, "IP 查询", "iplookup", Icons.Outlined.TravelExplore),
    FuncDef(9, "MAC 厂商查询", "mac", Icons.Outlined.Memory),
    FuncDef(10, "Whois 查询", "whois", Icons.Outlined.ManageSearch),
    FuncDef(11, "UDP 测试", "udp", Icons.Outlined.SwapHoriz),
    FuncDef(12, "HTTP 测试", "http", Icons.Outlined.Http),
    FuncDef(13, "数值转换", "unitconv", Icons.Outlined.SwapVert),
    FuncDef(14, "证书查询", "cert", Icons.Outlined.Verified)
)
