package com.zmc.ipsubnetcalculator.ui.components

import androidx.compose.foundation.border
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsFocusedAsState
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.material3.TextField
import androidx.compose.material3.TextFieldDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.zmc.ipsubnetcalculator.ui.theme.LocalAppColors

/** 与鸿蒙版 TextInput 样式一致的输入框：填充背景、圆角 12，聚焦时白底 + 主题色描边 */
@Composable
fun AppTextField(
    value: String,
    onValueChange: (String) -> Unit,
    modifier: Modifier = Modifier,
    placeholder: String = "",
    isError: Boolean = false,
    singleLine: Boolean = true,
    highlightFocus: Boolean = false,
    monospace: Boolean = false,
    fontSize: TextUnit = 15.sp
) {
    val c = LocalAppColors.current
    val contentColor = if (isError) c.errorText else c.textPrimary
    val interactionSource = remember { MutableInteractionSource() }
    val focused by interactionSource.collectIsFocusedAsState()
    val shape = RoundedCornerShape(12.dp)
    val container = if (highlightFocus && focused) c.cardBg else c.inputBg
    val borderModifier = if (highlightFocus) {
        Modifier.border(
            width = if (focused) 2.dp else 1.dp,
            color = if (focused) c.primary else c.cardBorder,
            shape = shape
        )
    } else {
        Modifier
    }
    TextField(
        value = value,
        onValueChange = onValueChange,
        modifier = modifier
            .fillMaxWidth()
            .height(46.dp)
            .then(borderModifier),
        placeholder = {
            Text(text = placeholder, fontSize = fontSize, color = c.textSecondary)
        },
        textStyle = TextStyle(
            fontSize = fontSize,
            color = contentColor,
            fontFamily = if (monospace) FontFamily.Monospace else FontFamily.Default,
            fontWeight = if (monospace) FontWeight.Medium else FontWeight.Normal
        ),
        singleLine = singleLine,
        shape = shape,
        interactionSource = interactionSource,
        colors = TextFieldDefaults.colors(
            focusedContainerColor = container,
            unfocusedContainerColor = container,
            disabledContainerColor = container,
            focusedIndicatorColor = Color.Transparent,
            unfocusedIndicatorColor = Color.Transparent,
            disabledIndicatorColor = Color.Transparent,
            cursorColor = c.primary,
            focusedTextColor = contentColor,
            unfocusedTextColor = contentColor
        )
    )
}
