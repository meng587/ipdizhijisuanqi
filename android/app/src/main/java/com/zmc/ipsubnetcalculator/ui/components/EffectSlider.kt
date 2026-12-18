package com.zmc.ipsubnetcalculator.ui.components

import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.drag
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.zmc.ipsubnetcalculator.ui.theme.LocalAppColors
import kotlin.math.roundToInt

/**
 * 渐变进度条滑块，与鸿蒙 EffectSlider 对应：
 * 已选进度使用主题渐变填充，拖点保持简洁，无光晕特效。
 */
@Composable
fun EffectSlider(
    value: Float,
    onValueChange: (Float) -> Unit,
    valueRange: ClosedFloatingPointRange<Float>,
    modifier: Modifier = Modifier,
    steps: Int = 0,
    trackThickness: Dp = 4.dp,
    onValueChangeFinished: (() -> Unit)? = null
) {
    val c = LocalAppColors.current
    var widthPx by remember { mutableFloatStateOf(0f) }

    val ratio = ((value - valueRange.start) / (valueRange.endInclusive - valueRange.start))
        .coerceIn(0f, 1f)

    Box(
        modifier = modifier
            .fillMaxWidth()
            .height(44.dp)
            .onSizeChanged { widthPx = it.width.toFloat() }
            .pointerInput(valueRange, steps) {
                val thumbPx = 16.dp.toPx()
                fun applyX(x: Float) {
                    val usable = widthPx - thumbPx
                    if (usable <= 0f) return
                    val local = (x - thumbPx / 2f).coerceIn(0f, usable)
                    val span = valueRange.endInclusive - valueRange.start
                    val raw = valueRange.start + local / usable * span
                    val next = if (steps > 0) {
                        val stepSize = span / (steps + 1)
                        valueRange.start + ((raw - valueRange.start) / stepSize).roundToInt() * stepSize
                    } else {
                        raw
                    }
                    val clamped = next.coerceIn(valueRange.start, valueRange.endInclusive)
                    if (clamped != value) onValueChange(clamped)
                }
                awaitEachGesture {
                    val down = awaitFirstDown()
                    applyX(down.position.x)
                    down.consume()
                    drag(down.id) { change ->
                        applyX(change.position.x)
                        change.consume()
                    }
                    onValueChangeFinished?.invoke()
                }
            }
            .drawBehind {
                val thumbPx = 16.dp.toPx()
                val thumbRadius = thumbPx / 2f
                val usable = (size.width - thumbPx).coerceAtLeast(0f)
                val trackH = trackThickness.toPx()
                val centerY = size.height / 2f
                val trackTop = centerY - trackH / 2f
                val corner = CornerRadius(trackH / 2f, trackH / 2f)

                // 背景轨道
                drawRoundRect(
                    color = c.sliderTrack,
                    topLeft = Offset(thumbRadius, trackTop),
                    size = Size(usable, trackH),
                    cornerRadius = corner
                )

                // 渐变进度
                val activeW = usable * ratio
                if (activeW > 0f) {
                    drawRoundRect(
                        brush = Brush.horizontalGradient(
                            colors = listOf(c.sliderStart, c.sliderEnd),
                            startX = thumbRadius,
                            endX = thumbRadius + usable.coerceAtLeast(1f)
                        ),
                        topLeft = Offset(thumbRadius, trackTop),
                        size = Size(activeW, trackH),
                        cornerRadius = CornerRadius(minOf(activeW, trackH) / 2f, minOf(activeW, trackH) / 2f)
                    )
                }

                // 刻度点
                if (steps > 0) {
                    val count = steps + 2
                    for (i in 0 until count) {
                        val x = thumbRadius + usable * (i.toFloat() / (count - 1))
                        drawCircle(
                            color = c.primary.copy(alpha = 0.4f),
                            radius = 1.5.dp.toPx(),
                            center = Offset(x, centerY)
                        )
                    }
                }

                // 拖点：纯色实心圆
                val knobX = thumbRadius + usable * ratio
                drawCircle(
                    color = lerp(c.sliderStart, c.sliderEnd, ratio),
                    radius = thumbRadius,
                    center = Offset(knobX, centerY)
                )

            }
    )
}
