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
import androidx.compose.material.icons.outlined.Wifi
import androidx.compose.ui.graphics.vector.ImageVector

/** 功能注册表：与鸿蒙版 FUNC_LABELS/卡片描述一致（默认顺序 = DEFAULT_FUNC_ORDER） */
data class FuncDef(
    val id: Int,
    val label: String,
    val desc: String,
    val route: String,
    val icon: ImageVector
)

val FUNCS: List<FuncDef> = listOf(
    FuncDef(0, "进制转换", "二进制、八进制、十进制、十六进制及 32/36 进制互转", "conv", Icons.Outlined.Numbers),
    FuncDef(1, "子网划分", "等长划分与按主机数 VLSM 自动规划子网", "split", Icons.Outlined.CallSplit),
    FuncDef(2, "域名解析", "域名 A/AAAA 记录查询，获取 IPv4/IPv6 地址", "dns", Icons.Outlined.Dns),
    FuncDef(8, "局域网扫描", "并发探测局域网在线设备，联动各网络工具", "lan", Icons.Outlined.DeviceHub),
    FuncDef(6, "WoL 唤醒", "发送 Wake-on-LAN 魔包，远程唤醒局域网设备", "wol", Icons.Outlined.PowerSettingsNew),
    FuncDef(3, "端口扫描", "常用端口探测与自定义范围扫描", "scan", Icons.Outlined.Radar),
    FuncDef(4, "Telnet", "TCP 直连远程主机端口，收发文本数据", "telnet", Icons.Outlined.Terminal),
    FuncDef(5, "Ping 测试", "TCP 连接延迟测试，检测网络连通性", "ping", Icons.Outlined.NetworkPing),
    FuncDef(7, "IP 查询", "本机 IP 与公网 IP 归属地查询", "iplookup", Icons.Outlined.TravelExplore),
    FuncDef(9, "MAC 厂商查询", "离线 IEEE OUI 数据库查询网卡厂商", "mac", Icons.Outlined.Memory),
    FuncDef(10, "Whois 查询", "查询域名 / IP / ASN 的注册信息", "whois", Icons.Outlined.ManageSearch),
    FuncDef(11, "UDP 测试", "发送 UDP 报文并等待回包，支持 Hex 与文本", "udp", Icons.Outlined.SwapHoriz),
    FuncDef(12, "HTTP 测试", "发送自定义 HTTP(S) 请求，查看状态码与响应", "http", Icons.Outlined.Http),
    FuncDef(13, "数值转换", "数据容量、带宽速率与文本编码互转", "unitconv", Icons.Outlined.SwapVert),
    FuncDef(14, "证书查询", "TLS/SSL 证书详情查询，含有效期与指纹", "cert", Icons.Outlined.Verified),
    FuncDef(15, "WiFi 信息", "查看当前 WiFi 名称、信号强度、频段速率与网关", "wifi", Icons.Outlined.Wifi)
)

fun findFunc(id: Int): FuncDef {
    return FUNCS.firstOrNull { it.id == id } ?: FUNCS[0]
}
