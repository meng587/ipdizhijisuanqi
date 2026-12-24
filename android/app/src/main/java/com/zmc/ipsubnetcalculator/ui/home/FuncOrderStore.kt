package com.zmc.ipsubnetcalculator.ui.home

import android.content.Context

/** 功能卡片顺序持久化（对应鸿蒙版 FuncOrderStore.ets） */
object FuncOrderStore {
    private const val PREFS_NAME = "func_order_store"
    private const val KEY_ORDER = "func_order"
    private val DEFAULT_ORDER = listOf(0, 1, 2, 8, 6, 3, 4, 5, 7, 15, 9, 10, 11, 12, 13, 14)

    fun load(context: Context): List<Int> {
        val raw = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_ORDER, null) ?: return DEFAULT_ORDER
        val saved = raw.split(",").mapNotNull { it.trim().toIntOrNull() }
        if (saved.isEmpty()) {
            return DEFAULT_ORDER
        }
        val merged = mutableListOf<Int>()
        for (id in saved) {
            if (DEFAULT_ORDER.contains(id) && !merged.contains(id)) {
                merged.add(id)
            }
        }
        for (id in DEFAULT_ORDER) {
            if (!merged.contains(id)) {
                merged.add(id)
            }
        }
        return merged
    }

    fun save(context: Context, order: List<Int>) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_ORDER, order.joinToString(","))
            .apply()
    }
}
