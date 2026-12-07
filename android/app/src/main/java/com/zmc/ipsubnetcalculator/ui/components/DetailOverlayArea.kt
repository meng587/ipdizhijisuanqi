package com.zmc.ipsubnetcalculator.ui.components

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.basicMarquee
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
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
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.zmc.ipsubnetcalculator.ui.IpSubnetRow
import com.zmc.ipsubnetcalculator.ui.theme.LocalAppColors

/** 移植自 HarmonyOS DetailOverlayArea.ets：全屏结果明细浮层 */
@OptIn(ExperimentalFoundationApi::class)
@Composable
fun DetailOverlayArea(
    overlayVisible: Boolean,
    resultRows: List<IpSubnetRow>,
    copiedRowId: String = "",
    onClose: () -> Unit = {},
    onCopyRow: (rowId: String, text: String, tapX: Float, tapY: Float) -> Unit = { _, _, _, _ -> }
) {
    val c = LocalAppColors.current
    AnimatedVisibility(
        visible = overlayVisible,
        enter = fadeIn(),
        exit = fadeOut()
    ) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .background(Brush.verticalGradient(0f to c.pageBgTop, 0.45f to c.pageBg))
                .statusBarsPadding()
                .padding(start = 16.dp, end = 16.dp, top = 48.dp, bottom = 32.dp)
        ) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(12.dp))
                    .background(Brush.linearGradient(listOf(c.primarySoft, c.primarySoftEnd)))
                    .padding(12.dp),
                verticalAlignment = Alignment.Top
            ) {
                Column(modifier = Modifier.weight(1f)) {
                    val hero = resultRows.firstOrNull()
                    Text(
                        text = hero?.rowLabel ?: "",
                        fontSize = 12.sp,
                        color = c.textSecondary,
                        modifier = Modifier.fillMaxWidth()
                    )
                    Text(
                        text = hero?.rowValue ?: "",
                        fontSize = 24.sp,
                        fontWeight = FontWeight.Bold,
                        color = c.primary,
                        fontFamily = FontFamily.Monospace,
                        maxLines = 1,
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(top = 2.dp)
                            .basicMarquee(iterations = Int.MAX_VALUE)
                    )
                }
                Box(
                    modifier = Modifier
                        .size(36.dp)
                        .clip(CircleShape)
                        .background(c.inputBg)
                        .clickable { onClose() },
                    contentAlignment = Alignment.Center
                ) {
                    Icon(
                        imageVector = Icons.Filled.Close,
                        contentDescription = null,
                        tint = c.textSecondary,
                        modifier = Modifier.size(18.dp)
                    )
                }
            }
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 12.dp)
                    .weight(1f)
                    .clip(RoundedCornerShape(16.dp))
                    .background(c.cardBg)
                    .border(1.dp, c.cardBorder, RoundedCornerShape(16.dp))
                    .verticalScroll(rememberScrollState())
                    .padding(12.dp)
            ) {
                resultRows.forEachIndexed { index, row ->
                    if (index != 0) {
                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clickable { onCopyRow(row.rowId, row.rowValue, -1f, -1f) }
                                .padding(bottom = 12.dp)
                        ) {
                            androidx.compose.material3.HorizontalDivider(color = c.divider)
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(top = 0.dp),
                                verticalAlignment = Alignment.Top
                            ) {
                                Column(modifier = Modifier.weight(1f)) {
                                    Text(
                                        text = row.rowLabel,
                                        fontSize = 13.sp,
                                        color = c.textSecondary,
                                        modifier = Modifier
                                            .fillMaxWidth()
                                            .padding(top = 12.dp)
                                    )
                                    Text(
                                        text = row.rowValue,
                                        fontSize = 16.sp,
                                        fontWeight = FontWeight.Medium,
                                        color = c.textPrimary,
                                        fontFamily = FontFamily.Monospace,
                                        maxLines = 1,
                                        modifier = Modifier
                                            .fillMaxWidth()
                                            .padding(top = 3.dp)
                                            .basicMarquee(iterations = Int.MAX_VALUE)
                                    )
                                }
                                Icon(
                                    imageVector = Icons.Outlined.ContentCopy,
                                    contentDescription = null,
                                    tint = if (copiedRowId == row.rowId) c.primary else c.textSecondary,
                                    modifier = Modifier
                                        .padding(start = 8.dp, top = 16.dp)
                                        .size(16.dp)
                                )
                            }
                        }
                    }
                }
                Text(
                    text = "点击任意行可复制到剪贴板",
                    fontSize = 11.sp,
                    color = c.textSecondary,
                    textAlign = TextAlign.Center,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 18.dp)
                )
            }
        }
    }
}
