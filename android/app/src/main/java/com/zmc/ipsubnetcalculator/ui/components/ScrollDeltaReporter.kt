package com.zmc.ipsubnetcalculator.ui.components

import androidx.compose.foundation.ScrollState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.snapshotFlow

/** 上报滚动方向增量（用于主页 Tab 栏上滑隐藏/下滑显示，对应鸿蒙 handleScrollOffset） */
@Composable
fun ScrollDeltaReporter(scrollState: ScrollState, onScrollDelta: (Int) -> Unit) {
    LaunchedEffect(scrollState) {
        var prev = scrollState.value
        snapshotFlow { scrollState.value }.collect { value ->
            if (value != prev) {
                onScrollDelta(value - prev)
                prev = value
            }
        }
    }
}
