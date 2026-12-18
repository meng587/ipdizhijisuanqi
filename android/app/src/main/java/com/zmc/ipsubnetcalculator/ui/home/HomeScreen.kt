package com.zmc.ipsubnetcalculator.ui.home

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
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
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.KeyboardArrowDown
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.zmc.ipsubnetcalculator.ui.FuncDef
import com.zmc.ipsubnetcalculator.ui.Haptics
import com.zmc.ipsubnetcalculator.ui.theme.LocalAppColors
import kotlinx.coroutines.launch

/** 主页：四模式分页 + 底部悬浮胶囊 Tab 栏 */
@Composable
fun HomeScreen(onOpenFunc: (FuncDef) -> Unit) {
    val c = LocalAppColors.current
    val view = LocalView.current
    val scope = rememberCoroutineScope()
    val pagerState = rememberPagerState(initialPage = 0) { 4 }
    var tabBarHidden by remember { mutableStateOf(false) }

    fun handleScrollDelta(delta: Int) {
        if (delta > 2) {
            tabBarHidden = true
        } else if (delta < -2) {
            tabBarHidden = false
        }
    }

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(Brush.verticalGradient(0f to c.pageBgTop, 0.45f to c.pageBg))
    ) {
        HorizontalPager(
            state = pagerState,
            modifier = Modifier
                .fillMaxSize()
                .statusBarsPadding()
        ) { page ->
            when (page) {
                0 -> IpV4Page(
                    onScrollDelta = { delta -> handleScrollDelta(delta) },
                    onSwitchMode = { target -> scope.launch { pagerState.animateScrollToPage(target) } }
                )
                1 -> IpV6Page(
                    onScrollDelta = { delta -> handleScrollDelta(delta) },
                    onSwitchMode = { target -> scope.launch { pagerState.animateScrollToPage(target) } }
                )
                2 -> FuncListPage(
                    onOpenFunc = onOpenFunc,
                    onScrollDelta = { delta -> handleScrollDelta(delta) }
                )
                else -> AboutPage(onScrollDelta = { delta -> handleScrollDelta(delta) })
            }
        }

        Column(
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .padding(bottom = 24.dp),
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            AnimatedVisibility(
                visible = tabBarHidden,
                enter = fadeIn() + slideInVertically(initialOffsetY = { it / 2 }),
                exit = fadeOut() + slideOutVertically(targetOffsetY = { it / 2 })
            ) {
                Box(
                    modifier = Modifier
                        .padding(bottom = 20.dp)
                        .size(32.dp)
                        .shadow(8.dp, RoundedCornerShape(16.dp))
                        .clip(RoundedCornerShape(16.dp))
                        .background(c.cardBg)
                        .border(1.dp, c.cardBorder, RoundedCornerShape(16.dp))
                        .clickable {
                            Haptics.tick(view)
                            tabBarHidden = false
                        },
                    contentAlignment = Alignment.Center
                ) {
                    Icon(
                        imageVector = Icons.Outlined.KeyboardArrowDown,
                        contentDescription = null,
                        tint = c.textSecondary,
                        modifier = Modifier.size(16.dp)
                    )
                }
            }
            BottomModeTabBar(
                activeMode = pagerState.currentPage,
                hidden = tabBarHidden,
                onModeClick = { targetMode ->
                    if (targetMode != pagerState.currentPage) {
                        Haptics.tick(view)
                        scope.launch {
                            pagerState.animateScrollToPage(targetMode)
                        }
                    }
                }
            )
        }
    }
}

/** 底部悬浮胶囊 Tab 栏：毛玻璃 + 渐变滑块 + 弹簧动画 */
@Composable
private fun BottomModeTabBar(activeMode: Int, hidden: Boolean, onModeClick: (Int) -> Unit) {
    val c = LocalAppColors.current
    val slot = when (activeMode) {
        0, 1 -> 0
        2 -> 1
        else -> 2
    }
    val pillOffset by animateDpAsState(
        targetValue = 80.dp * slot,
        animationSpec = spring(dampingRatio = 0.75f, stiffness = Spring.StiffnessMediumLow),
        label = "pillOffset"
    )
    val translateY by animateDpAsState(
        targetValue = if (hidden) 96.dp else 0.dp,
        animationSpec = spring(dampingRatio = 0.85f, stiffness = 380f),
        label = "tabBarTranslate"
    )
    val barAlpha by animateFloatAsState(
        targetValue = if (hidden) 0f else 1f,
        animationSpec = spring(dampingRatio = 0.85f, stiffness = 380f),
        label = "tabBarAlpha"
    )
    Box(
        modifier = Modifier
            .graphicsLayer {
                translationY = translateY.toPx()
                alpha = barAlpha
            }
            .shadow(16.dp, RoundedCornerShape(24.dp), ambientColor = c.cardBorder, spotColor = c.cardBorder)
            .width(248.dp)
            .height(48.dp)
            .clip(RoundedCornerShape(24.dp))
            .background(c.frostedTint)
            .border(1.dp, c.cardBorder, RoundedCornerShape(24.dp))
            .padding(4.dp)
    ) {
        Box(
            modifier = Modifier
                .offset(x = pillOffset)
                .width(80.dp)
                .height(40.dp)
                .shadow(8.dp, RoundedCornerShape(20.dp), ambientColor = Color.Black, spotColor = Color.Black)
                .clip(RoundedCornerShape(20.dp))
                .background(Brush.linearGradient(listOf(c.gradientStart, c.gradientEnd)))
                .border(1.dp, c.heroBorder, RoundedCornerShape(20.dp))
        )
        Row {
            ModeTabItem(itemLabel = "计算器", itemSelected = activeMode == 0 || activeMode == 1, onItemClick = { onModeClick(0) })
            ModeTabItem(itemLabel = "工具箱", itemSelected = activeMode == 2, onItemClick = { onModeClick(2) })
            ModeTabItem(itemLabel = "我的", itemSelected = activeMode == 3, onItemClick = { onModeClick(3) })
        }
    }
}

/** 单个模式标签（对应鸿蒙 ModeTabItem.ets：选中渐变滑块上白字加粗） */
@Composable
private fun ModeTabItem(itemLabel: String, itemSelected: Boolean, onItemClick: () -> Unit) {
    val c = LocalAppColors.current
    Row(
        modifier = Modifier
            .width(80.dp)
            .height(40.dp)
            .clickable { onItemClick() },
        horizontalArrangement = Arrangement.Center,
        verticalAlignment = Alignment.CenterVertically
    ) {
        Text(
            text = itemLabel,
            fontSize = 13.sp,
            fontWeight = if (itemSelected) FontWeight.Bold else FontWeight.Medium,
            color = if (itemSelected) Color.White else c.textSecondary
        )
    }
}
