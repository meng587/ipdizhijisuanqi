package com.zmc.ipsubnetcalculator.model

import android.content.Context
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Deferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.async
import kotlinx.coroutines.withContext
import java.util.concurrent.ConcurrentHashMap

/** 移植自 HarmonyOS MacOuiStore.ets */

class MacLookupResult(val vendor: String, val blockType: String)

// 回退精简表：assets/oui.txt 缺失或解析失败时使用
private val FALLBACK_ENTRIES = listOf(
    "00000C|Cisco Systems, Inc",
    "00001A|Juniper Networks",
    "0000F0|Samsung Electronics Co.,Ltd",
    "0001B3|Shenzhen Fujike Cable co,.Ltd",
    "000255|ASENSARIA CO., LTD.",
    "000272|Hewlett Packard",
    "0003BA|Cisco Systems, Inc",
    "0004AC|Extreme Networks",
    "000569|Intel Corporate",
    "0007EB|Cisco Systems, Inc",
    "000928|Proxim, Inc.",
    "000C29|VMware, Inc.",
    "000E08|Cisco Systems, Inc",
    "000F1F|Cisco Systems, Inc",
    "00104B|Nokia Corporation",
    "001109|Cisco Systems, Inc",
    "0011BB|Gateway 2000",
    "001346|Cisco Systems, Inc",
    "001500|Huawei Technologies Co.,Ltd",
    "00155D|Microsoft Corporation",
    "0017FA|Apple, Inc.",
    "0018DE|Hewlett-Packard Company",
    "001A11|Google, Inc.",
    "001B44|Apple, Inc.",
    "001C23|Apple, Inc.",
    "001CB3|Apple, Inc.",
    "001E52|Cisco Systems, Inc",
    "001FF3|Apple, Inc.",
    "0021E9|Apple, Inc.",
    "00233A|Apple, Inc.",
    "002436|Apple, Inc.",
    "002500|Huawei Technologies Co.,Ltd",
    "00259D|Apple, Inc.",
    "0026B0|Apple, Inc.",
    "002710|Apple, Inc.",
    "002ECC|Apple, Inc.",
    "003065|Apple Computer, Inc.",
    "0050BA|Netgear",
    "00601D|IBM",
    "0071C6|Quanta Computer Inc.",
    "008048|Sony Corporation",
    "009027|Cisco Systems, Inc",
    "00A057|Zyxel Communications Corporation",
    "00C09F|Western Digital",
    "00D0B7|D-Link Corporation",
    "00E018|Netgear",
    "020000|Xerox Corporation",
    "080007|IBM",
    "080009|Hewlett-Packard Company",
    "08002B|Digital Equipment Corporation",
    "08005A|IBM",
    "081F71|Apple, Inc.",
    "0C4DEC|Huawei Device Co., Ltd.",
    "1006A7|Huawei Technologies Co.,Ltd",
    "105BDB|Hon Hai Precision Ind. Co.,Ltd.",
    "10DDB1|Sony Corporation",
    "14CFA5|Xiaomi Communications Co Ltd",
    "1831BF|BEIJING XIAOMI MOBILE SOFTWARE CO.,LTD",
    "18E2C2|Shenzhen Yunlink Technology Co,.Ltd",
    "1C6266|ARRIS Group, Inc.",
    "201605|Xiaomi Communications Co Ltd",
    "2405FF|Huawei Technologies Co.,Ltd",
    "245E1D|Shenzhen Mercury Communication Technologies Co.,Ltd.",
    "286C07|Xiaomi Communications Co Ltd",
    "2CAB00|TP-LINK TECHNOLOGIES CO.,LTD.",
    "30B65C|Apple, Inc.",
    "34237C|Huawei Technologies Co.,Ltd",
    "38F8D7|Shenzhen Skyworth Digital Technology Co., Ltd.",
    "3C22FB|Apple, Inc.",
    "403188|Xiaomi Communications Co Ltd",
    "44D8F2|Hon Hai Precision Ind. Co.,Ltd.",
    "485A3F|HUAWEI TECHNOLOGIES CO.,LTD",
    "4C1E81|Huawei Technologies Co.,Ltd",
    "502B73|Huawei Technologies Co.,Ltd",
    "5404A6|Apple, Inc.",
    "58442B|Shenzhen Skyworth Digital Technology Co., Ltd.",
    "5C6A80|Hon Hai Precision Ind. Co.,Ltd.",
    "6045BD|Apple, Inc.",
    "640980|Apple, Inc.",
    "68A86D|Apple, Inc.",
    "6C19C0|Intel Corporate",
    "70B3D5|IEEE Registration Authority",
    "747548|Apple, Inc.",
    "7811DC|TP-LINK TECHNOLOGIES CO.,LTD.",
    "7CB2A4|TP-LINK TECHNOLOGIES CO.,LTD.",
    "80E82D|Huawei Technologies Co.,Ltd",
    "84A8E4|Apple, Inc.",
    "8853D4|Apple, Inc.",
    "8C161D|Hangzhou Hikvision Digital Technology Co.,Ltd.",
    "90671B|Xiaomi Communications Co Ltd",
    "94B10C|Apple, Inc.",
    "9822EF|Hon Hai Precision Ind. Co.,Ltd.",
    "9C207B|Apple, Inc.",
    "A400C1|Apple, Inc.",
    "A4B197|Apple, Inc.",
    "A4C361|Apple, Inc.",
    "A4D18C|Apple, Inc.",
    "ACDE48000|IEEE Registration Authority",
    "B00CD6|Intel Corporate",
    "B0487A|TP-LINK TECHNOLOGIES CO.,LTD.",
    "B47C9C|Huawei Technologies Co.,Ltd",
    "B86714|HUAWEI TECHNOLOGIES CO.,LTD",
    "BC52B7|Apple, Inc.",
    "C0E7D0|Shenzhen Yunlink Technology Co,.Ltd",
    "C81479|Apple, Inc.",
    "CC08E0|Apple, Inc.",
    "D022BE|Apple, Inc.",
    "D4909C|Apple, Inc.",
    "DCEC7D|Apple, Inc.",
    "E0469A|Intel Corporate",
    "E0F847|Hangzhou Hikvision Digital Technology Co.,Ltd.",
    "E42B9C|Apple, Inc.",
    "E4CD0D|Huawei Technologies Co.,Ltd",
    "E8508B|Apple, Inc.",
    "EC102C|Huawei Technologies Co.,Ltd",
    "F0B47B|Huawei Technologies Co.,Ltd",
    "F4CE38|Xiaomi Communications Co Ltd",
    "F81EDF|HUAWEI TECHNOLOGIES CO.,LTD",
    "FC4596|Apple, Inc.",
    "FCC233|Amazon Technologies Inc."
)

class MacOuiStore private constructor() {
    companion object {
        private var instance: MacOuiStore? = null

        @JvmStatic
        @Synchronized
        fun getInstance(): MacOuiStore {
            return instance ?: MacOuiStore().also { instance = it }
        }
    }

    private val entries: MutableMap<String, String> = ConcurrentHashMap()
    @Volatile
    private var loaded: Boolean = false
    private val loadLock = Any()
    private var loading: Deferred<Boolean>? = null
    private val loadScope = CoroutineScope(SupervisorJob() + Dispatchers.IO)

    fun isLoaded(): Boolean {
        return loaded
    }

    suspend fun ensureLoaded(context: Context): Boolean {
        if (loaded) {
            return true
        }
        val deferred: Deferred<Boolean>
        synchronized(loadLock) {
            if (loaded) {
                return true
            }
            val existing = loading
            if (existing != null) {
                deferred = existing
            } else {
                val started = loadScope.async { load(context) }
                loading = started
                deferred = started
            }
        }
        return deferred.await()
    }

    private suspend fun load(context: Context): Boolean {
        return withContext(Dispatchers.IO) {
            var text = ""
            try {
                context.assets.open("oui.txt").bufferedReader(Charsets.UTF_8).use { reader ->
                    text = reader.readText()
                }
            } catch (error: Exception) {
                text = ""
            }
            val lines: List<String> = if (text.isNotEmpty()) text.split('\n') else FALLBACK_ENTRIES
            var parsedCount = 0
            for (rawLine in lines) {
                val line = rawLine.trim()
                if (line.isEmpty()) {
                    continue
                }
                val sep = line.indexOf('|')
                if (sep <= 0) {
                    continue
                }
                val prefix = line.substring(0, sep).uppercase()
                val vendor = line.substring(sep + 1).trim()
                val validLength = prefix.length == 6 || prefix.length == 7 || prefix.length == 9
                if (!validLength || vendor.isEmpty()) {
                    continue
                }
                entries[prefix] = vendor
                parsedCount++
            }
            loaded = parsedCount > 0
            loaded
        }
    }

    fun lookup(macText: String): MacLookupResult? {
        val hexBuilder = StringBuilder()
        for (ch in macText) {
            if (ch == ':' || ch == '-' || ch == '.') {
                continue
            }
            if ("0123456789abcdefABCDEF".indexOf(ch) < 0) {
                return null
            }
            hexBuilder.append(ch)
        }
        var hex = hexBuilder.toString()
        if (hex.length < 6) {
            return null
        }
        hex = hex.uppercase()
        val tryLengths = intArrayOf(9, 7, 6)
        val typeLabels = arrayOf("MA-S（36 位）", "MA-M（28 位）", "MA-L（24 位）")
        for (i in tryLengths.indices) {
            val length = tryLengths[i]
            if (hex.length < length) {
                continue
            }
            val vendor = entries[hex.substring(0, length)]
            if (vendor != null) {
                return MacLookupResult(vendor, typeLabels[i])
            }
        }
        return null
    }
}
