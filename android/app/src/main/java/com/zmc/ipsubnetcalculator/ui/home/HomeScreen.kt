package com.zmc.ipsubnetcalculator.ui.home

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Info
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.zmc.ipsubnetcalculator.ui.FUNCS
import com.zmc.ipsubnetcalculator.ui.FuncDef
import com.zmc.ipsubnetcalculator.ui.Haptics
import com.zmc.ipsubnetcalculator.ui.theme.LocalAppColors

/** 主页：顶部 IP 计算器 + 功能宫格（对应鸿蒙版 Index.ets） */
@Composable
fun HomeScreen(onOpenFunc: (FuncDef) -> Unit, onOpenAbout: () -> Unit) {
    val c = LocalAppColors.current
    val view = LocalView.current
    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(Brush.verticalGradient(0f to c.pageBgTop, 0.45f to c.pageBg))
            .statusBarsPadding()
            .padding(horizontal = 16.dp)
            .verticalScroll(rememberScrollState())
            .padding(bottom = 32.dp)
    ) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text(
                text = "IP 计算器",
                fontSize = 22.sp,
                fontWeight = FontWeight.Bold,
                color = c.textPrimary,
                modifier = Modifier
                    .weight(1f)
                    .padding(top = 12.dp)
            )
            Row(
                modifier = Modifier
                    .padding(top = 12.dp)
                    .size(36.dp)
                    .clip(RoundedCornerShape(18.dp))
                    .background(c.cardBg)
                    .border(1.dp, c.cardBorder, RoundedCornerShape(18.dp))
                    .clickable {
                        Haptics.tick(view)
                        onOpenAbout()
                    },
                horizontalArrangement = Arrangement.Center,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Icon(
                    imageVector = Icons.Outlined.Info,
                    contentDescription = null,
                    tint = c.textSecondary,
                    modifier = Modifier.size(18.dp)
                )
            }
        }
        IpCalcSection()
        Spacer(modifier = Modifier.height(4.dp))
        Text(
            text = "网络工具",
            fontSize = 14.sp,
            fontWeight = FontWeight.Bold,
            color = c.textPrimary,
            modifier = Modifier.padding(top = 16.dp, bottom = 8.dp)
        )
        FUNCS.chunked(3).forEach { rowFuncs ->
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                rowFuncs.forEach { func ->
                    Column(
                        modifier = Modifier
                            .weight(1f)
                            .aspectRatio(1.15f)
                            .clip(RoundedCornerShape(16.dp))
                            .background(c.cardBg)
                            .border(1.dp, c.cardBorder, RoundedCornerShape(16.dp))
                            .clickable {
                                Haptics.tick(view)
                                onOpenFunc(func)
                            }
                            .padding(10.dp),
                        horizontalAlignment = Alignment.CenterHorizontally,
                        verticalArrangement = Arrangement.Center
                    ) {
                        Icon(
                            imageVector = func.icon,
                            contentDescription = null,
                            tint = c.primary,
                            modifier = Modifier.size(26.dp)
                        )
                        Spacer(modifier = Modifier.height(8.dp))
                        Text(
                            text = func.label,
                            fontSize = 12.sp,
                            color = c.textPrimary,
                            maxLines = 1
                        )
                    }
                }
                if (rowFuncs.size < 3) {
                    repeat(3 - rowFuncs.size) {
                        Spacer(modifier = Modifier.weight(1f))
                    }
                }
            }
            Spacer(modifier = Modifier.height(10.dp))
        }
    }
}
