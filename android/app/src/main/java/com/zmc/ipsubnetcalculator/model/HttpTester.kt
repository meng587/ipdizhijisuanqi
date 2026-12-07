package com.zmc.ipsubnetcalculator.model

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.Call
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import okhttp3.Response
import org.json.JSONArray
import org.json.JSONObject
import java.util.concurrent.TimeUnit

/** 移植自 HarmonyOS HttpTester.ets */

private const val MAX_BODY_LENGTH = 65536

data class HttpResultInfo(val status: Int, val elapsedMs: Long, val headerText: String, val bodyText: String)

class HttpTester {
    @Volatile
    private var current: Call? = null

    fun isRunning(): Boolean {
        return this.current !== null
    }

    fun cancel() {
        val request = this.current
        this.current = null
        if (request !== null) {
            request.cancel()
        }
    }

    suspend fun sendRequest(url: String, method: String, headers: Map<String, String>, body: String,
        timeoutMs: Int): HttpResultInfo {
        this.cancel()
        val client = OkHttpClient.Builder()
            .connectTimeout(timeoutMs.toLong(), TimeUnit.MILLISECONDS)
            .readTimeout(timeoutMs.toLong(), TimeUnit.MILLISECONDS)
            .build()
        val builder = Request.Builder().url(url)
        for ((key, value) in headers) {
            builder.header(key, value)
        }
        if (method == "POST" || method == "PUT") {
            builder.method(method, body.toRequestBody(null))
        } else {
            builder.method(method, null)
        }
        val request = builder.build()
        val call = client.newCall(request)
        this.current = call
        val startMs = System.currentTimeMillis()
        try {
            val response = withContext(Dispatchers.IO) { call.execute() }
            response.use {
                val elapsedMs = System.currentTimeMillis() - startMs
                val cancelled = this.current !== call
                this.current = null
                if (cancelled) {
                    throw Exception("请求已取消")
                }
                var bodyText = it.body?.string() ?: ""
                if (bodyText.length > MAX_BODY_LENGTH) {
                    bodyText = "${bodyText.substring(0, MAX_BODY_LENGTH)}\n…(响应体已截断至 64KB)"
                }
                var headerText = ""
                try {
                    headerText = headerTextOf(it)
                } catch (error: Exception) {
                    headerText = ""
                }
                return HttpResultInfo(it.code, elapsedMs, headerText, bodyText)
            }
        } catch (error: Exception) {
            if (this.current === call) {
                this.current = null
                call.cancel()
            }
            throw Exception(error.message)
        }
    }

    private fun headerTextOf(response: Response): String {
        val headerJson = JSONObject()
        for (name in response.headers.names()) {
            val values = response.headers.values(name)
            if (values.size == 1) {
                headerJson.put(name, values[0])
            } else {
                val array = JSONArray()
                for (value in values) {
                    array.put(value)
                }
                headerJson.put(name, array)
            }
        }
        return headerJson.toString(2)
    }
}
