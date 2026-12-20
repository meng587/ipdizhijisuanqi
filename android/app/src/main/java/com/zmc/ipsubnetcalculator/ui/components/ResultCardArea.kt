package com.zmc.ipsubnetcalculator.ui.components

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.basicMarquee
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.outlined.ContentCopy
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.zmc.ipsubnetcalculator.ui.IpSubnetRow
import com.zmc.ipsubnetcalculator.ui.theme.LocalAppColors

/** 结果区：深色渐变 Hero 结果卡（网络地址 + CIDR 标签）+ 其余明细卡（点击复制） */
@OptIn(ExperimentalFoundationApi::class)
@Composable
fun ResultCardArea(
    resultRows: List<IpSubnetRow>,
    heroVisible: Boolean = true,
    heroOnly: Boolean = false,
    modeLabel: String = "IPv4",
    copiedRowId: String = "",
    onOpenDetail: () -> Unit = {},
    onCopyRow: (rowId: String, text: String, tapX: Float, tapY: Float) -> Unit = { _, _, _, _ -> }
) {
    val c = LocalAppColors.current
    if (resultRows.isEmpty()) {
        return
    }
    if (heroOnly) {
        val hero = resultRows.first()
        val slash = hero.rowValue.lastIndexOf('/')
        val prefixText = if (slash >= 0 && slash < hero.rowValue.length - 1) hero.rowValue.substring(slash) else ""
        fun valueOf(rowId: String): String = resultRows.firstOrNull { it.rowId == rowId }?.rowValue ?: ""
        val isIpv6 = modeLabel == "IPv6"
        val networkPlain = if (slash > 0) hero.rowValue.substring(0, slash) else hero.rowValue
        val stats: List<Pair<String, String>> = if (isIpv6) {
            val total = valueOf("total").substringBefore("（")
            val first = valueOf("first").ifEmpty { networkPlain }
            listOf("起始地址" to first, "地址总数" to total, "结束地址" to valueOf("last"))
        } else {
            listOf("网络地址" to networkPlain, "可用主机" to valueOf("usable"), "广播地址" to valueOf("broadcast"))
        }
        val rangeText = valueOf("range").replace(" ~ ", " – ")
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(20.dp))
                .background(Brush.linearGradient(listOf(c.gradientStart, c.gradientEnd)))
                .border(1.dp, c.heroBorder, RoundedCornerShape(20.dp))
                .clickable { onCopyRow(hero.rowId, hero.rowValue, -1f, -1f) }
                .padding(16.dp)
        ) {
            Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                Text(
                    text = "子网信息",
                    fontSize = 12.sp,
                    fontWeight = FontWeight.Medium,
                    color = Color(0xB8FFFFFF),
                    modifier = Modifier.weight(1f)
                )
                if (prefixText.isNotEmpty()) {
                    Text(
                        text = "$modeLabel · $prefixText",
                        fontSize = 11.sp,
                        fontWeight = FontWeight.Medium,
                        color = Color.White,
                        modifier = Modifier
                            .clip(RoundedCornerShape(10.dp))
                            .background(Color(0x29FFFFFF))
                            .padding(horizontal = 9.dp, vertical = 4.dp)
                    )
                }
            }
            Text(
                text = hero.rowValue,
                fontSize = 24.sp,
                fontWeight = FontWeight.Bold,
                color = Color.White,
                fontFamily = FontFamily.Monospace,
                maxLines = 1,
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 8.dp)
                    .basicMarquee(iterations = Int.MAX_VALUE)
            )
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 13.dp)
                    .height(1.dp)
                    .background(Color(0x24FFFFFF))
            )
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 12.dp),
                horizontalArrangement = Arrangement.spacedBy(6.dp)
            ) {
                stats.forEachIndexed { idx, pair ->
                    val statWeight = if (!isIpv6) when (idx) { 0 -> 0.95f; 1 -> 0.7f; else -> 1.35f } else when (idx) { 0 -> 0.9f; 1 -> 0.75f; else -> 2.35f }
                    Column(modifier = Modifier.weight(statWeight)) {
                        Text(text = pair.first, fontSize = 11.sp, color = Color(0xFFB8C6F2))
                        Text(
                            text = pair.second,
                            fontSize = if (isIpv6 && idx != 1) 10.sp else if (!isIpv6 && idx == 2) 11.5.sp else 12.sp,
                            fontWeight = FontWeight.Bold,
                            color = Color.White,
                            fontFamily = FontFamily.Monospace,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                            modifier = Modifier.padding(top = 3.dp)
                        )
                    }
                }
            }
            if (rangeText.isNotEmpty()) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 12.dp)
                        .clip(RoundedCornerShape(10.dp))
                        .background(Color(0x1FFFFFFF))
                        .padding(horizontal = 10.dp, vertical = 8.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(text = "可用范围", fontSize = 11.sp, color = Color(0xFFB8C6F2))
                    Spacer(modifier = Modifier.weight(1f))
                    Text(
                        text = rangeText,
                        fontSize = 11.5.sp,
                        fontWeight = FontWeight.Medium,
                        color = Color.White,
                        fontFamily = FontFamily.Monospace,
                        maxLines = 1
                    )
                }
            }
        }
        return
    }
    Column(modifier = Modifier.fillMaxWidth().padding(top = 12.dp)) {
        val hero = resultRows.first()
        if (heroVisible) {
            val slash = hero.rowValue.lastIndexOf('/')
            val chip = if (slash >= 0 && slash < hero.rowValue.length - 1) hero.rowValue.substring(slash) else ""
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(20.dp))
                    .background(Brush.linearGradient(listOf(c.gradientStart, c.gradientEnd)))
                    .border(1.dp, c.heroBorder, RoundedCornerShape(20.dp))
                    .clickable { onOpenDetail() }
                    .padding(18.dp)
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(
                        text = hero.rowLabel,
                        fontSize = 12.sp,
                        fontWeight = FontWeight.Medium,
                        color = Color(0xB8FFFFFF),
                        modifier = Modifier.weight(1f)
                    )
                    if (chip.isNotEmpty()) {
                        Text(
                            text = "IPv4 · $chip",
                            fontSize = 11.sp,
                            fontWeight = FontWeight.Medium,
                            color = Color.White,
                            modifier = Modifier
                                .clip(RoundedCornerShape(10.dp))
                                .background(Color(0x29FFFFFF))
                                .padding(horizontal = 9.dp, vertical = 4.dp)
                        )
                    }
                }
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 8.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(
                        text = hero.rowValue,
                        fontSize = 24.sp,
                        fontWeight = FontWeight.Bold,
                        color = Color.White,
                        fontFamily = FontFamily.Monospace,
                        maxLines = 1,
                        modifier = Modifier
                            .weight(1f)
                            .basicMarquee(iterations = Int.MAX_VALUE)
                    )
                    Icon(
                        imageVector = Icons.AutoMirrored.Filled.KeyboardArrowRight,
                        contentDescription = null,
                        tint = Color(0xCCFFFFFF),
                        modifier = Modifier.size(16.dp)
                    )
                }
            }
            Spacer(modifier = Modifier.height(10.dp))
        }

        Column(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(18.dp))
                .background(c.cardBg)
                .border(1.dp, c.cardBorder, RoundedCornerShape(18.dp))
                .padding(14.dp)
        ) {
            resultRows.forEachIndexed { index, row ->
                if (index == 0) {
                    if (!heroVisible) {
                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(12.dp))
                                .background(Brush.linearGradient(listOf(c.primarySoft, c.primarySoftEnd)))
                                .clickable { onOpenDetail() }
                                .padding(12.dp)
                        ) {
                            Text(
                                text = row.rowLabel,
                                fontSize = 12.sp,
                                color = c.textSecondary,
                                modifier = Modifier.fillMaxWidth()
                            )
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(top = 2.dp),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Text(
                                    text = row.rowValue,
                                    fontSize = 20.sp,
                                    fontWeight = FontWeight.Bold,
                                    color = c.primary,
                                    fontFamily = FontFamily.Monospace,
                                    maxLines = 1,
                                    modifier = Modifier
                                        .weight(1f)
                                        .basicMarquee(iterations = Int.MAX_VALUE)
                                )
                                Icon(
                                    imageVector = Icons.AutoMirrored.Filled.KeyboardArrowRight,
                                    contentDescription = null,
                                    tint = c.textSecondary,
                                    modifier = Modifier.size(16.dp)
                                )
                            }
                        }
                        Spacer(modifier = Modifier.height(8.dp))
                    }
                } else {
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clickable { onCopyRow(row.rowId, row.rowValue, -1f, -1f) }
                            .padding(bottom = 10.dp)
                    ) {
                        androidx.compose.material3.HorizontalDivider(color = c.divider)
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            verticalAlignment = Alignment.Top,
                            horizontalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            Column(modifier = Modifier.weight(1f)) {
                                Text(
                                    text = row.rowLabel,
                                    fontSize = 12.sp,
                                    color = c.textSecondary,
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .padding(top = 10.dp)
                                )
                                Text(
                                    text = row.rowValue,
                                    fontSize = 14.sp,
                                    fontWeight = FontWeight.Medium,
                                    color = c.textPrimary,
                                    fontFamily = FontFamily.Monospace,
                                    maxLines = 1,
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .padding(top = 2.dp)
                                        .basicMarquee(iterations = Int.MAX_VALUE)
                                )
                            }
                            Icon(
                                imageVector = Icons.Outlined.ContentCopy,
                                contentDescription = null,
                                tint = if (copiedRowId == row.rowId) c.primary else c.textSecondary,
                                modifier = Modifier
                                    .padding(top = 14.dp)
                                    .size(15.dp)
                            )
                        }
                    }
                }
            }
        }
    }
}
