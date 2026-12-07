package com.zmc.ipsubnetcalculator.ui

import android.widget.Toast
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.AnnotatedString

class CopyFeedback {
    var onCopied: (String) -> Unit = {}
    var triggerBurst: (Float, Float) -> Unit = { _, _ -> }
}

/**
 * 移植自 HarmonyOS 版 CopyUtil.performCopy。
 * 返回一个 lambda：performCopy(feedback, rowId, text, tapX, tapY)
 */
@Composable
fun rememberPerformCopy(): (CopyFeedback, String, String, Float, Float) -> Unit {
    val clipboard = LocalClipboardManager.current
    val context = LocalContext.current
    val view = LocalView.current
    return remember(clipboard, context, view) {
        { feedback: CopyFeedback, rowId: String, text: String, tapX: Float, tapY: Float ->
            clipboard.setText(AnnotatedString(text))
            Toast.makeText(context, "已复制", Toast.LENGTH_SHORT).show()
            Haptics.success(view)
            feedback.onCopied(rowId)
            if (tapX >= 0 && tapY >= 0) {
                feedback.triggerBurst(tapX, tapY)
            }
        }
    }
}
