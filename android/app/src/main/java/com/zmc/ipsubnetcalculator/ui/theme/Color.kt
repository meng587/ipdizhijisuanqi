package com.zmc.ipsubnetcalculator.ui.theme

import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color

data class AppColors(
    val primary: Color,
    val onPrimary: Color,
    val logoStart: Color,
    val logoEnd: Color,
    val logoText: Color,
    val onError: Color,
    val heroBorder: Color,
    val pageBg: Color,
    val pageBgTop: Color,
    val cardBg: Color,
    val cardBorder: Color,
    val textPrimary: Color,
    val textSecondary: Color,
    val inputBg: Color,
    val sliderTrack: Color,
    val sliderStart: Color,
    val sliderEnd: Color,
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

/** 一套可选主题：颜色 token + 选择器展示信息 */
data class ThemeOption(
    val id: String,
    val label: String,
    val tagline: String,
    val isDark: Boolean,
    val previewStart: Color,
    val previewEnd: Color,
    val colors: AppColors
)

val TechBlueColors = AppColors(
    primary = Color(0xFF3D6BFF),
    onPrimary = Color(0xFFFFFFFF),
    logoStart = Color(0xFF3D6BFF),
    logoEnd = Color(0xFF131C3F),
    logoText = Color(0xFFFFFFFF),
    onError = Color(0xFFFFFFFF),
    heroBorder = Color(0x00000000),
    pageBg = Color(0xFFF4F6FB),
    pageBgTop = Color(0xFFE9EEFC),
    cardBg = Color(0xFFFFFFFF),
    cardBorder = Color(0x140F172A),
    textPrimary = Color(0xFF0F172A),
    textSecondary = Color(0xFF64748B),
    inputBg = Color(0xFFF1F4FA),
    sliderTrack = Color(0xFFE2E8F0),
    sliderStart = Color(0xFF3D6BFF),
    sliderEnd = Color(0xFF22B8E6),
    divider = Color(0xFFE8EDF5),
    errorBg = Color(0xFFFEE2E2),
    errorText = Color(0xFFEF4444),
    gradientStart = Color(0xFF3D6BFF),
    gradientEnd = Color(0xFF131C3F),
    primarySoft = Color(0x143D6BFF),
    primarySoftEnd = Color(0x1422B8E6),
    successText = Color(0xFF059669),
    warnText = Color(0xFFD97706),
    successSoft = Color(0x1410B981),
    warnSoft = Color(0x14F59E0B),
    dangerSoft = Color(0x14EF4444),
    neutralSoft = Color(0x1464748B),
    frostedTint = Color(0x59FFFFFF)
)

val AuroraTealColors = AppColors(
    primary = Color(0xFF0AA6B5),
    onPrimary = Color(0xFFFFFFFF),
    logoStart = Color(0xFF0AA6B5),
    logoEnd = Color(0xFF0B2430),
    logoText = Color(0xFFFFFFFF),
    onError = Color(0xFFFFFFFF),
    heroBorder = Color(0x00000000),
    pageBg = Color(0xFFF2F8F9),
    pageBgTop = Color(0xFFE2F4F7),
    cardBg = Color(0xFFFFFFFF),
    cardBorder = Color(0x140B2430),
    textPrimary = Color(0xFF0F172A),
    textSecondary = Color(0xFF5B7A82),
    inputBg = Color(0xFFEFF6F7),
    sliderTrack = Color(0xFFD9EBEE),
    sliderStart = Color(0xFF0AA6B5),
    sliderEnd = Color(0xFF34D3E8),
    divider = Color(0xFFE2EEF0),
    errorBg = Color(0xFFFEE2E2),
    errorText = Color(0xFFEF4444),
    gradientStart = Color(0xFF0AA6B5),
    gradientEnd = Color(0xFF0B2430),
    primarySoft = Color(0x140AA6B5),
    primarySoftEnd = Color(0x1434D3E8),
    successText = Color(0xFF059669),
    warnText = Color(0xFFD97706),
    successSoft = Color(0x1410B981),
    warnSoft = Color(0x14F59E0B),
    dangerSoft = Color(0x14EF4444),
    neutralSoft = Color(0x145B7A82),
    frostedTint = Color(0x59FFFFFF)
)

val DuskVioletColors = AppColors(
    primary = Color(0xFF6E5BFF),
    onPrimary = Color(0xFFFFFFFF),
    logoStart = Color(0xFF6E5BFF),
    logoEnd = Color(0xFF231A4D),
    logoText = Color(0xFFFFFFFF),
    onError = Color(0xFFFFFFFF),
    heroBorder = Color(0x00000000),
    pageBg = Color(0xFFF5F4FC),
    pageBgTop = Color(0xFFECE9FB),
    cardBg = Color(0xFFFFFFFF),
    cardBorder = Color(0x14231A4D),
    textPrimary = Color(0xFF141230),
    textSecondary = Color(0xFF6B688F),
    inputBg = Color(0xFFF3F2FA),
    sliderTrack = Color(0xFFE3E0F5),
    sliderStart = Color(0xFF6E5BFF),
    sliderEnd = Color(0xFFF472B6),
    divider = Color(0xFFE9E7F4),
    errorBg = Color(0xFFFEE2E2),
    errorText = Color(0xFFEF4444),
    gradientStart = Color(0xFF6E5BFF),
    gradientEnd = Color(0xFF231A4D),
    primarySoft = Color(0x146E5BFF),
    primarySoftEnd = Color(0x14F472B6),
    successText = Color(0xFF059669),
    warnText = Color(0xFFD97706),
    successSoft = Color(0x1410B981),
    warnSoft = Color(0x14F59E0B),
    dangerSoft = Color(0x14EF4444),
    neutralSoft = Color(0x146B688F),
    frostedTint = Color(0x59FFFFFF)
)

val MidnightGoldColors = AppColors(
    primary = Color(0xFFD6B981),
    onPrimary = Color(0xFF18140D),
    logoStart = Color(0xFFE2C58F),
    logoEnd = Color(0xFFBF9D62),
    logoText = Color(0xFF18140D),
    onError = Color(0xFF2A1111),
    heroBorder = Color(0x3DD6B981),
    pageBg = Color(0xFF0A0B0E),
    pageBgTop = Color(0xFF13151A),
    cardBg = Color(0xFF15171C),
    cardBorder = Color(0x1FFFFFFF),
    textPrimary = Color(0xFFF4F2EC),
    textSecondary = Color(0xFF979BA6),
    inputBg = Color(0xFF1D2027),
    sliderTrack = Color(0xFF30343D),
    sliderStart = Color(0xFFBF9D62),
    sliderEnd = Color(0xFFF0D9A8),
    divider = Color(0xFF252932),
    errorBg = Color(0xFF2D1919),
    errorText = Color(0xFFFF9B8F),
    gradientStart = Color(0xFF2A2219),
    gradientEnd = Color(0xFF0E1014),
    primarySoft = Color(0x21C8A96F),
    primarySoftEnd = Color(0x12D6B981),
    successText = Color(0xFF65D6A7),
    warnText = Color(0xFFD8BA84),
    successSoft = Color(0x1F65D6A7),
    warnSoft = Color(0x1FD8BA84),
    dangerSoft = Color(0x26FF9B8F),
    neutralSoft = Color(0x26979BA6),
    frostedTint = Color(0xE614161B)
)

val AppThemes: List<ThemeOption> = listOf(
    ThemeOption(
        id = "tech_blue", label = "科技蓝", tagline = "默认 · 沉稳工程感", isDark = false,
        previewStart = Color(0xFF3D6BFF), previewEnd = Color(0xFF131C3F), colors = TechBlueColors
    ),
    ThemeOption(
        id = "aurora_teal", label = "极光青", tagline = "清爽 · 网络数据感", isDark = false,
        previewStart = Color(0xFF34D3E8), previewEnd = Color(0xFF0B2430), colors = AuroraTealColors
    ),
    ThemeOption(
        id = "dusk_violet", label = "霞光紫", tagline = "年轻 · 渐变灵动", isDark = false,
        previewStart = Color(0xFF6E5BFF), previewEnd = Color(0xFFF472B6), colors = DuskVioletColors
    ),
    ThemeOption(
        id = "midnight_gold", label = "暗夜黑金", tagline = "曜石 · 香槟金", isDark = true,
        previewStart = Color(0xFFD6B981), previewEnd = Color(0xFF14151A), colors = MidnightGoldColors
    )
)

val LightAppColors = TechBlueColors
val DarkAppColors = MidnightGoldColors

val LocalAppColors = staticCompositionLocalOf { TechBlueColors }
