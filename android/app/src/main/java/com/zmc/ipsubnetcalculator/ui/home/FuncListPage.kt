package com.zmc.ipsubnetcalculator.ui.home

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectDragGesturesAfterLongPress
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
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
import androidx.compose.material.icons.automirrored.outlined.KeyboardArrowRight
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.zmc.ipsubnetcalculator.ui.FuncDef
import com.zmc.ipsubnetcalculator.ui.Haptics
import com.zmc.ipsubnetcalculator.ui.components.ScrollDeltaReporter
import com.zmc.ipsubnetcalculator.ui.components.SectionLabel
import com.zmc.ipsubnetcalculator.ui.findFunc
import com.zmc.ipsubnetcalculator.ui.theme.LocalAppColors

private val FUNC_ICON_BG = Color(0x33FFFFFF)
private val FUNC_DESC_COLOR = Color(0xE6FFFFFF)
private val FUNC_ITEM_INTERVAL = 86

/** 主页功能列表页（对应鸿蒙 Index.ets Swiper 第 3 页）：渐变卡片 + 长按拖动排序 */
@Composable
fun FuncListPage(onOpenFunc: (FuncDef) -> Unit, onScrollDelta: (Int) -> Unit) {
    val c = LocalAppColors.current
    val view = LocalView.current
    val context = LocalContext.current
    val density = LocalDensity.current

    var order by remember { mutableStateOf(FuncOrderStore.load(context)) }
    var dragItem by remember { mutableIntStateOf(-1) }
    var dragOffsetY by remember { mutableFloatStateOf(0f) }

    val scrollState = rememberScrollState()
    ScrollDeltaReporter(scrollState = scrollState, onScrollDelta = onScrollDelta)

    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(scrollState)
            .padding(start = 16.dp, end = 16.dp, top = 20.dp, bottom = 108.dp),
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically
        ) {
            SectionLabel(labelText = "功能列表")
        }
        Text(
            text = "长按卡片可拖动调整顺序",
            fontSize = 11.sp,
            color = c.textSecondary,
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 8.dp)
        )
        order.forEach { funcId ->
            val func = findFunc(funcId)
            val dragging = dragItem == funcId
            val pressScale by animateFloatAsState(
                targetValue = if (dragging) 1.02f else 1f,
                animationSpec = spring(dampingRatio = 0.8f, stiffness = 500f),
                label = "funcCardScale"
            )
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 12.dp)
                    .shadow(12.dp, RoundedCornerShape(16.dp))
                    .graphicsLayer {
                        translationY = if (dragging) dragOffsetY else 0f
                        scaleX = pressScale
                        scaleY = pressScale
                        alpha = if (dragging) 0.92f else 1f
                    }
            ) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(16.dp))
                        .background(
                            Brush.linearGradient(
                                colors = listOf(c.gradientStart, c.gradientEnd)
                            )
                        )
                        .clickable { onOpenFunc(func) }
                        .pointerInput(funcId) {
                            val intervalPx = with(density) { FUNC_ITEM_INTERVAL.dp.toPx() }
                            detectDragGesturesAfterLongPress(
                                onDragStart = {
                                    dragItem = funcId
                                    dragOffsetY = 0f
                                    Haptics.tick(view)
                                },
                                onDrag = { change, amount ->
                                    change.consume()
                                    dragOffsetY += amount.y
                                    val index = order.indexOf(funcId)
                                    if (dragOffsetY > intervalPx / 2 && index >= 0 && index < order.size - 1) {
                                        Haptics.tick(view)
                                        dragOffsetY -= intervalPx
                                        order = order.toMutableList().apply {
                                            val moved = removeAt(index)
                                            add(index + 1, moved)
                                        }
                                    } else if (dragOffsetY < -intervalPx / 2 && index > 0) {
                                        Haptics.tick(view)
                                        dragOffsetY += intervalPx
                                        order = order.toMutableList().apply {
                                            val moved = removeAt(index)
                                            add(index - 1, moved)
                                        }
                                    }
                                },
                                onDragEnd = {
                                    dragItem = -1
                                    dragOffsetY = 0f
                                    FuncOrderStore.save(context, order)
                                },
                                onDragCancel = {
                                    dragItem = -1
                                    dragOffsetY = 0f
                                    FuncOrderStore.save(context, order)
                                }
                            )
                        }
                        .padding(14.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Box(
                        modifier = Modifier
                            .size(46.dp)
                            .clip(RoundedCornerShape(13.dp))
                            .background(FUNC_ICON_BG),
                        contentAlignment = Alignment.Center
                    ) {
                        Icon(
                            imageVector = func.icon,
                            contentDescription = null,
                            tint = Color.White,
                            modifier = Modifier.size(22.dp)
                        )
                    }
                    Column(
                        modifier = Modifier
                            .weight(1f)
                            .padding(start = 12.dp)
                    ) {
                        Text(
                            text = func.label,
                            fontSize = 15.sp,
                            fontWeight = FontWeight.Bold,
                            color = Color.White
                        )
                        Text(
                            text = func.desc,
                            fontSize = 11.sp,
                            color = FUNC_DESC_COLOR,
                            modifier = Modifier.padding(top = 4.dp)
                        )
                    }
                    Icon(
                        imageVector = Icons.AutoMirrored.Outlined.KeyboardArrowRight,
                        contentDescription = null,
                        tint = Color.White,
                        modifier = Modifier.size(16.dp)
                    )
                }
            }
        }
        Spacer(modifier = Modifier.height(12.dp))
    }
}
