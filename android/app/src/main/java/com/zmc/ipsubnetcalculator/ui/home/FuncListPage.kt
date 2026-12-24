package com.zmc.ipsubnetcalculator.ui.home

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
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
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.zmc.ipsubnetcalculator.ui.FuncDef
import com.zmc.ipsubnetcalculator.ui.components.ScrollDeltaReporter
import com.zmc.ipsubnetcalculator.ui.components.AppTextField
import com.zmc.ipsubnetcalculator.ui.components.SectionLabel
import com.zmc.ipsubnetcalculator.ui.findFunc
import com.zmc.ipsubnetcalculator.ui.theme.AppColors
import com.zmc.ipsubnetcalculator.ui.theme.LocalAppColors

private val TOOL_GROUPS = listOf(
    "常用查询" to listOf(7, 15, 2, 10, 9, 14),
    "探测与诊断" to listOf(3, 5, 4, 12, 11, 8),
    "计算与设备" to listOf(1, 0, 13, 6)
)

/** 工具箱页：标题 + 搜索 + 按使用场景分组的 4 列宫格 */
@Composable
fun FuncListPage(onOpenFunc: (FuncDef) -> Unit, onScrollDelta: (Int) -> Unit) {
    val c = LocalAppColors.current
    val scrollState = rememberScrollState()
    var searchText by remember { mutableStateOf("") }
    ScrollDeltaReporter(scrollState = scrollState, onScrollDelta = onScrollDelta)

    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(scrollState)
            .padding(start = 16.dp, end = 16.dp, top = 20.dp, bottom = 108.dp)
    ) {
        Text(
            text = "工具箱",
            fontSize = 24.sp,
            fontWeight = FontWeight.Bold,
            color = c.textPrimary
        )
        Text(
            text = "16 个网络工具，按使用场景分组",
            fontSize = 12.sp,
            color = c.textSecondary,
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 4.dp)
        )
        AppTextField(
            value = searchText,
            onValueChange = { searchText = it },
            placeholder = "搜索工具，如 端口扫描、Whois",
            highlightFocus = true,
            singleLine = true,
            modifier = Modifier.padding(top = 12.dp)
        )
        val key = searchText.trim().lowercase()
        var matchedTotal = 0
        TOOL_GROUPS.forEach { (title, ids) ->
            val filtered = if (key.isEmpty()) ids else ids.filter { id ->
                val f = findFunc(id)
                f != null && (f.label.lowercase().contains(key) || f.desc.lowercase().contains(key))
            }
            matchedTotal += filtered.size
            if (filtered.isNotEmpty()) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 16.dp, bottom = 10.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text(
                    text = title,
                    fontSize = 14.sp,
                    fontWeight = FontWeight.Bold,
                    color = c.textPrimary
                )
                Spacer(modifier = Modifier.weight(1f))
                Text(
                    text = "${filtered.size} 个工具",
                    fontSize = 11.sp,
                    color = c.textSecondary
                )
            }
            filtered.chunked(4).forEach { rowIds ->
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(bottom = 8.dp),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    rowIds.forEach { id ->
                        val func = findFunc(id)
                        if (func != null) {
                            FuncTile(func = func, c = c, onOpenFunc = onOpenFunc, modifier = Modifier.weight(1f))
                        } else {
                            Spacer(modifier = Modifier.weight(1f))
                        }
                    }
                    repeat(4 - rowIds.size) {
                        Spacer(modifier = Modifier.weight(1f))
                    }
                }
            }
            }
        }
        if (matchedTotal == 0) {
            Text(
                text = "没有匹配的工具",
                fontSize = 13.sp,
                color = c.textSecondary,
                textAlign = androidx.compose.ui.text.style.TextAlign.Center,
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 40.dp)
            )
        }
    }
}

@Composable
private fun FuncTile(
    func: FuncDef,
    c: AppColors,
    onOpenFunc: (FuncDef) -> Unit,
    modifier: Modifier = Modifier
) {
    Column(
        modifier = modifier
            .clip(RoundedCornerShape(16.dp))
            .background(c.cardBg)
            .border(1.dp, c.cardBorder, RoundedCornerShape(16.dp))
            .clickable { onOpenFunc(func) }
            .padding(top = 10.dp, bottom = 10.dp, start = 2.dp, end = 2.dp),
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        Box(
            modifier = Modifier
                .size(38.dp)
                .clip(RoundedCornerShape(12.dp))
                .background(c.primarySoft),
            contentAlignment = Alignment.Center
        ) {
            Icon(
                imageVector = func.icon,
                contentDescription = null,
                tint = c.primary,
                modifier = Modifier.size(19.dp)
            )
        }
        Text(
            text = func.label,
            fontSize = 11.5.sp,
            fontWeight = FontWeight.Medium,
            color = c.textPrimary,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.padding(top = 7.dp)
        )
    }
}
