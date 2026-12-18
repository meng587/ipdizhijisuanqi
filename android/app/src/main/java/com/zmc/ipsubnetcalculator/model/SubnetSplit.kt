package com.zmc.ipsubnetcalculator.model

import kotlin.math.log2

/** 移植自 HarmonyOS SubnetSplit.ets */

data class SplitSubnetInfo(val subnetIndex: Int, val cidrText: String, val maskText: String,
    val rangeText: String, val broadcastText: String, val usableCount: Int, val hostsNeeded: Int)

data class SplitResult(val subnets: List<SplitSubnetInfo>, val summaryText: String, val errorText: String)

private const val MAX_FLSM_SUBNETS = 512
private const val MAX_VLSM_SUBNETS = 16

private fun buildError(message: String): SplitResult {
    return SplitResult(emptyList(), "", message)
}

private fun buildSubnetInfo(index: Int, start: Long, prefix: Int, hostsNeeded: Int): SplitSubnetInfo {
    val step = 1L shl (32 - prefix)
    val broadcastInt = start + step - 1
    val maskInt = prefixToMaskInt(prefix)
    var usableCount = step - 2
    var firstHost = start + 1
    var lastHost = broadcastInt - 1
    if (prefix == 31) {
        usableCount = 2
        firstHost = start
        lastHost = broadcastInt
    } else if (prefix == 32) {
        usableCount = 1
        firstHost = start
        lastHost = start
    }
    return SplitSubnetInfo(
        index,
        "${intToIpText(start)}/$prefix",
        intToIpText(maskInt),
        "${intToIpText(firstHost)} ~ ${intToIpText(lastHost)}",
        intToIpText(broadcastInt),
        usableCount.toInt(),
        hostsNeeded
    )
}

fun buildFlsmSubnets(netText: String, origMaskText: String, newPrefix: Int): SplitResult {
    val bytes = parseIpToBytes(netText)
    if (bytes.size != 4) {
        return buildError("网络地址格式不正确，请输入如 192.168.1.0")
    }
    val origPrefix = parseMaskToPrefix(origMaskText)
    if (origPrefix < 0) {
        return buildError("原前缀长度不正确，支持 0-32 或点分十进制掩码")
    }
    if (newPrefix <= origPrefix || newPrefix > 32) {
        return buildError("新前缀长度需大于原前缀 /$origPrefix 且不超过 32")
    }
    val subnetCount = 1L shl (newPrefix - origPrefix)
    if (subnetCount > MAX_FLSM_SUBNETS) {
        return buildError("子网数量过多（$subnetCount 个），最多支持 $MAX_FLSM_SUBNETS 个，请减小划分粒度")
    }
    val ipInt = ipBytesToInt(bytes)
    val maskInt = prefixToMaskInt(origPrefix)
    val networkInt = ipInt and maskInt
    val step = 1L shl (32 - newPrefix)
    val subnets = ArrayList<SplitSubnetInfo>()
    for (i in 0 until subnetCount.toInt()) {
        val start = networkInt + i * step
        subnets.add(buildSubnetInfo(i + 1, start, newPrefix, -1))
    }
    var summary = "${intToIpText(networkInt)}/$origPrefix 等长划分为 $subnetCount 个子网（每个 /$newPrefix）"
    if (ipInt != networkInt) {
        summary += "\n输入地址已自动对齐到网络地址"
    }
    return SplitResult(subnets, summary, "")
}

private class HostsDemand(val demandIndex: Int, val hosts: Int, val prefix: Int)

private fun parseHostsDemands(hostsText: String): List<HostsDemand>? {
    val trimmed = hostsText.trim()
    if (trimmed.isEmpty()) {
        return null
    }
    val parts = trimmed.split(Regex("[,，\\s]+"))
    val demands = ArrayList<HostsDemand>()
    for (part in parts) {
        if (part.isEmpty()) {
            continue
        }
        if (demands.size >= MAX_VLSM_SUBNETS) {
            return null
        }
        var allDigits = true
        for (ch in part) {
            if (ch < '0' || ch > '9') {
                allDigits = false
                break
            }
        }
        if (!allDigits) {
            return null
        }
        val hostsLong = part.toLongOrNull(10)
        if (hostsLong == null || hostsLong < 1 || hostsLong > 16777214) {
            return null
        }
        val hosts = hostsLong.toInt()
        // /31（点对点）与 /32（单主机）无需扣除网络地址和广播地址
        val needed = if (hosts <= 2) hosts else hosts + 2
        var blockSize = 1
        while (blockSize < needed) {
            blockSize *= 2
        }
        val prefix = 32 - log2(blockSize.toDouble()).toInt()
        demands.add(HostsDemand(demands.size + 1, hosts, prefix))
    }
    if (demands.isEmpty()) {
        return null
    }
    return demands
}

fun buildVlsmSubnets(netText: String, origMaskText: String, hostsText: String): SplitResult {
    val bytes = parseIpToBytes(netText)
    if (bytes.size != 4) {
        return buildError("网络地址格式不正确，请输入如 192.168.1.0")
    }
    val origPrefix = parseMaskToPrefix(origMaskText)
    if (origPrefix < 0) {
        return buildError("原前缀长度不正确，支持 0-32 或点分十进制掩码")
    }
    val demands = parseHostsDemands(hostsText)
    if (demands == null) {
        return buildError("主机数格式不正确，请输入 1-16777214 之间的数字，最多 $MAX_VLSM_SUBNETS 组，逗号分隔")
    }
    val sortedDemands = demands.toMutableList()
    sortedDemands.sortByDescending { it.hosts }
    val ipInt = ipBytesToInt(bytes)
    val maskInt = prefixToMaskInt(origPrefix)
    val networkInt = ipInt and maskInt
    val broadcastLimit = networkInt or (maskInt.inv() and 0xFFFFFFFFL)
    var cursor = networkInt
    val subnets = ArrayList<SplitSubnetInfo>()
    for (demand in sortedDemands) {
        val blockSize = 1L shl (32 - demand.prefix)
        val aligned = if (cursor % blockSize == 0L) {
            cursor
        } else {
            (cursor / blockSize + 1) * blockSize
        }
        if (aligned + blockSize - 1 > broadcastLimit) {
            return buildError("地址空间不足：第 ${demand.demandIndex} 组（需 ${demand.hosts} 台）超出 " +
                "${intToIpText(networkInt)}/$origPrefix 范围")
        }
        subnets.add(buildSubnetInfo(subnets.size + 1, aligned, demand.prefix, demand.hosts))
        cursor = aligned + blockSize
    }
    var summary = "${intToIpText(networkInt)}/$origPrefix 按主机数需求划分为 ${subnets.size} 个子网（从大到小依次分配）"
    val lastUsable = if (origPrefix >= 31) broadcastLimit else broadcastLimit - 1
    if (cursor <= lastUsable) {
        summary += "\n剩余可用空间：${intToIpText(cursor)} ~ ${intToIpText(lastUsable)}"
    } else {
        summary += "\n地址空间已全部分配"
    }
    return SplitResult(subnets, summary, "")
}
