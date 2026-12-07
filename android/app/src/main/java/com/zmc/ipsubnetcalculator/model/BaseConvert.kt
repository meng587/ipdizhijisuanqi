package com.zmc.ipsubnetcalculator.model

import java.math.BigInteger

/** 移植自 HarmonyOS BaseConvert.ets */

fun parseNumberInBase(text: String, base: Int): BigInteger? {
    val trimmed = text.trim().lowercase()
    if (trimmed.isEmpty()) {
        return null
    }
    val digitSet = "0123456789abcdefghijklmnopqrstuvwxyz".substring(0, base)
    for (ch in trimmed) {
        if (digitSet.indexOf(ch) < 0) {
            return null
        }
    }
    return try {
        BigInteger(trimmed, base)
    } catch (e: NumberFormatException) {
        null
    }
}
