package com.zmc.ipsubnetcalculator.model

import java.math.BigInteger

/** 移植自 HarmonyOS Ipv6Subnet.ets */

private const val HEX_DIGITS = "0123456789abcdef"

private fun isHexGroup(group: String): Boolean {
    if (group.isEmpty() || group.length > 4) {
        return false
    }
    for (ch in group) {
        if (HEX_DIGITS.indexOf(ch) < 0) {
            return false
        }
    }
    return true
}

private fun splitGroups(part: String): List<String> {
    if (part.isEmpty()) {
        return emptyList()
    }
    return part.split(':')
}

fun parseIpv6ToBigInt(text: String): BigInteger? {
    var addrText = text.trim().lowercase()
    if (addrText.isEmpty()) {
        return null
    }
    if (addrText.contains('.')) {
        val lastColonPos = addrText.lastIndexOf(':')
        if (lastColonPos < 0) {
            return null
        }
        val v4Part = addrText.substring(lastColonPos + 1)
        val bytes = parseIpToBytes(v4Part)
        if (bytes.size != 4) {
            return null
        }
        val highGroup = ((bytes[0] shl 8) or bytes[1]) and 0xFFFF
        val lowGroup = ((bytes[2] shl 8) or bytes[3]) and 0xFFFF
        addrText = addrText.substring(0, lastColonPos + 1) +
            highGroup.toString(16) + ":" + lowGroup.toString(16)
    }
    val dcIndex = addrText.indexOf("::")
    var headPart = addrText
    var tailPart = ""
    var hasDc = false
    if (dcIndex >= 0) {
        if (addrText.indexOf("::", dcIndex + 1) >= 0) {
            return null
        }
        hasDc = true
        headPart = addrText.substring(0, dcIndex)
        tailPart = addrText.substring(dcIndex + 2)
    }
    val headGroups = splitGroups(headPart)
    val tailGroups = splitGroups(tailPart)
    for (group in headGroups) {
        if (!isHexGroup(group)) {
            return null
        }
    }
    for (group in tailGroups) {
        if (!isHexGroup(group)) {
            return null
        }
    }
    val totalGroups = headGroups.size + tailGroups.size
    var missingGroups = 0
    if (hasDc) {
        missingGroups = 8 - totalGroups
        if (missingGroups < 1) {
            return null
        }
    } else if (totalGroups != 8) {
        return null
    }
    var result = BigInteger.ZERO
    for (group in headGroups) {
        result = result.shiftLeft(16).or(BigInteger.valueOf(group.toInt(16).toLong()))
    }
    repeat(missingGroups) {
        result = result.shiftLeft(16)
    }
    for (group in tailGroups) {
        result = result.shiftLeft(16).or(BigInteger.valueOf(group.toInt(16).toLong()))
    }
    return result
}

private fun toGroups(value: BigInteger): IntArray {
    val groupVals = IntArray(8)
    var rest = value
    for (i in 7 downTo 0) {
        groupVals[i] = rest.and(BigInteger.valueOf(0xFFFFL)).toInt()
        rest = rest.shiftRight(16)
    }
    return groupVals
}

private fun padHex4(groupVal: Int): String {
    var s = groupVal.toString(16)
    while (s.length < 4) {
        s = "0$s"
    }
    return s
}

fun bigIntToFullIpv6(value: BigInteger): String {
    val groupVals = toGroups(value)
    val parts = ArrayList<String>(8)
    for (groupVal in groupVals) {
        parts.add(padHex4(groupVal))
    }
    return parts.joinToString(":")
}

fun bigIntToCompressedIpv6(value: BigInteger): String {
    val groupVals = toGroups(value)
    var bestStart = -1
    var bestLen = 1
    var i = 0
    while (i < 8) {
        if (groupVals[i] == 0) {
            var j = i
            while (j < 8 && groupVals[j] == 0) {
                j++
            }
            if (j - i > bestLen) {
                bestLen = j - i
                bestStart = i
            }
            i = j
        } else {
            i++
        }
    }
    val hexGroups = ArrayList<String>(8)
    for (k in 0..7) {
        hexGroups.add(groupVals[k].toString(16))
    }
    if (bestStart < 0) {
        return hexGroups.joinToString(":")
    }
    val headText = hexGroups.subList(0, bestStart).joinToString(":")
    val tailText = hexGroups.subList(bestStart + bestLen, 8).joinToString(":")
    if (headText.isEmpty() && tailText.isEmpty()) {
        return "::"
    }
    if (headText.isEmpty()) {
        return "::$tailText"
    }
    if (tailText.isEmpty()) {
        return "$headText::"
    }
    return "$headText::$tailText"
}

fun parseIpv6Prefix(text: String): Int {
    var prefixText = text.trim()
    if (prefixText.startsWith("/")) {
        prefixText = prefixText.substring(1)
    }
    if (prefixText.isEmpty() || prefixText.length > 3) {
        return -1
    }
    var allDigits = true
    for (ch in prefixText) {
        if (ch < '0' || ch > '9') {
            allDigits = false
            break
        }
    }
    if (!allDigits) {
        return -1
    }
    val prefix = prefixText.toInt(10)
    if (prefix < 0 || prefix > 128) {
        return -1
    }
    return prefix
}

fun getIpv6Type(value: BigInteger): String {
    if (value.signum() == 0) {
        return "未指定地址 (::)"
    }
    if (value == BigInteger.ONE) {
        return "环回地址 (::1)"
    }
    if (value.shiftRight(96) == BigInteger.valueOf(0xFFFFL)) {
        return "IPv4 映射地址 (::ffff:0:0/96)"
    }
    if (value.shiftRight(96) == BigInteger.valueOf(0x64FF9BL)) {
        return "NAT64 转换地址 (64:ff9b::/96)"
    }
    if (value.shiftRight(96) == BigInteger.valueOf(0x20010DB8L)) {
        return "文档保留地址 (2001:db8::/32)"
    }
    if (value.shiftRight(112) == BigInteger.valueOf(0x2002L)) {
        return "6to4 隧道地址 (2002::/16)"
    }
    if (value.shiftRight(118) == BigInteger.valueOf(0x3FAL)) {
        return "链路本地地址 (fe80::/10)"
    }
    if (value.shiftRight(121) == BigInteger.valueOf(0x7EL)) {
        return "唯一本地地址 (fc00::/7)"
    }
    if (value.shiftRight(120) == BigInteger.valueOf(0xFFL)) {
        return "组播地址 (ff00::/8)"
    }
    if (value.shiftRight(125) == BigInteger.ONE) {
        return "全球单播地址 (2000::/3)"
    }
    return "保留地址"
}
