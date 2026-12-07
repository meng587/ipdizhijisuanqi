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
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.zmc.ipsubnetcalculator.ui.IpSubnetRow
import com.zmc.ipsubnetcalculator.ui.theme.LocalAppColors

/** 移植自 HarmonyOS ResultCardArea.ets：首行 hero 卡片 + 其余明细行（点击复制） */
@OptIn(ExperimentalFoundationApi::class)
@Composable
fun ResultCardArea(
    resultRows: List<IpSubnetRow>,
    heroVisible: Boolean = true,
    copiedRowId: String = "",
    onOpenDetail: () -> Unit = {},
    onCopyRow: (rowId: String, text: String, tapX: Float, tapY: Float) -> Unit = { _, _, _, _ -> }
) {
    val c = LocalAppColors.current
    if (resultRows.isEmpty()) {
        return
    }
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .padding(top = 12.dp)
            .clip(RoundedCornerShape(16.dp))
            .background(c.cardBg)
            .border(1.dp, c.cardBorder, RoundedCornerShape(16.dp))
            .padding(12.dp)
    ) {
        resultRows.forEachIndexed { index, row ->
            if (index == 0) {
                if (heroVisible) {
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(12.dp))
                            .background(
                                Brush.linearGradient(listOf(c.primarySoft, c.primarySoftEnd))
                            )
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
                        horizontalArrangement = Arrangement.spacedBy(8.dp)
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
