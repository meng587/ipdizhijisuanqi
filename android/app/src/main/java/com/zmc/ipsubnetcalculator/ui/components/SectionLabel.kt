package com.zmc.ipsubnetcalculator.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.zmc.ipsubnetcalculator.ui.theme.LocalAppColors

/** 移植自 HarmonyOS SectionLabel.ets */
@Composable
fun SectionLabel(labelText: String) {
    val c = LocalAppColors.current
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(top = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(6.dp)
    ) {
        Box(
            modifier = Modifier
                .width(4.dp)
                .height(14.dp)
                .clip(RoundedCornerShape(2.dp))
                .background(c.primary)
        )
        Text(
            text = labelText,
            fontSize = 13.sp,
            fontWeight = FontWeight.Medium,
            color = c.textSecondary
        )
    }
}

/** 移植自 HarmonyOS InputError */
@Composable
fun InputError(errorText: String) {
    val c = LocalAppColors.current
    if (errorText.isNotEmpty()) {
        Text(
            text = errorText,
            fontSize = 11.sp,
            color = c.errorText,
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 4.dp)
        )
    }
}
