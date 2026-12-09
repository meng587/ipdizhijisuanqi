package com.zmc.ipsubnetcalculator.model

import android.util.Log
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.OkHttpClient
import okhttp3.Request
import org.json.JSONObject
import java.io.File
import java.io.IOException
import java.util.concurrent.TimeUnit

data class AppUpdateInfo(
    val versionName: String,
    val releaseNotes: String,
    val apkUrl: String,
    val apkSizeBytes: Long
)

private const val TAG = "AppUpdate"

private val updateClient = OkHttpClient.Builder()
    .connectTimeout(10, TimeUnit.SECONDS)
    .readTimeout(20, TimeUnit.SECONDS)
    .build()

private val downloadClient = OkHttpClient.Builder()
    .connectTimeout(10, TimeUnit.SECONDS)
    .readTimeout(60, TimeUnit.SECONDS)
    .build()

/** 比较版本号（如 "1.9.1"），latest 大于 current 返回正数 */
fun compareVersions(latest: String, current: String): Int {
    val a = latest.split('.').map { it.toIntOrNull() ?: 0 }
    val b = current.split('.').map { it.toIntOrNull() ?: 0 }
    val n = maxOf(a.size, b.size)
    for (i in 0 until n) {
        val x = a.getOrElse(i) { 0 }
        val y = b.getOrElse(i) { 0 }
        if (x != y) {
            return x - y
        }
    }
    return 0
}

/** 查询 GitHub 最新 Release 信息，失败抛 IOException */
suspend fun fetchLatestRelease(): AppUpdateInfo {
    return withContext(Dispatchers.IO) {
        val url = "https://api.github.com/repos/meng587/ipdizhijisuanqi/releases/latest"
        Log.i(TAG, "check update request")
        val request = Request.Builder()
            .url(url)
            .header("Accept", "application/vnd.github+json")
            .build()
        updateClient.newCall(request).execute().use { resp ->
            if (!resp.isSuccessful) {
                throw IOException("服务返回 ${resp.code}")
            }
            val body = resp.body?.string() ?: ""
            val raw = JSONObject(body)
            val versionName = raw.optString("tag_name").removePrefix("v").trim()
            if (versionName.isEmpty()) {
                throw IOException("未获取到版本号")
            }
            var apkUrl = ""
            var apkSize = 0L
            val assets = raw.optJSONArray("assets")
            if (assets != null) {
                for (i in 0 until assets.length()) {
                    val asset = assets.optJSONObject(i) ?: continue
                    val name = asset.optString("name", "")
                    if (name.endsWith(".apk")) {
                        apkUrl = asset.optString("browser_download_url", "")
                        apkSize = asset.optLong("size", 0L)
                        break
                    }
                }
            }
            if (apkUrl.isEmpty()) {
                throw IOException("最新版本未提供 APK 安装包")
            }
            AppUpdateInfo(
                versionName = versionName,
                releaseNotes = raw.optString("body", ""),
                apkUrl = apkUrl,
                apkSizeBytes = apkSize
            )
        }
    }
}

/** 下载 APK 到 destFile，onProgress(已下载字节, 总字节) 回调进度，失败抛 IOException */
suspend fun downloadApk(url: String, destFile: File, onProgress: (Long, Long) -> Unit) {
    return withContext(Dispatchers.IO) {
        destFile.parentFile?.mkdirs()
        val request = Request.Builder().url(url).build()
        downloadClient.newCall(request).execute().use { resp ->
            if (!resp.isSuccessful) {
                throw IOException("下载失败：服务返回 ${resp.code}")
            }
            val body = resp.body ?: throw IOException("下载失败：响应为空")
            val total = body.contentLength()
            var downloaded = 0L
            destFile.outputStream().use { out ->
                body.byteStream().use { input ->
                    val buffer = ByteArray(64 * 1024)
                    while (true) {
                        val read = input.read(buffer)
                        if (read < 0) {
                            break
                        }
                        out.write(buffer, 0, read)
                        downloaded += read
                        onProgress(downloaded, total)
                    }
                }
            }
            if (downloaded <= 0) {
                destFile.delete()
                throw IOException("下载失败：文件内容为空")
            }
        }
    }
}
