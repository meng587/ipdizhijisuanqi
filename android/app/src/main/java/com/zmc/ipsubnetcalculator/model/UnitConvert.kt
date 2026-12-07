package com.zmc.ipsubnetcalculator.model

import android.util.Base64
import java.math.BigDecimal
import java.math.MathContext

/** 移植自 HarmonyOS UnitConvert.ets */

data class DataUnitItem(val unitId: String, val unitLabel: String, val bitsPerUnit: Long)

val STORAGE_UNIT_LIST: List<DataUnitItem> = listOf(
    DataUnitItem("bit", "bit", 1),
    DataUnitItem("byte", "B（字节）", 8),
    DataUnitItem("kb", "KB（1000 进制）", 8L * 1000),
    DataUnitItem("kib", "KiB（1024 进制）", 8L * 1024),
    DataUnitItem("mb", "MB", 8L * 1000 * 1000),
    DataUnitItem("mib", "MiB", 8L * 1024 * 1024),
    DataUnitItem("gb", "GB", 8L * 1000 * 1000 * 1000),
    DataUnitItem("gib", "GiB", 8L * 1024 * 1024 * 1024),
    DataUnitItem("tb", "TB", 8L * 1000 * 1000 * 1000 * 1000),
    DataUnitItem("tib", "TiB", 8L * 1024 * 1024 * 1024 * 1024),
    DataUnitItem("pb", "PB", 8L * 1000 * 1000 * 1000 * 1000 * 1000),
    DataUnitItem("pib", "PiB", 8L * 1024 * 1024 * 1024 * 1024 * 1024)
)

val RATE_UNIT_LIST: List<DataUnitItem> = listOf(
    DataUnitItem("bps", "bps", 1),
    DataUnitItem("kbps", "Kbps", 1000),
    DataUnitItem("mbps", "Mbps", 1000L * 1000),
    DataUnitItem("gbps", "Gbps", 1000L * 1000 * 1000),
    DataUnitItem("tbps", "Tbps", 1000L * 1000 * 1000 * 1000)
)

fun parseDecimalValue(text: String): Double? {
    val trimmed = text.trim()
    if (trimmed.isEmpty()) {
        return null
    }
    var dotSeen = false
    for (i in trimmed.indices) {
        val ch = trimmed[i]
        if (ch == '.') {
            if (dotSeen || i == 0 || i == trimmed.length - 1) {
                return null
            }
            dotSeen = true
            continue
        }
        if (ch < '0' || ch > '9') {
            return null
        }
    }
    val value = trimmed.toDouble()
    if (value.isNaN() || value < 0) {
        return null
    }
    return value
}

private fun jsNumberToString(value: Double): String {
    if (value == 0.0) {
        return "0"
    }
    if (value < 0) {
        return "-" + jsNumberToString(-value)
    }
    if (value.isInfinite()) {
        return "Infinity"
    }
    var shortest = BigDecimal(value, MathContext(17))
    for (precision in 1..17) {
        val candidate = BigDecimal(value, MathContext(precision))
        if (candidate.toDouble() == value) {
            shortest = candidate
            break
        }
    }
    shortest = shortest.stripTrailingZeros()
    val plain = shortest.toPlainString()
    var digits: String
    var n: Int
    val dotIndex = plain.indexOf('.')
    if (dotIndex < 0) {
        digits = plain
        n = plain.length
    } else {
        val intPart = plain.substring(0, dotIndex)
        val fracPart = plain.substring(dotIndex + 1)
        if (intPart == "0") {
            var zeros = 0
            while (zeros < fracPart.length && fracPart[zeros] == '0') {
                zeros++
            }
            digits = fracPart.substring(zeros)
            n = -zeros
        } else {
            digits = intPart + fracPart
            n = intPart.length
        }
    }
    val k = digits.length
    return when {
        k <= n && n <= 21 -> digits + "0".repeat(n - k)
        0 < n && n <= 21 && n < k -> digits.substring(0, n) + "." + digits.substring(n)
        -6 < n && n <= 0 -> "0." + "0".repeat(-n) + digits
        else -> {
            val exponent = n - 1
            val exponentText = if (exponent >= 0) "+$exponent" else "$exponent"
            if (k == 1) {
                "${digits}e$exponentText"
            } else {
                "${digits[0]}.${digits.substring(1)}e$exponentText"
            }
        }
    }
}

fun formatConvNumber(value: Double): String {
    if (value.isNaN() || value.isInfinite()) {
        return "—"
    }
    if (value == 0.0) {
        return "0"
    }
    val rounded = BigDecimal(value, MathContext(12)).toDouble()
    return jsNumberToString(rounded)
}

fun sanitizeDecimalText(raw: String): String {
    val result = StringBuilder()
    var dotSeen = false
    val normalized = raw
    for (ch in normalized) {
        if (ch >= '0' && ch <= '9') {
            result.append(ch)
            continue
        }
        if (ch == '.' && !dotSeen) {
            dotSeen = true
            result.append(ch)
        }
    }
    return result.toString()
}

fun utf8BytesOf(text: String): ByteArray {
    return text.toByteArray(Charsets.UTF_8)
}

fun bytesToHexPairs(bytes: ByteArray): String {
    val result = StringBuilder()
    for (i in bytes.indices) {
        if (i > 0) {
            if (i % 16 == 0) {
                result.append('\n')
            } else {
                result.append(' ')
            }
        }
        val hex = (bytes[i].toInt() and 0xFF).toString(16).uppercase()
        result.append(if (hex.length < 2) "0$hex" else hex)
    }
    return result.toString()
}

fun bytesToDecimalList(bytes: ByteArray): String {
    val result = StringBuilder()
    for (i in bytes.indices) {
        if (i > 0) {
            result.append(' ')
        }
        result.append((bytes[i].toInt() and 0xFF).toString())
    }
    return result.toString()
}

fun codePointsText(text: String): String {
    val result = StringBuilder()
    var index = 0
    while (index < text.length) {
        val code = text[index].code
        var point = code
        if (code >= 0xD800 && code <= 0xDBFF && index + 1 < text.length) {
            val next = text[index + 1].code
            if (next >= 0xDC00 && next <= 0xDFFF) {
                point = (code - 0xD800) * 0x400 + (next - 0xDC00) + 0x10000
                index++
            }
        }
        if (result.isNotEmpty()) {
            result.append(' ')
        }
        val hex = point.toString(16).uppercase()
        val padded = if (hex.length < 4) "0".repeat(4 - hex.length) + hex else hex
        result.append("U+").append(padded)
        index++
    }
    return result.toString()
}

fun base64OfText(text: String): String {
    return Base64.encodeToString(utf8BytesOf(text), Base64.NO_WRAP)
}

fun urlEncodedOf(text: String): String {
    val result = StringBuilder()
    for (byte in text.toByteArray(Charsets.UTF_8)) {
        val ch = (byte.toInt() and 0xFF).toChar()
        if (ch in 'A'..'Z' || ch in 'a'..'z' || ch in '0'..'9' ||
            ch == '-' || ch == '_' || ch == '.' || ch == '!' || ch == '~' ||
            ch == '*' || ch == '\'' || ch == '(' || ch == ')') {
            result.append(ch)
        } else {
            result.append('%')
            result.append(String.format("%02X", byte.toInt() and 0xFF))
        }
    }
    return result.toString()
}
