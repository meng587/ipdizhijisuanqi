package com.zmc.ipsubnetcalculator.ui.home

import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Refresh
import androidx.compose.material.icons.outlined.SystemUpdate
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.FileProvider
import com.zmc.ipsubnetcalculator.R
import com.zmc.ipsubnetcalculator.model.AppUpdateInfo
import com.zmc.ipsubnetcalculator.model.compareVersions
import com.zmc.ipsubnetcalculator.model.downloadApk
import com.zmc.ipsubnetcalculator.model.fetchLatestRelease
import com.zmc.ipsubnetcalculator.ui.Haptics
import com.zmc.ipsubnetcalculator.ui.components.ScrollDeltaReporter
import com.zmc.ipsubnetcalculator.ui.theme.LocalAppColors
import kotlinx.coroutines.launch
import java.io.File

private const val ABOUT_DESC =
    "IP 地址计算器是一款网络工具，计算与转换在本地完成，网络测试功能需联网使用。\n\n" +
        "· IPv4 子网计算：网络/广播地址、子网掩码与反掩码、可用主机范围、地址类别与二进制\n" +
        "· IPv6 子网计算：压缩/完整格式、IP 与前缀二进制、地址类型\n" +
        "· 子网划分：等长划分与按主机数 VLSM 自动规划，逐个子网列出范围与可用数\n" +
        "· 进制转换：2/8/10/16/32/36 进制互转\n" +
        "· 端口扫描 / Telnet / TCP Ping：连通性与延迟测试\n" +
        "· WoL 唤醒：发送 Wake-on-LAN 魔包远程唤醒局域网设备\n" +
        "· 局域网扫描：并发探测局域网在线设备\n" +
        "· IP 查询：多数据源归属地比对\n" +
        "· 域名解析：A / AAAA 记录查询\n" +
        "· HTTP 测试：发送自定义 HTTP(S) 请求，查看状态码、响应头与响应体\n" +
        "· UDP 测试：向目标主机发送 UDP 报文并等待回包\n" +
        "· 数值转换：数据容量、带宽速率与文本编码（Hex / Unicode / Base64 / URL）互转\n" +
        "· 证书查询：TLS/SSL 证书详情查询，含主题、签发者、有效期、SAN 与 SHA 指纹\n" +
        "· Whois 查询：查询域名 / IP / ASN 注册信息，支持自动转介\n" +
        "· MAC 厂商查询：离线 IEEE OUI 数据库（5 万+ 条）查询网卡厂商\n" +
        "· 结果一键复制、操作体感反馈"

/** 主页关于页（对应鸿蒙 Index.ets Swiper 第 4 页）：应用信息 + 检查更新 + 打赏 */
@Composable
fun AboutPage(onScrollDelta: (Int) -> Unit) {
    val c = LocalAppColors.current
    val view = LocalView.current
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    val versionName = remember {
        try {
            val pm = context.packageManager
            if (Build.VERSION.SDK_INT >= 33) {
                pm.getPackageInfo(context.packageName, PackageManager.PackageInfoFlags.of(0)).versionName ?: ""
            } else {
                @Suppress("DEPRECATION")
                pm.getPackageInfo(context.packageName, 0).versionName ?: ""
            }
        } catch (error: Exception) {
            ""
        }
    }

    var checkState by remember { mutableStateOf("idle") }
    var updateInfo by remember { mutableStateOf<AppUpdateInfo?>(null) }
    var checkError by remember { mutableStateOf("") }
    var downloadProgress by remember { mutableFloatStateOf(-1f) }
    var downloadError by remember { mutableStateOf("") }
    var apkFile by remember { mutableStateOf<File?>(null) }

    fun checkUpdate() {
        checkState = "checking"
        checkError = ""
        scope.launch {
            try {
                val info = fetchLatestRelease()
                updateInfo = info
                checkState = if (compareVersions(info.versionName, versionName) > 0) "available" else "uptodate"
            } catch (error: Exception) {
                checkError = error.message ?: "网络异常"
                checkState = "failed"
            }
        }
    }

    fun installApk(file: File) {
        val uri = FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", file)
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        try {
            context.startActivity(intent)
        } catch (error: Exception) {
            downloadError = "无法启动安装：${error.message ?: ""}"
        }
    }

    fun startDownload(info: AppUpdateInfo) {
        downloadError = ""
        downloadProgress = 0f
        val dir = context.getExternalFilesDir(null) ?: context.filesDir
        val target = File(dir, "updates/ipsubnetcalculator-${info.versionName}.apk")
        scope.launch {
            try {
                downloadApk(info.apkUrl, target) { done, total ->
                    downloadProgress = if (total > 0) done.toFloat() / total else -2f
                }
                apkFile = target
                installApk(target)
            } catch (error: Exception) {
                downloadError = "下载失败：${error.message ?: ""}"
                downloadProgress = -1f
            }
        }
    }

    val scrollState = rememberScrollState()
    ScrollDeltaReporter(scrollState = scrollState, onScrollDelta = onScrollDelta)

    ThemePickerCard()

    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(scrollState)
            .padding(start = 16.dp, end = 16.dp, top = 20.dp, bottom = 108.dp)
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(16.dp))
                .background(c.cardBg)
                .border(1.dp, c.cardBorder, RoundedCornerShape(16.dp))
                .padding(20.dp),
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            Image(
                painter = painterResource(R.drawable.ic_launcher_foreground),
                contentDescription = null,
                modifier = Modifier
                    .size(72.dp)
                    .clip(RoundedCornerShape(18.dp))
                    .background(c.inputBg)
            )
            Text(
                text = "IP 地址计算器",
                fontSize = 18.sp,
                fontWeight = FontWeight.Bold,
                color = c.textPrimary,
                modifier = Modifier.padding(top = 14.dp)
            )
            Text(
                text = "版本 $versionName",
                fontSize = 12.sp,
                color = c.textSecondary,
                modifier = Modifier.padding(top = 4.dp)
            )
            HorizontalDivider(
                modifier = Modifier.padding(top = 18.dp, bottom = 18.dp),
                color = c.divider
            )
            Text(
                text = ABOUT_DESC,
                fontSize = 13.sp,
                lineHeight = 22.sp,
                color = c.textSecondary
            )
        }

        UpdateCard(
            versionName = versionName,
            checkState = checkState,
            updateInfo = updateInfo,
            checkError = checkError,
            downloadProgress = downloadProgress,
            downloadError = downloadError,
            apkFile = apkFile,
            onCheck = {
                Haptics.tick(view)
                checkUpdate()
            },
            onUpdate = { info ->
                Haptics.tick(view)
                startDownload(info)
            },
            onInstall = { file ->
                Haptics.tick(view)
                installApk(file)
            }
        )

        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 12.dp)
                .clip(RoundedCornerShape(16.dp))
                .background(c.cardBg)
                .border(1.dp, c.cardBorder, RoundedCornerShape(16.dp))
                .padding(20.dp),
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            Text(
                text = "打赏支持",
                fontSize = 15.sp,
                fontWeight = FontWeight.Bold,
                color = c.textPrimary,
                modifier = Modifier.fillMaxWidth()
            )
            Text(
                text = "如果本应用对您有帮助，欢迎请作者喝杯咖啡",
                fontSize = 12.sp,
                color = c.textSecondary,
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 4.dp)
            )
            Row(
                modifier = Modifier.padding(top = 16.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Column(horizontalAlignment = Alignment.CenterHorizontally) {
                    Image(
                        painter = painterResource(R.drawable.qr_wechat),
                        contentDescription = null,
                        contentScale = ContentScale.Fit,
                        modifier = Modifier
                            .size(124.dp)
                            .clip(RoundedCornerShape(12.dp))
                            .background(c.inputBg)
                            .padding(6.dp)
                    )
                    Text(
                        text = "微信打赏",
                        fontSize = 12.sp,
                        color = c.textSecondary,
                        modifier = Modifier.padding(top = 8.dp)
                    )
                }
                Spacer(modifier = Modifier.size(16.dp))
                Column(horizontalAlignment = Alignment.CenterHorizontally) {
                    Image(
                        painter = painterResource(R.drawable.qr_alipay),
                        contentDescription = null,
                        contentScale = ContentScale.Fit,
                        modifier = Modifier
                            .size(124.dp)
                            .clip(RoundedCornerShape(12.dp))
                            .background(c.inputBg)
                            .padding(6.dp)
                    )
                    Text(
                        text = "支付宝打赏",
                        fontSize = 12.sp,
                        color = c.textSecondary,
                        modifier = Modifier.padding(top = 8.dp)
                    )
                }
            }
        }
        Spacer(modifier = Modifier.size(12.dp))
    }
}

/** 检查更新卡片：检查 → 提示新版本 → 下载（进度）→ 安装 */
@Composable
private fun UpdateCard(
    versionName: String,
    checkState: String,
    updateInfo: AppUpdateInfo?,
    checkError: String,
    downloadProgress: Float,
    downloadError: String,
    apkFile: File?,
    onCheck: () -> Unit,
    onUpdate: (AppUpdateInfo) -> Unit,
    onInstall: (File) -> Unit
) {
    val c = LocalAppColors.current
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .padding(top = 12.dp)
            .clip(RoundedCornerShape(16.dp))
            .background(c.cardBg)
            .border(1.dp, c.cardBorder, RoundedCornerShape(16.dp))
            .padding(20.dp)
    ) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Icon(
                imageVector = Icons.Outlined.SystemUpdate,
                contentDescription = null,
                tint = c.primary,
                modifier = Modifier.size(20.dp)
            )
            Text(
                text = "检查更新",
                fontSize = 15.sp,
                fontWeight = FontWeight.Bold,
                color = c.textPrimary,
                modifier = Modifier.padding(start = 8.dp)
            )
            Spacer(modifier = Modifier.weight(1f))
            when (checkState) {
                "checking" -> {
                    CircularProgressIndicator(
                        color = c.primary,
                        strokeWidth = 2.dp,
                        modifier = Modifier.size(18.dp)
                    )
                }
                "idle", "failed" -> {
                    UpdateTextButton(
                        text = if (checkState == "failed") "重试" else "检查更新",
                        onClick = onCheck
                    )
                }
            }
        }
        Text(
            text = "当前版本 v$versionName",
            fontSize = 12.sp,
            color = c.textSecondary,
            modifier = Modifier.padding(top = 6.dp)
        )
        when (checkState) {
            "checking" -> {
                Text(
                    text = "正在检查更新…",
                    fontSize = 13.sp,
                    color = c.textSecondary,
                    modifier = Modifier.padding(top = 10.dp)
                )
            }
            "uptodate" -> {
                Text(
                    text = "已是最新版本",
                    fontSize = 13.sp,
                    color = c.successText,
                    modifier = Modifier.padding(top = 10.dp)
                )
            }
            "failed" -> {
                Text(
                    text = "检查更新失败：$checkError",
                    fontSize = 13.sp,
                    color = c.errorText,
                    modifier = Modifier.padding(top = 10.dp)
                )
            }
            "available" -> {
                val info = updateInfo
                if (info != null) {
                    Text(
                        text = "发现新版本 v${info.versionName}",
                        fontSize = 13.sp,
                        fontWeight = FontWeight.Bold,
                        color = c.warnText,
                        modifier = Modifier.padding(top = 10.dp)
                    )
                    if (info.apkSizeBytes > 0) {
                        Text(
                            text = "安装包大小 ${formatSize(info.apkSizeBytes)}",
                            fontSize = 12.sp,
                            color = c.textSecondary,
                            modifier = Modifier.padding(top = 4.dp)
                        )
                    }
                    if (downloadProgress >= 0f) {
                        if (downloadProgress >= 1f) {
                            Text(
                                text = "下载完成",
                                fontSize = 13.sp,
                                color = c.successText,
                                modifier = Modifier.padding(top = 8.dp)
                            )
                        } else {
                            LinearProgressIndicator(
                                progress = { downloadProgress },
                                color = c.primary,
                                trackColor = c.sliderTrack,
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(top = 10.dp)
                            )
                            Text(
                                text = "下载中 ${(downloadProgress * 100).toInt()}%",
                                fontSize = 12.sp,
                                color = c.textSecondary,
                                modifier = Modifier.padding(top = 6.dp)
                            )
                        }
                    } else {
                        UpdateFilledButton(
                            text = "立即更新",
                            onClick = { onUpdate(info) }
                        )
                    }
                    if (downloadError.isNotEmpty()) {
                        Text(
                            text = downloadError,
                            fontSize = 12.sp,
                            color = c.errorText,
                            modifier = Modifier.padding(top = 8.dp)
                        )
                    }
                    if (apkFile != null && downloadProgress >= 1f) {
                        UpdateFilledButton(
                            text = "安装更新",
                            onClick = { onInstall(apkFile) }
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun UpdateTextButton(text: String, onClick: () -> Unit) {
    val c = LocalAppColors.current
    Row(
        modifier = Modifier
            .clip(RoundedCornerShape(14.dp))
            .background(c.primarySoft)
            .clickable { onClick() }
            .padding(horizontal = 12.dp, vertical = 6.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Icon(
            imageVector = Icons.Outlined.Refresh,
            contentDescription = null,
            tint = c.primary,
            modifier = Modifier.size(14.dp)
        )
        Text(
            text = text,
            fontSize = 13.sp,
            color = c.primary,
            modifier = Modifier.padding(start = 4.dp)
        )
    }
}

@Composable
private fun UpdateFilledButton(text: String, onClick: () -> Unit) {
    val c = LocalAppColors.current
    Box(
        modifier = Modifier
            .padding(top = 12.dp)
            .clip(RoundedCornerShape(12.dp))
            .background(c.primary)
            .clickable { onClick() }
            .padding(horizontal = 20.dp, vertical = 10.dp),
        contentAlignment = Alignment.Center
    ) {
        Text(
            text = text,
            fontSize = 14.sp,
            fontWeight = FontWeight.Bold,
            color = c.onPrimary
        )
    }
}

private fun formatSize(bytes: Long): String {
    val mb = bytes / (1024.0 * 1024.0)
    return if (mb >= 1) {
        String.format("%.1f MB", mb)
    } else {
        String.format("%d KB", bytes / 1024)
    }
}
