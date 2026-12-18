package com.zmc.ipsubnetcalculator.model

import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

/**
 * 使用 spec/model-vectors/vectors.json 对安卓版模型层做回归校验。
 * 向量与鸿蒙版共用（鸿蒙侧见 entry/src/test/ModelVectors.test.ets）。
 * 运行：cd android && ./gradlew :app:testDebugUnitTest
 */
class ModelVectorsTest {
    private val vectors: JSONObject = loadVectors()
    private var checked: Int = 0
    private val failures: MutableList<String> = ArrayList()

    private fun loadVectors(): JSONObject {
        val candidates = listOf(
            "../../spec/model-vectors/vectors.json",
            "../../../spec/model-vectors/vectors.json",
            "spec/model-vectors/vectors.json"
        )
        for (path in candidates) {
            val file = File(path)
            if (file.isFile) {
                return JSONObject(file.readText(Charsets.UTF_8))
            }
        }
        throw IllegalStateException("未找到 spec/model-vectors/vectors.json")
    }

    private fun check(name: String, expected: Any?, actual: Any?) {
        checked++
        if (expected != actual) {
            failures.add("$name: expected $expected, got $actual")
        }
    }

    private fun ipBytes(text: String): List<Int>? {
        val bytes = parseIpToBytes(text)
        return if (bytes.size == 4) bytes.toList() else null
    }

    private fun subnetLines(array: JSONArray): List<String> {
        val lines = ArrayList<String>()
        for (i in 0 until array.length()) {
            val o = array.getJSONObject(i)
            lines.add("${o.getString("cidr")}|${o.getString("mask")}|${o.getString("range")}|" +
                "${o.getString("broadcast")}|${o.getInt("usable")}|${o.getInt("hostsNeeded")}")
        }
        return lines
    }

    private fun resultLines(result: SplitResult): List<String> {
        val lines = ArrayList<String>()
        for (s in result.subnets) {
            lines.add("${s.cidrText}|${s.maskText}|${s.rangeText}|${s.broadcastText}|${s.usableCount}|${s.hostsNeeded}")
        }
        return lines
    }

    @Test
    fun ipv4Vectors() {
        val ipv4 = vectors.getJSONObject("ipv4")
        val parse = ipv4.getJSONArray("parse")
        for (i in 0 until parse.length()) {
            val c = parse.getJSONObject(i)
            val expected = if (c.isNull("bytes")) null else {
                val arr = c.getJSONArray("bytes")
                (0 until arr.length()).map { arr.getInt(it) }
            }
            check("ipv4.parse(${c.getString("input")})", expected, ipBytes(c.getString("input")))
        }
        val maskToPrefix = ipv4.getJSONArray("maskToPrefix")
        for (i in 0 until maskToPrefix.length()) {
            val c = maskToPrefix.getJSONObject(i)
            check("ipv4.parseMaskToPrefix(${c.getString("input")})", c.getInt("prefix"),
                parseMaskToPrefix(c.getString("input")))
        }
        val prefixToMask = ipv4.getJSONArray("prefixToMask")
        for (i in 0 until prefixToMask.length()) {
            val c = prefixToMask.getJSONObject(i)
            check("ipv4.prefixToMaskInt(${c.getInt("prefix")})", c.getString("mask"),
                intToIpText(prefixToMaskInt(c.getInt("prefix"))))
        }
        val binary = ipv4.getJSONArray("binary")
        for (i in 0 until binary.length()) {
            val c = binary.getJSONObject(i)
            check("ipv4.intToBinaryText(${c.getString("input")})", c.getString("text"),
                intToBinaryText(ipBytesToInt(parseIpToBytes(c.getString("input")))))
        }
        val category = ipv4.getJSONArray("category")
        for (i in 0 until category.length()) {
            val c = category.getJSONObject(i)
            check("ipv4.getIpCategory(${c.getInt("first")})", c.getString("text"), getIpCategory(c.getInt("first")))
        }
        val usage = ipv4.getJSONArray("usage")
        for (i in 0 until usage.length()) {
            val c = usage.getJSONObject(i)
            check("ipv4.getIpUsage(${c.getString("ip")})", c.getString("text"),
                getIpUsage(parseIpToBytes(c.getString("ip"))))
        }
        assertTrue(failures.joinToString("\n"), failures.isEmpty())
    }

    @Test
    fun ipv6Vectors() {
        val ipv6 = vectors.getJSONObject("ipv6")
        val valid = ipv6.getJSONArray("valid")
        for (i in 0 until valid.length()) {
            val c = valid.getJSONObject(i)
            val input = c.getString("input")
            val value = parseIpv6ToBigInt(input)
            check("ipv6.parse($input) != null", true, value != null)
            if (value != null) {
                check("ipv6.full($input)", c.getString("full"), bigIntToFullIpv6(value))
                check("ipv6.compressed($input)", c.getString("compressed"), bigIntToCompressedIpv6(value))
                check("ipv6.type($input)", c.getString("type"), getIpv6Type(value))
            }
        }
        val invalid = ipv6.getJSONArray("invalid")
        for (i in 0 until invalid.length()) {
            val input = invalid.getString(i)
            check("ipv6.parseInvalid($input)", null, parseIpv6ToBigInt(input))
        }
        val prefix = ipv6.getJSONArray("prefix")
        for (i in 0 until prefix.length()) {
            val c = prefix.getJSONObject(i)
            check("ipv6.parseIpv6Prefix(${c.getString("input")})", c.getInt("prefix"),
                parseIpv6Prefix(c.getString("input")))
        }
        assertTrue(failures.joinToString("\n"), failures.isEmpty())
    }

    @Test
    fun splitVectors() {
        val split = vectors.getJSONObject("split")
        val flsm = split.getJSONArray("flsm")
        for (i in 0 until flsm.length()) {
            val c = flsm.getJSONObject(i)
            val name = "split.flsm(${c.getString("net")}/${c.getString("origMask")} -> /${c.getInt("newPrefix")})"
            val r = buildFlsmSubnets(c.getString("net"), c.getString("origMask"), c.getInt("newPrefix"))
            check("$name.error", "", r.errorText)
            check("$name.summary", c.getString("summary"), r.summaryText)
            check("$name.subnets", subnetLines(c.getJSONArray("subnets")), resultLines(r))
        }
        val flsmErrors = split.getJSONArray("flsmErrors")
        for (i in 0 until flsmErrors.length()) {
            val c = flsmErrors.getJSONObject(i)
            check("split.flsmError(${c.getString("net")},${c.getString("origMask")},${c.getInt("newPrefix")})",
                c.getString("error"),
                buildFlsmSubnets(c.getString("net"), c.getString("origMask"), c.getInt("newPrefix")).errorText)
        }
        val vlsm = split.getJSONArray("vlsm")
        for (i in 0 until vlsm.length()) {
            val c = vlsm.getJSONObject(i)
            val name = "split.vlsm(${c.getString("net")},${c.getString("hosts")})"
            val r = buildVlsmSubnets(c.getString("net"), c.getString("origMask"), c.getString("hosts"))
            check("$name.error", "", r.errorText)
            check("$name.summary", c.getString("summary"), r.summaryText)
            check("$name.subnets", subnetLines(c.getJSONArray("subnets")), resultLines(r))
        }
        val vlsmErrors = split.getJSONArray("vlsmErrors")
        for (i in 0 until vlsmErrors.length()) {
            val c = vlsmErrors.getJSONObject(i)
            check("split.vlsmError(${c.getString("net")},${c.getString("hosts")})", c.getString("error"),
                buildVlsmSubnets(c.getString("net"), c.getString("origMask"), c.getString("hosts")).errorText)
        }
        assertTrue(failures.joinToString("\n"), failures.isEmpty())
    }

    @Test
    fun sanitizerVectors() {
        val s = vectors.getJSONObject("sanitizer")
        fun pairs(key: String, fn: (String) -> String) {
            val arr = s.getJSONArray(key)
            for (i in 0 until arr.length()) {
                val c = arr.getJSONObject(i)
                check("sanitizer.$key(${c.getString("input")})", c.getString("output"), fn(c.getString("input")))
            }
        }
        pairs("normalize") { normalizeHalfWidth(it) }
        pairs("sanitizeIpV4") { sanitizeIpV4Text(it) }
        pairs("sanitizeIpV6") { sanitizeIpV6Text(it) }
        pairs("sanitizeDigits") { sanitizeDigitsText(it) }
        pairs("sanitizeHex") { sanitizeHexDigitsText(it) }
        pairs("sanitizeDomain") { sanitizeDomainText(it) }

        fun errors(key: String, fn: (String) -> String) {
            val arr = s.getJSONArray(key)
            for (i in 0 until arr.length()) {
                val c = arr.getJSONObject(i)
                check("sanitizer.$key(${c.getString("text")})", c.getString("error"), fn(c.getString("text")))
            }
        }
        errors("validateIp") { validateIpInput(it) }
        errors("validateCompleteIp") { validateCompleteIp(it) }
        errors("validatePort") { validatePortInput(it) }
        val counts = s.getJSONArray("validateCount")
        for (i in 0 until counts.length()) {
            val c = counts.getJSONObject(i)
            check("sanitizer.validateCount(${c.getString("text")},${c.getInt("max")})", c.getString("error"),
                validateCountInput(c.getString("text"), c.getInt("max")))
        }
        errors("validateHost") { validateHostInput(it) }
        errors("validateCompleteHost") { validateCompleteHost(it) }
        errors("validateDomain") { validateDomainInput(it) }
        errors("validateCompleteDomain") { validateCompleteDomain(it) }
        errors("validateMacInput") { validateMacInput(it) }
        errors("validateCompleteMac") { validateCompleteMac(it) }
        val macBytes = s.getJSONArray("parseMacBytes")
        for (i in 0 until macBytes.length()) {
            val c = macBytes.getJSONObject(i)
            val arr = c.getJSONArray("bytes")
            val expected = (0 until arr.length()).map { arr.getInt(it) }
            check("sanitizer.parseMacBytes(${c.getString("text")})", expected,
                parseMacBytes(c.getString("text")).toList())
        }
        assertTrue(failures.joinToString("\n"), failures.isEmpty())
    }

    @Test
    fun baseConvertVectors() {
        val arr = vectors.getJSONObject("baseConvert").getJSONArray("parse")
        for (i in 0 until arr.length()) {
            val c = arr.getJSONObject(i)
            val expected = if (c.isNull("value")) null else c.getString("value")
            val actual = parseNumberInBase(c.getString("text"), c.getInt("base"))?.toString()
            check("baseConvert.parseNumberInBase(${c.getString("text")},${c.getInt("base")})", expected, actual)
        }
        assertTrue(failures.joinToString("\n"), failures.isEmpty())
    }

    @Test
    fun allVectorsExecuted() {
        // 触发前面所有分组执行一次，保证单一入口下也能得到完整校验结果
        ipv4Vectors()
        ipv6Vectors()
        splitVectors()
        sanitizerVectors()
        baseConvertVectors()
        assertEquals("向量校验失败", 0, failures.size)
        assertTrue("应执行超过 200 项校验，实际 $checked", checked > 200)
    }
}