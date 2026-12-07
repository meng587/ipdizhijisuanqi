package com.zmc.ipsubnetcalculator.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.AddCircle
import androidx.compose.material.icons.filled.ContentCopy
import androidx.compose.material.icons.filled.RemoveCircle
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.TextField
import androidx.compose.material3.TextFieldDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.zmc.ipsubnetcalculator.model.HttpResultInfo
import com.zmc.ipsubnetcalculator.model.HttpTester
import com.zmc.ipsubnetcalculator.model.sanitizeDigitsText
import com.zmc.ipsubnetcalculator.ui.CopyFeedback
import com.zmc.ipsubnetcalculator.ui.Haptics
import com.zmc.ipsubnetcalculator.ui.components.AppTextField
import com.zmc.ipsubnetcalculator.ui.components.ErrorRowArea
import com.zmc.ipsubnetcalculator.ui.components.PanelScaffold
import com.zmc.ipsubnetcalculator.ui.components.SectionLabel
import com.zmc.ipsubnetcalculator.ui.rememberPerformCopy
import com.zmc.ipsubnetcalculator.ui.theme.LocalAppColors
import kotlinx.coroutines.launch

private data class HttpHeaderRow(val rowId: String, val key: String, val value: String)

private val HTTP_METHOD_LIST = listOf("GET", "HEAD", "POST", "PUT", "DELETE")

/** 移植自 HarmonyOS HttpPanel.ets（HTTP 测试） */
@Composable
fun HttpScreen(onBack: () -> Unit) {
    val c = LocalAppColors.current
    val view = LocalView.current
    val scope = rememberCoroutineScope()
    val performCopy = rememberPerformCopy()
    val httpTester = remember { HttpTester() }

    var httpUrlText by remember { mutableStateOf("https://") }
    var httpMethodIdx by remember { mutableIntStateOf(0) }
    var httpTimeoutText by remember { mutableStateOf("10000") }
    var httpBodyText by remember { mutableStateOf("") }
    var httpHeaderRows by remember { mutableStateOf(listOf(HttpHeaderRow("h0", "", ""))) }
    var httpRunning by remember { mutableStateOf(false) }
    var httpResult by remember { mutableStateOf<HttpResultInfo?>(null) }
    var errorText by remember { mutableStateOf("") }
    var httpCancelled by remember { mutableStateOf(false) }
    var headerRowSeq by remember { mutableIntStateOf(1) }

    fun cancelRequest() {
        httpCancelled = true
        httpTester.cancel()
        httpRunning = false
    }

    fun copyText(rowId: String, text: String) {
        performCopy(CopyFeedback(), rowId, text, -1f, -1f)
    }

    fun copyHttpHeaders() {
        val result = httpResult ?: return
        copyText("http_headers", result.headerText)
    }

    fun copyHttpBody() {
        val result = httpResult ?: return
        copyText("http_body", result.bodyText)
    }

    fun setMethod(idx: Int) {
        if (httpMethodIdx == idx) {
            return
        }
        Haptics.tick(view)
        httpMethodIdx = idx
    }

    fun handleTimeoutChange(text: String) {
        httpTimeoutText = sanitizeDigitsText(text)
    }

    fun addHeaderRow() {
        Haptics.tick(view)
        val row = HttpHeaderRow("h${headerRowSeq}", "", "")
        headerRowSeq += 1
        httpHeaderRows = httpHeaderRows + row
    }

    fun removeHeaderRow(rowId: String) {
        Haptics.tick(view)
        httpHeaderRows = httpHeaderRows.filter { it.rowId != rowId }
    }

    fun isBodyVisible(): Boolean {
        val method = HTTP_METHOD_LIST[httpMethodIdx]
        return method == "POST" || method == "PUT"
    }

    fun sendRequest() {
        if (httpRunning) {
            return
        }
        val url = httpUrlText.trim()
        if (url.isEmpty()) {
            errorText = "请输入请求 URL"
            return
        }
        if (!url.startsWith("http://") && !url.startsWith("https://")) {
            errorText = "URL 需以 http:// 或 https:// 开头"
            return
        }
        var timeoutMs = httpTimeoutText.toIntOrNull()
        if (timeoutMs == null || timeoutMs < 1000) {
            timeoutMs = 1000
        }
        if (timeoutMs > 60000) {
            timeoutMs = 60000
        }
        val headers = LinkedHashMap<String, String>()
        httpHeaderRows.forEach { row ->
            val key = row.key.trim()
            if (key.isNotEmpty()) {
                headers[key] = row.value.trim()
            }
        }
        errorText = ""
        httpCancelled = false
        httpRunning = true
        httpResult = null
        val method = HTTP_METHOD_LIST[httpMethodIdx]
        scope.launch {
            try {
                val result = httpTester.sendRequest(url, method, headers, httpBodyText, timeoutMs)
                httpRunning = false
                if (httpCancelled) {
                    return@launch
                }
                httpResult = result
            } catch (e: Exception) {
                httpRunning = false
                if (httpCancelled) {
                    return@launch
                }
                errorText = "请求失败：${e.message ?: ""}"
            }
        }
    }

    fun getStatusColor(): Color {
        val result = httpResult ?: return Color(0xFF34C759)
        if (result.status in 200..299) {
            return Color(0xFF34C759)
        }
        if (result.status in 300..399) {
            return Color(0xFFFF9F0A)
        }
        return Color(0xFFFF453A)
    }

    DisposableEffect(Unit) {
        onDispose { cancelRequest() }
    }

    PanelScaffold(title = "HTTP 测试", onBack = onBack) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(16.dp))
                .background(c.cardBg)
                .border(1.dp, c.cardBorder, RoundedCornerShape(16.dp))
                .padding(12.dp)
        ) {
            SectionLabel(labelText = "请求 URL")
            AppTextField(
                value = httpUrlText,
                onValueChange = { text -> httpUrlText = text },
                placeholder = "例如 https://www.example.com",
                modifier = Modifier.padding(top = 6.dp)
            )
            SectionLabel(labelText = "请求方法")
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 6.dp),
                horizontalArrangement = Arrangement.spacedBy(6.dp)
            ) {
                HTTP_METHOD_LIST.forEachIndexed { idx, label ->
                    HttpMethodChip(chipLabel = label, selected = httpMethodIdx == idx) {
                        setMethod(idx)
                    }
                }
            }
            SectionLabel(labelText = "超时（1000-60000 毫秒）")
            AppTextField(
                value = httpTimeoutText,
                onValueChange = { text -> handleTimeoutChange(text) },
                placeholder = "例如 10000",
                modifier = Modifier.padding(top = 6.dp)
            )
            SectionLabel(labelText = "自定义请求头（可选）")
            httpHeaderRows.forEach { row ->
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 8.dp),
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    HeaderField(
                        value = row.key,
                        onValueChange = { text ->
                            httpHeaderRows = httpHeaderRows.map {
                                if (it.rowId == row.rowId) it.copy(key = text) else it
                            }
                        },
                        placeholder = "名称"
                    )
                    HeaderField(
                        value = row.value,
                        onValueChange = { text ->
                            httpHeaderRows = httpHeaderRows.map {
                                if (it.rowId == row.rowId) it.copy(value = text) else it
                            }
                        },
                        placeholder = "值"
                    )
                    Icon(
                        imageVector = Icons.Filled.RemoveCircle,
                        contentDescription = null,
                        tint = Color(0xFFFF453A),
                        modifier = Modifier
                            .size(18.dp)
                            .clickable { removeHeaderRow(row.rowId) }
                    )
                }
            }
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 8.dp)
                    .height(36.dp)
                    .clip(RoundedCornerShape(10.dp))
                    .background(c.inputBg)
                    .clickable { addHeaderRow() },
                horizontalArrangement = Arrangement.spacedBy(6.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Icon(
                    imageVector = Icons.Filled.AddCircle,
                    contentDescription = null,
                    tint = c.primary,
                    modifier = Modifier.size(16.dp)
                )
                Text(
                    text = "添加请求头",
                    fontSize = 13.sp,
                    color = c.primary
                )
            }
            if (isBodyVisible()) {
                SectionLabel(labelText = "请求体（可选）")
                HttpBodyField(
                    value = httpBodyText,
                    onValueChange = { text -> httpBodyText = text }
                )
            }
        }
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 14.dp)
                .height(48.dp)
                .alpha(if (httpRunning) 0.4f else 1f)
                .clip(RoundedCornerShape(24.dp))
                .background(Brush.linearGradient(listOf(c.gradientStart, c.gradientEnd)))
                .clickable(enabled = !httpRunning) { sendRequest() },
            contentAlignment = Alignment.Center
        ) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                if (httpRunning) {
                    CircularProgressIndicator(
                        modifier = Modifier.size(18.dp),
                        color = Color.White,
                        strokeWidth = 2.dp
                    )
                }
                Text(
                    text = if (httpRunning) "请求中…" else "发送请求",
                    fontSize = 16.sp,
                    fontWeight = FontWeight.Medium,
                    color = Color.White
                )
            }
        }
        ErrorRowArea(errorText = errorText)

        val result = httpResult
        if (result != null) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 12.dp)
                    .clip(RoundedCornerShape(16.dp))
                    .background(c.cardBg)
                    .border(1.dp, c.cardBorder, RoundedCornerShape(16.dp))
                    .padding(12.dp)
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(
                        text = "状态码",
                        fontSize = 13.sp,
                        color = c.textSecondary
                    )
                    Text(
                        text = "${result.status}",
                        fontSize = 18.sp,
                        fontWeight = FontWeight.Bold,
                        color = getStatusColor(),
                        fontFamily = FontFamily.Monospace,
                        modifier = Modifier.padding(start = 10.dp)
                    )
                    Spacer(modifier = Modifier.weight(1f))
                    Text(
                        text = "耗时 ${result.elapsedMs} ms",
                        fontSize = 13.sp,
                        fontWeight = FontWeight.Bold,
                        color = c.primary
                    )
                }
                SectionLabel(labelText = "响应头")
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 6.dp)
                        .height(140.dp)
                        .clip(RoundedCornerShape(12.dp))
                        .background(Color(0xFF1C1C1E))
                ) {
                    Column(
                        modifier = Modifier
                            .fillMaxSize()
                            .verticalScroll(rememberScrollState())
                            .padding(10.dp)
                    ) {
                        Text(
                            text = if (result.headerText.isNotEmpty()) result.headerText else "（无）",
                            fontSize = 12.sp,
                            fontFamily = FontFamily.Monospace,
                            color = c.textPrimary,
                            modifier = Modifier.fillMaxWidth()
                        )
                    }
                }
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 8.dp)
                        .height(36.dp)
                        .clip(RoundedCornerShape(10.dp))
                        .background(c.inputBg)
                        .clickable { copyHttpHeaders() },
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Icon(
                        imageVector = Icons.Filled.ContentCopy,
                        contentDescription = null,
                        tint = c.primary,
                        modifier = Modifier.size(14.dp)
                    )
                    Text(
                        text = "复制响应头",
                        fontSize = 13.sp,
                        color = c.primary
                    )
                }
                SectionLabel(labelText = "响应体")
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 6.dp)
                        .height(260.dp)
                        .clip(RoundedCornerShape(12.dp))
                        .background(Color(0xFF1C1C1E))
                ) {
                    Column(
                        modifier = Modifier
                            .fillMaxSize()
                            .verticalScroll(rememberScrollState())
                            .padding(10.dp)
                    ) {
                        Text(
                            text = if (result.bodyText.isNotEmpty()) result.bodyText else "（无响应体）",
                            fontSize = 12.sp,
                            fontFamily = FontFamily.Monospace,
                            color = c.textPrimary,
                            modifier = Modifier.fillMaxWidth()
                        )
                    }
                }
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 8.dp)
                        .height(36.dp)
                        .clip(RoundedCornerShape(10.dp))
                        .background(c.inputBg)
                        .clickable { copyHttpBody() },
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Icon(
                        imageVector = Icons.Filled.ContentCopy,
                        contentDescription = null,
                        tint = c.primary,
                        modifier = Modifier.size(14.dp)
                    )
                    Text(
                        text = "复制响应体",
                        fontSize = 13.sp,
                        color = c.primary
                    )
                }
            }
        }
    }
}

@Composable
private fun RowScope.HttpMethodChip(chipLabel: String, selected: Boolean, onClick: () -> Unit) {
    val c = LocalAppColors.current
    Box(
        modifier = Modifier
            .weight(1f)
            .height(34.dp)
            .clip(RoundedCornerShape(9.dp))
            .background(if (selected) c.primary else c.inputBg)
            .clickable(onClick = onClick),
        contentAlignment = Alignment.Center
    ) {
        Text(
            text = chipLabel,
            fontSize = 12.sp,
            fontWeight = if (selected) FontWeight.Bold else FontWeight.Medium,
            color = if (selected) Color.White else c.textSecondary
        )
    }
}

@Composable
private fun RowScope.HeaderField(
    value: String,
    onValueChange: (String) -> Unit,
    placeholder: String
) {
    val c = LocalAppColors.current
    TextField(
        value = value,
        onValueChange = onValueChange,
        modifier = Modifier
            .weight(1f)
            .height(40.dp),
        placeholder = {
            Text(text = placeholder, fontSize = 13.sp, color = c.textSecondary)
        },
        textStyle = TextStyle(fontSize = 13.sp, color = c.textPrimary),
        singleLine = true,
        shape = RoundedCornerShape(10.dp),
        colors = TextFieldDefaults.colors(
            focusedContainerColor = c.inputBg,
            unfocusedContainerColor = c.inputBg,
            focusedIndicatorColor = Color.Transparent,
            unfocusedIndicatorColor = Color.Transparent,
            cursorColor = c.primary
        )
    )
}

@Composable
private fun HttpBodyField(value: String, onValueChange: (String) -> Unit) {
    val c = LocalAppColors.current
    TextField(
        value = value,
        onValueChange = onValueChange,
        modifier = Modifier
            .fillMaxWidth()
            .padding(top = 6.dp)
            .height(96.dp),
        placeholder = {
            Text(text = "输入请求体内容", fontSize = 13.sp, color = c.textSecondary)
        },
        textStyle = TextStyle(fontSize = 13.sp, color = c.textPrimary),
        shape = RoundedCornerShape(12.dp),
        colors = TextFieldDefaults.colors(
            focusedContainerColor = c.inputBg,
            unfocusedContainerColor = c.inputBg,
            focusedIndicatorColor = Color.Transparent,
            unfocusedIndicatorColor = Color.Transparent,
            cursorColor = c.primary
        )
    )
}
