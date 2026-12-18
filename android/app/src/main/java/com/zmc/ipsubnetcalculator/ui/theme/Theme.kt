package com.zmc.ipsubnetcalculator.ui.theme

import android.app.Activity
import android.content.Context
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalView
import androidx.core.view.WindowCompat

/** 主题偏好：App 级状态 + SharedPreferences 持久化 */
object ThemeStore {
    private const val PREFS = "app_theme"
    private const val KEY = "theme_id"
    private var loaded = false

    var themeId by mutableStateOf("tech_blue")
        private set

    fun init(context: Context) {
        if (loaded) return
        loaded = true
        val saved = context.applicationContext
            .getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString(KEY, null)
        themeId = AppThemes.firstOrNull { it.id == saved }?.id ?: "tech_blue"
    }

    fun select(context: Context, id: String) {
        val target = AppThemes.firstOrNull { it.id == id } ?: AppThemes[0]
        themeId = target.id
        context.applicationContext
            .getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY, target.id)
            .apply()
    }

    fun current(): ThemeOption = AppThemes.firstOrNull { it.id == themeId } ?: AppThemes[0]
}

@Composable
fun SubnetTheme(themeId: String = ThemeStore.themeId, content: @Composable () -> Unit) {
    val option = AppThemes.firstOrNull { it.id == themeId } ?: AppThemes[0]
    val colors = option.colors
    val darkTheme = option.isDark
    val colorScheme = if (darkTheme) {
        darkColorScheme(
            primary = colors.primary,
            onPrimary = colors.onPrimary,
            background = colors.pageBg,
            onBackground = colors.textPrimary,
            surface = colors.cardBg,
            onSurface = colors.textPrimary,
            error = colors.errorText
        )
    } else {
        lightColorScheme(
            primary = colors.primary,
            onPrimary = colors.onPrimary,
            background = colors.pageBg,
            onBackground = colors.textPrimary,
            surface = colors.cardBg,
            onSurface = colors.textPrimary,
            error = colors.errorText
        )
    }

    val view = LocalView.current
    if (!view.isInEditMode) {
        SideEffect {
            val window = (view.context as? Activity)?.window ?: return@SideEffect
            val controller = WindowCompat.getInsetsController(window, view)
            controller.isAppearanceLightStatusBars = !darkTheme
            controller.isAppearanceLightNavigationBars = !darkTheme
        }
    }

    CompositionLocalProvider(LocalAppColors provides colors) {
        MaterialTheme(colorScheme = colorScheme, content = content)
    }
}
