package com.zmc.ipsubnetcalculator

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import com.zmc.ipsubnetcalculator.ui.AppNav
import com.zmc.ipsubnetcalculator.ui.theme.SubnetTheme
import com.zmc.ipsubnetcalculator.ui.theme.ThemeStore

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        ThemeStore.init(applicationContext)
        enableEdgeToEdge()
        setContent {
            SubnetTheme {
                AppNav()
            }
        }
    }
}
