package com.zmc.ipsubnetcalculator.ui.theme

import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color

data class AppColors(
    val primary: Color,
    val pageBg: Color,
    val pageBgTop: Color,
    val cardBg: Color,
    val cardBorder: Color,
    val textPrimary: Color,
    val textSecondary: Color,
    val inputBg: Color,
    val sliderTrack: Color,
    val divider: Color,
    val errorBg: Color,
    val errorText: Color,
    val gradientStart: Color,
    val gradientEnd: Color,
    val primarySoft: Color,
    val primarySoftEnd: Color,
    val successText: Color,
    val warnText: Color,
    val successSoft: Color,
    val warnSoft: Color,
    val dangerSoft: Color,
    val neutralSoft: Color,
    val frostedTint: Color
)

val LightAppColors = AppColors(
    primary = Color(0xFF3D7BFF),
    pageBg = Color(0xFFF4F6FA),
    pageBgTop = Color(0xFFE9EFFB),
    cardBg = Color(0xFFFFFFFF),
    cardBorder = Color(0x0F000000),
    textPrimary = Color(0xFF1F2430),
    textSecondary = Color(0xFF8A93A6),
    inputBg = Color(0xFFF5F7FA),
    sliderTrack = Color(0xFFE5E9F2),
    divider = Color(0xFFEEEFF2),
    errorBg = Color(0xFFFDECEC),
    errorText = Color(0xFFE84026),
    gradientStart = Color(0xFF3D7BFF),
    gradientEnd = Color(0xFF10141F),
    primarySoft = Color(0x143D7BFF),
    primarySoftEnd = Color(0x147B4DFF),
    successText = Color(0xFF00988C),
    warnText = Color(0xFFD97A00),
    successSoft = Color(0x1400988C),
    warnSoft = Color(0x14D97A00),
    dangerSoft = Color(0x14E84026),
    neutralSoft = Color(0x148A93A6),
    frostedTint = Color(0x59FFFFFF)
)

val DarkAppColors = AppColors(
    primary = Color(0xFF6B9BFF),
    pageBg = Color(0xFF121317),
    pageBgTop = Color(0xFF1A1C26),
    cardBg = Color(0xFF1E1F24),
    cardBorder = Color(0x1FFFFFFF),
    textPrimary = Color(0xFFE8EAF0),
    textSecondary = Color(0xFF9AA3B8),
    inputBg = Color(0xFF2A2B31),
    sliderTrack = Color(0xFF3A3C44),
    divider = Color(0xFF34363E),
    errorBg = Color(0xFF3A2020),
    errorText = Color(0xFFFF8A7A),
    gradientStart = Color(0xFF6B9BFF),
    gradientEnd = Color(0xFF1A2030),
    primarySoft = Color(0x266B9BFF),
    primarySoftEnd = Color(0x268F6BFF),
    successText = Color(0xFF2FBFAF),
    warnText = Color(0xFFF5A623),
    successSoft = Color(0x332FBFAF),
    warnSoft = Color(0x33F5A623),
    dangerSoft = Color(0x33FF8A7A),
    neutralSoft = Color(0x339AA3B8),
    frostedTint = Color(0x661E1F24)
)

val LocalAppColors = staticCompositionLocalOf { LightAppColors }
