package com.zmc.ipsubnetcalculator.model

/** 移植自 HarmonyOS Ipv4Subnet.ets */

fun parseIpToBytes(ipText: String): IntArray {
    val parts = ipText.trim().split('.')
    if (parts.size != 4) {
        return IntArray(0)
    }
    val bytes = IntArray(4)
    for (i in parts.indices) {
        val seg = parts[i]
        if (seg.isEmpty() || seg.length > 3) {
            return IntArray(0)
        }
        var allDigits = true
        for (ch in seg) {
            if (ch < '0' || ch > '9') {
                allDigits = false
                break
            }
        }
        if (!allDigits) {
            return IntArray(0)
        }
        val num = seg.toInt(10)
        if (num < 0 || num > 255) {
            return IntArray(0)
        }
        bytes[i] = num
    }
    return bytes
}

fun ipBytesToInt(bytes: IntArray): Long {
    return ((bytes[0].toLong() * 16777216L) + (bytes[1].toLong() * 65536L)
        + (bytes[2].toLong() * 256L) + bytes[3].toLong()) and 0xFFFFFFFFL
}

fun intToIpText(value: Long): String {
    val a = (value / 16777216L) % 256L
    val b = (value / 65536L) % 256L
    val c = (value / 256L) % 256L
    val d = value % 256L
    return "$a.$b.$c.$d"
}

fun prefixToMaskInt(prefix: Int): Long {
    if (prefix <= 0) {
        return 0L
    }
    return (0xFFFFFFFFL shl (32 - prefix)) and 0xFFFFFFFFL
}

fun intToBinaryText(value: Long): String {
    val result = StringBuilder()
    for (octet in 0..3) {
        if (octet > 0) {
            result.append('.')
        }
        val byteVal = ((value shr ((3 - octet) * 8)) and 0xFFL).toInt()
        for (bit in 7 downTo 0) {
            result.append((byteVal shr bit) and 1)
        }
    }
    return result.toString()
}

fun parseMaskToPrefix(maskText: String): Int {
    val trimmed = maskText.trim()
    if (trimmed.isEmpty()) {
        return -1
    }
    if (trimmed.contains('.')) {
        val bytes = parseIpToBytes(trimmed)
        if (bytes.size != 4) {
            return -1
        }
        val maskInt = ipBytesToInt(bytes)
        val inverted = (maskInt.inv()) and 0xFFFFFFFFL
        if (inverted != 0L && ((inverted + 1) and inverted) != 0L) {
            return -1
        }
        var prefix = 0
        var rest = maskInt
        while (rest != 0L) {
            prefix += (rest and 1L).toInt()
            rest = rest ushr 1
        }
        return prefix
    }
    var cidrText = trimmed
    if (cidrText.startsWith("/")) {
        cidrText = cidrText.substring(1)
    }
    if (cidrText.isEmpty() || cidrText.length > 2) {
        return -1
    }
    var allDigits = true
    for (ch in cidrText) {
        if (ch < '0' || ch > '9') {
            allDigits = false
            break
        }
    }
    if (!allDigits) {
        return -1
    }
    val prefix = cidrText.toInt(10)
    if (prefix < 0 || prefix > 32) {
        return -1
    }
    return prefix
}

fun getIpCategory(firstByte: Int): String {
    if (firstByte == 127) {
        return "A 类（环回地址）"
    }
    if (firstByte in 1..126) {
        return "A 类"
    }
    if (firstByte in 128..191) {
        return "B 类"
    }
    if (firstByte in 192..223) {
        return "C 类"
    }
    if (firstByte in 224..239) {
        return "D 类（组播）"
    }
    if (firstByte in 240..255) {
        return "E 类（实验保留）"
    }
    return "保留（本网络）"
}

fun getIpUsage(bytes: IntArray): String {
    if (bytes[0] == 0) {
        return "本网络地址（0.0.0.0/8，RFC 1122）"
    }
    if (bytes[0] == 10) {
        return "私有地址（RFC 1918）"
    }
    if (bytes[0] == 172 && bytes[1] in 16..31) {
        return "私有地址（RFC 1918）"
    }
    if (bytes[0] == 192 && bytes[1] == 168) {
        return "私有地址（RFC 1918）"
    }
    if (bytes[0] == 127) {
        return "环回地址（127.0.0.0/8）"
    }
    if (bytes[0] == 169 && bytes[1] == 254) {
        return "链路本地地址（Link-Local）"
    }
    if (bytes[0] == 100 && bytes[1] in 64..127) {
        return "运营商级 NAT 地址（RFC 6598）"
    }
    if (bytes[0] in 224..239) {
        return "组播地址（224.0.0.0/4）"
    }
    if (bytes[0] >= 240) {
        return "保留地址（240.0.0.0/4，含受限广播）"
    }
    return "公网地址"
}
