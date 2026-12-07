package com.zmc.ipsubnetcalculator.model

import android.content.Context
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject

/** 移植自 HarmonyOS WolDeviceStore.ets */

class WolDevice(var name: String, var mac: String, var host: String, var port: Int)

private const val STORE_NAME = "wol_devices"
private const val KEY_DEVICES = "devices"
private const val MAX_DEVICE_COUNT = 20

class WolDeviceStore {
    companion object {
        suspend fun loadDevices(context: Context): MutableList<WolDevice> {
            return withContext(Dispatchers.IO) {
                val store = context.getSharedPreferences(STORE_NAME, Context.MODE_PRIVATE)
                val raw = store.getString(KEY_DEVICES, "") ?: ""
                val devices = ArrayList<WolDevice>()
                if (raw.isEmpty()) {
                    return@withContext devices
                }
                try {
                    val parsed = JSONArray(raw)
                    for (i in 0 until parsed.length()) {
                        val item = parsed.optJSONObject(i) ?: continue
                        val nameVal = item.opt("name")
                        val macVal = item.opt("mac")
                        val hostVal = item.opt("host")
                        val portVal = item.opt("port")
                        if (nameVal !is String || macVal !is String ||
                            hostVal !is String || portVal !is Number) {
                            continue
                        }
                        devices.add(WolDevice(nameVal, macVal, hostVal, portVal.toInt()))
                    }
                } catch (error: Exception) {
                    return@withContext ArrayList<WolDevice>()
                }
                devices
            }
        }

        suspend fun saveDevices(context: Context, devices: List<WolDevice>) {
            withContext(Dispatchers.IO) {
                val store = context.getSharedPreferences(STORE_NAME, Context.MODE_PRIVATE)
                val arr = JSONArray()
                for (device in devices) {
                    arr.put(JSONObject()
                        .put("name", device.name)
                        .put("mac", device.mac)
                        .put("host", device.host)
                        .put("port", device.port))
                }
                store.edit().putString(KEY_DEVICES, arr.toString()).commit()
            }
        }
    }
}
