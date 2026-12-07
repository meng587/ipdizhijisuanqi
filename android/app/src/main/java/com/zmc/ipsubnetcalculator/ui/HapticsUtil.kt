package com.zmc.ipsubnetcalculator.ui

import android.os.Build
import android.view.HapticFeedbackConstants
import android.view.View

object Haptics {
    fun tick(view: View) {
        view.performHapticFeedback(
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                HapticFeedbackConstants.CLOCK_TICK
            } else {
                HapticFeedbackConstants.VIRTUAL_KEY
            }
        )
    }

    fun success(view: View) {
        view.performHapticFeedback(
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                HapticFeedbackConstants.CONFIRM
            } else {
                HapticFeedbackConstants.VIRTUAL_KEY
            }
        )
    }
}
