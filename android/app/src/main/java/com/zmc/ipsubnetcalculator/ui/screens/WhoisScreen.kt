package com.zmc.ipsubnetcalculator.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.ContentCopy
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.zmc.ipsubnetcalculator.model.WhoisClient
import com.zmc.ipsubnetcalculator.model.sanitizeDomainText
import com.zmc.ipsubnetcalculator.ui.CopyFeedback
import com.zmc.ipsubnetcalculator.ui.components.AppTextField
import com.zmc.ipsubnetcalculator.ui.components.ErrorRowArea
import com.zmc.ipsubnetcalculator.ui.components.PanelScaffold
import com.zmc.ipsubnetcalculator.ui.components.SectionLabel
import com.zmc.ipsubnetcalculator.ui.rememberPerformCopy
import com.zmc.ipsubnetcalculator.ui.theme.LocalAppColors
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.launch

/** 移植自 HarmonyOS WhoisPanel.ets（Whois 查询） */
@Composable
fun WhoisScreen(onBack: () -> Unit) {
    val c = LocalAppColors.current
    val performCopy = rememberPerformCopy()
    val scope = rememberCoroutineScope()

    var whoisQueryText by remember { mutableStateOf("") }
    var whoisServerText by remember { mutableStateOf("") }
    var whoisRunning by remember { mutableStateOf(false) }
    var whoisResultText by remember { mutableStateOf("") }
    var hasResult by remember { mutableStateOf(false) }
    var errorText by remember { mutableStateOf("") }
    val whoisClient = remember { WhoisClient() }
    var whoisCancelled by remember { mutableStateOf(false) }

    fun setError(message: String) {
        errorText = message
    }

    fun cancelWhois() {
        whoisCancelled = true
        whoisClient.cancel()
        whoisRunning = false
    }

    DisposableEffect(Unit) {
        onDispose {
            cancelWhois()
        }
    }

    fun handleQueryChange(text: String) {
        whoisQueryText = text
    }

    fun handleServerChange(text: String) {
        whoisServerText = sanitizeDomainText(text)
    }

    fun copyResult() {
        if (whoisResultText.isEmpty()) {
            return
        }
        val feedback = CopyFeedback()
        performCopy(feedback, "whois_all", whoisResultText, -1f, -1f)
    }

    fun startLookup() {
        if (whoisRunning) {
            return
        }
        val query = whoisQueryText.trim()
        if (query.isEmpty()) {
            setError("请输入要查询的域名、IP 或 ASN")
            return
        }
        errorText = ""
        whoisCancelled = false
        whoisRunning = true
        hasResult = false
        scope.launch {
            try {
                val text = whoisClient.lookup(query, whoisServerText)
                whoisRunning = false
                if (whoisCancelled) {
                    return@launch
                }
                val trimmed = text.trim()
                if (trimmed.isEmpty()) {
                    setError("查询结果为空，请检查查询对象或更换 Whois 服务器")
                    return@launch
                }
                whoisResultText = trimmed
                hasResult = true
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                whoisRunning = false
                if (whoisCancelled) {
                    return@launch
                }
                setError("查询失败：${e.message}")
            }
        }
    }

    PanelScaffold(title = "Whois 查询", onBack = onBack) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(16.dp))
                .background(c.cardBg)
                .border(1.dp, c.cardBorder, RoundedCornerShape(16.dp))
                .padding(12.dp)
        ) {
            SectionLabel(labelText = "查询对象")
            AppTextField(
                value = whoisQueryText,
                onValueChange = { text -> handleQueryChange(text) },
                placeholder = "例如 example.com / 8.8.8.8 / AS4134",
                modifier = Modifier.padding(top = 6.dp)
            )
            SectionLabel(labelText = "Whois 服务器（可选）")
            AppTextField(
                value = whoisServerText,
                onValueChange = { text -> handleServerChange(text) },
                placeholder = "默认 whois.iana.org，支持自动转介",
                modifier = Modifier.padding(top = 6.dp)
            )
        }
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 14.dp)
                .height(48.dp)
                .clip(RoundedCornerShape(24.dp))
                .background(Brush.linearGradient(listOf(c.gradientStart, c.gradientEnd)))
                .clickable(enabled = !whoisRunning) { startLookup() },
            contentAlignment = Alignment.Center
        ) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                if (whoisRunning) {
                    CircularProgressIndicator(
                        modifier = Modifier.size(18.dp),
                        color = Color.White,
                        strokeWidth = 2.dp
                    )
                }
                Text(
                    text = if (whoisRunning) "查询中…" else "开始查询",
                    fontSize = 16.sp,
                    fontWeight = FontWeight.Medium,
                    color = Color.White
                )
            }
        }
        ErrorRowArea(errorText = errorText)
        if (hasResult) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 12.dp)
                    .clip(RoundedCornerShape(16.dp))
                    .background(c.cardBg)
                    .border(1.dp, c.cardBorder, RoundedCornerShape(16.dp))
                    .padding(12.dp)
            ) {
                Row(modifier = Modifier.fillMaxWidth()) {
                    Text(
                        text = "查询结果",
                        fontSize = 14.sp,
                        fontWeight = FontWeight.Bold,
                        color = c.textPrimary,
                        modifier = Modifier.weight(1f)
                    )
                    Row(
                        modifier = Modifier
                            .clip(RoundedCornerShape(8.dp))
                            .clickable { copyResult() },
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(4.dp)
                    ) {
                        Icon(
                            imageVector = Icons.Outlined.ContentCopy,
                            contentDescription = null,
                            tint = c.primary,
                            modifier = Modifier.size(13.dp)
                        )
                        Text(
                            text = "复制全部",
                            fontSize = 13.sp,
                            color = c.primary
                        )
                    }
                }
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 8.dp)
                        .height(420.dp)
                        .clip(RoundedCornerShape(12.dp))
                        .background(Color(0xFF1C1C1E))
                        .padding(10.dp)
                ) {
                    Column(
                        modifier = Modifier
                            .fillMaxSize()
                            .verticalScroll(rememberScrollState())
                    ) {
                        Text(
                            text = whoisResultText,
                            fontSize = 12.sp,
                            fontFamily = FontFamily.Monospace,
                            color = c.textPrimary
                        )
                    }
                }
            }
        }
    }
}
