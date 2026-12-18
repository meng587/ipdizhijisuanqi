package com.zmc.ipsubnetcalculator.model

/** 移植自 HarmonyOS InputSanitizer.ets */

fun normalizeHalfWidth(raw: String): String {
    val result = StringBuilder(raw.length)
    for (ch in raw) {
        val code = ch.code
        result.append(
            when {
                code in 0xFF10..0xFF19 -> (code - 0xFF10 + 0x30).toChar()
                code in 0xFF21..0xFF3A -> (code - 0xFF21 + 0x41).toChar()
                code in 0xFF41..0xFF5A -> (code - 0xFF41 + 0x61).toChar()
                code == 0xFF1A -> ':'
                code == 0xFF0E || code == 0x3002 -> '.'
                else -> ch
            }
        )
    }
    return result.toString()
}

private fun keepAllowedChars(raw: String, allowedChars: String): String {
    val result = StringBuilder(raw.length)
    for (ch in raw) {
        if (allowedChars.indexOf(ch) >= 0) {
            result.append(ch)
        }
    }
    return result.toString()
}

fun sanitizeIpV4Text(raw: String): String =
    keepAllowedChars(normalizeHalfWidth(raw), "0123456789.")

fun sanitizeIpV6Text(raw: String): String =
    keepAllowedChars(normalizeHalfWidth(raw), "0123456789abcdefABCDEF:")

fun sanitizeDigitsText(raw: String): String =
    keepAllowedChars(normalizeHalfWidth(raw), "0123456789")

fun sanitizeHexDigitsText(raw: String): String =
    keepAllowedChars(normalizeHalfWidth(raw), "0123456789abcdefABCDEF")

fun sanitizeBase32DigitsText(raw: String): String =
    keepAllowedChars(normalizeHalfWidth(raw), "0123456789abcdefghijklmnopqrstuvABCDEFGHIJKLMNOPQRSTUV")

fun sanitizeBase36DigitsText(raw: String): String =
    keepAllowedChars(normalizeHalfWidth(raw), "0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ")

private fun isAllDigits(text: String): Boolean {
    if (text.isEmpty()) {
        return false
    }
    for (ch in text) {
        if (ch < '0' || ch > '9') {
            return false
        }
    }
    return true
}

fun validateIpInput(text: String): String {
    val trimmed = text.trim()
    if (trimmed.isEmpty()) {
        return ""
    }
    val parts = trimmed.split('.')
    if (parts.size > 4) {
        return "IP 地址最多 4 段"
    }
    for (i in parts.indices) {
        val part = parts[i]
        if (part.isEmpty()) {
            if (i == parts.size - 1) {
                continue
            }
            return "IP 段不能为空"
        }
        if (part.length > 3 || !isAllDigits(part)) {
            return "每段数值 0-255"
        }
        val value = part.toIntOrNull(10)
        if (value == null || value > 255) {
            return "每段数值 0-255"
        }
    }
    return ""
}

fun validateCompleteIp(text: String): String {
    val trimmed = text.trim()
    if (trimmed.isEmpty()) {
        return "请输入主机地址"
    }
    val parts = trimmed.split('.')
    if (parts.size != 4) {
        return "IP 地址需为 4 段，如 192.168.1.10"
    }
    for (part in parts) {
        if (part.isEmpty() || part.length > 3 || !isAllDigits(part)) {
            return "IP 每段需为 0-255 的数字"
        }
        val value = part.toIntOrNull(10)
        if (value == null || value < 0 || value > 255) {
            return "IP 每段需为 0-255 的数字"
        }
    }
    return ""
}

fun validatePortInput(text: String): String {
    if (text.isEmpty()) {
        return ""
    }
    if (!isAllDigits(text)) {
        return "端口范围 1-65535"
    }
    val value = text.toIntOrNull(10)
    if (value == null || value < 1 || value > 65535) {
        return "端口范围 1-65535"
    }
    return ""
}

fun validateCountInput(text: String, maxCount: Int): String {
    if (text.isEmpty()) {
        return ""
    }
    if (!isAllDigits(text)) {
        return "次数范围 1-$maxCount"
    }
    val value = text.toIntOrNull(10)
    if (value == null || value < 1 || value > maxCount) {
        return "次数范围 1-$maxCount"
    }
    return ""
}

fun sanitizeDomainText(raw: String): String =
    keepAllowedChars(normalizeHalfWidth(raw),
        "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.-")

fun validateDomainInput(text: String): String {
    val trimmed = text.trim()
    if (trimmed.isEmpty()) {
        return ""
    }
    if (trimmed.length > 253) {
        return "域名最长 253 字符"
    }
    val labels = trimmed.split('.')
    for (i in labels.indices) {
        val label = labels[i]
        if (label.isEmpty()) {
            if (i == labels.size - 1) {
                continue
            }
            return "域名的每段不能为空"
        }
        if (label.length > 63) {
            return "域名每段最长 63 字符"
        }
        if (label.startsWith("-") || label.endsWith("-")) {
            return "域名每段不能以 - 开头或结尾"
        }
    }
    return ""
}

fun validateCompleteDomain(text: String): String {
    val trimmed = text.trim()
    if (trimmed.isEmpty()) {
        return "请输入域名"
    }
    if (trimmed.length > 253) {
        return "域名最长 253 字符"
    }
    val labels = trimmed.split('.')
    if (labels.size < 2) {
        return "域名需至少两段，如 www.example.com"
    }
    for (label in labels) {
        if (label.isEmpty()) {
            return "域名格式不正确"
        }
        if (label.length > 63) {
            return "域名每段最长 63 字符"
        }
        if (label.startsWith("-") || label.endsWith("-")) {
            return "域名每段不能以 - 开头或结尾"
        }
    }
    return ""
}

fun sanitizeHostText(raw: String): String =
    keepAllowedChars(normalizeHalfWidth(raw), "0123456789abcdefABCDEF.:")

fun validateHostInput(text: String): String {
    val trimmed = text.trim()
    if (trimmed.isEmpty()) {
        return ""
    }
    if (trimmed.contains(':')) {
        return validateIpV6Input(trimmed)
    }
    return validateIpInput(trimmed)
}

private fun validateIpV6Input(text: String): String {
    val parts = text.split(':')
    if (parts.size > 10) {
        return "IPv6 地址段数超限"
    }
    var emptyCount = 0
    for (part in parts) {
        if (part.isEmpty()) {
            emptyCount++
            if (emptyCount > 2) {
                return "IPv6 格式不正确"
            }
            continue
        }
        if (part.length > 4) {
            return "IPv6 每段最多 4 位十六进制"
        }
    }
    return ""
}

fun validateCompleteHost(text: String): String {
    val trimmed = text.trim()
    if (trimmed.isEmpty()) {
        return "请输入主机地址"
    }
    if (trimmed.contains(':')) {
        if (parseIpv6ToBigInt(trimmed) == null) {
            return "IPv6 地址格式不正确，如 240e:e9a:100::35"
        }
        return ""
    }
    return validateCompleteIp(trimmed)
}

fun sanitizeMacText(raw: String): String =
    keepAllowedChars(normalizeHalfWidth(raw), "0123456789abcdefABCDEF:-")

fun validateMacInput(text: String): String {
    val trimmed = text.trim()
    if (trimmed.isEmpty()) {
        return ""
    }
    val hexOnly = keepAllowedChars(trimmed, "0123456789abcdefABCDEF")
    if (hexOnly.length > 12) {
        return "MAC 地址为 12 位十六进制（6 组）"
    }
    return ""
}

fun validateCompleteMac(text: String): String {
    val trimmed = text.trim()
    if (trimmed.isEmpty()) {
        return "请输入 MAC 地址"
    }
    val hexBuilder = StringBuilder()
    for (ch in trimmed) {
        if (ch == ':' || ch == '-') {
            continue
        }
        if ("0123456789abcdefABCDEF".indexOf(ch) < 0) {
            return "MAC 地址含非法字符"
        }
        hexBuilder.append(ch)
    }
    if (hexBuilder.length != 12) {
        return "MAC 地址需为 12 位十六进制，如 AA:BB:CC:DD:EE:FF"
    }
    return ""
}

fun parseMacBytes(text: String): IntArray {
    val hexOnly = StringBuilder()
    for (ch in text) {
        if (ch != ':' && ch != '-') {
            hexOnly.append(ch)
        }
    }
    val bytes = IntArray(6)
    for (i in 0..5) {
        bytes[i] = hexOnly.toString().substring(i * 2, i * 2 + 2).toInt(16)
    }
    return bytes
}
