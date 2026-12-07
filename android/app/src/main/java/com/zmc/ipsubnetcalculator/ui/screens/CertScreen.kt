package com.zmc.ipsubnetcalculator.ui.screens

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.zmc.ipsubnetcalculator.model.CertInspector
import com.zmc.ipsubnetcalculator.model.sanitizeDigitsText
import com.zmc.ipsubnetcalculator.model.sanitizeDomainText
import com.zmc.ipsubnetcalculator.model.validateCompleteDomain
import com.zmc.ipsubnetcalculator.model.validatePortInput
import com.zmc.ipsubnetcalculator.ui.CopyFeedback
import com.zmc.ipsubnetcalculator.ui.Haptics
import com.zmc.ipsubnetcalculator.ui.IpSubnetRow
import com.zmc.ipsubnetcalculator.ui.components.AppTextField
import com.zmc.ipsubnetcalculator.ui.components.DetailOverlayArea
import com.zmc.ipsubnetcalculator.ui.components.ErrorRowArea
import com.zmc.ipsubnetcalculator.ui.components.InputError
import com.zmc.ipsubnetcalculator.ui.components.PanelScaffold
import com.zmc.ipsubnetcalculator.ui.components.ResultCardArea
import com.zmc.ipsubnetcalculator.ui.components.SectionLabel
import com.zmc.ipsubnetcalculator.ui.rememberPerformCopy
import com.zmc.ipsubnetcalculator.ui.theme.LocalAppColors
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.launch

/** 移植自 HarmonyOS CertPanel.ets（证书查询） */
@Composable
fun CertScreen(onBack: () -> Unit) {
    val c = LocalAppColors.current
    val view = LocalView.current
    val performCopy = rememberPerformCopy()
    val scope = rememberCoroutineScope()

    var hostText by remember { mutableStateOf("") }
    var portText by remember { mutableStateOf("443") }
    var hostError by remember { mutableStateOf("") }
    var portError by remember { mutableStateOf("") }
    var queryRunning by remember { mutableStateOf(false) }
    var errorText by remember { mutableStateOf("") }
    var resultList by remember { mutableStateOf(listOf<IpSubnetRow>()) }
    var showDetail by remember { mutableStateOf(false) }
    var copiedRowId by remember { mutableStateOf("") }
    val inspector = remember { CertInspector() }
    var cancelledFlag by remember { mutableStateOf(false) }

    fun cancelQuery() {
        cancelledFlag = true
        inspector.cancel()
        queryRunning = false
    }

    DisposableEffect(Unit) {
        onDispose {
            cancelQuery()
        }
    }

    fun handleHostChange(text: String) {
        hostText = sanitizeDomainText(text)
        hostError = validateCompleteDomain(hostText)
    }

    fun handlePortChange(text: String) {
        portText = sanitizeDigitsText(text)
        portError = validatePortInput(portText)
    }

    fun startQuery() {
        if (queryRunning) {
            return
        }
        hostError = validateCompleteDomain(hostText)
        portError = validatePortInput(portText)
        if (hostError.isNotEmpty()) {
            return
        }
        val portSource = if (portText.trim().isNotEmpty()) portText else "443"
        val portValue = portSource.trim().toIntOrNull(10)
        if (portValue == null || portValue <= 0 || portValue > 65535) {
            portError = "端口范围 1-65535"
            return
        }
        errorText = ""
        cancelledFlag = false
        queryRunning = true
        scope.launch {
            try {
                val summary = inspector.inspect(hostText.trim(), portValue)
                queryRunning = false
                if (cancelledFlag) {
                    return@launch
                }
                resultList = listOf(
                    IpSubnetRow("cert_subject", "主题（Subject）", summary.subject),
                    IpSubnetRow("cert_issuer", "签发者（Issuer）", summary.issuer),
                    IpSubnetRow("cert_validity", "有效期状态", summary.validityText),
                    IpSubnetRow("cert_not_before", "生效时间", summary.notBeforeText),
                    IpSubnetRow("cert_not_after", "失效时间", summary.notAfterText),
                    IpSubnetRow("cert_version", "证书版本", summary.versionText),
                    IpSubnetRow("cert_serial", "序列号", summary.serialHex),
                    IpSubnetRow("cert_sig_alg", "签名算法", summary.signatureAlg),
                    IpSubnetRow("cert_pub_alg", "公钥算法", summary.publicKeyAlg),
                    IpSubnetRow("cert_san", "备用名称（SAN）", summary.subjectAltNames),
                    IpSubnetRow("cert_sha256", "SHA-256 指纹", summary.sha256Fingerprint),
                    IpSubnetRow("cert_sha1", "SHA-1 指纹", summary.sha1Fingerprint),
                    IpSubnetRow("cert_size", "证书大小（DER）", "${summary.derLength} 字节")
                )
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                queryRunning = false
                if (cancelledFlag) {
                    return@launch
                }
                errorText = "查询失败：${e.message}"
            }
        }
    }

    fun openDetail() {
        if (showDetail) {
            return
        }
        Haptics.tick(view)
        showDetail = true
    }

    fun closeDetail() {
        if (!showDetail) {
            return
        }
        Haptics.tick(view)
        showDetail = false
    }

    fun copyRowValue(rowId: String, text: String) {
        val feedback = CopyFeedback()
        feedback.onCopied = { copiedId -> copiedRowId = copiedId }
        performCopy(feedback, rowId, text, -1f, -1f)
    }

    BackHandler(enabled = showDetail) { closeDetail() }

    PanelScaffold(title = "证书查询", onBack = onBack) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(16.dp))
                .background(c.cardBg)
                .border(1.dp, c.cardBorder, RoundedCornerShape(16.dp))
                .padding(12.dp)
        ) {
            SectionLabel(labelText = "域名或 IP")
            AppTextField(
                value = hostText,
                onValueChange = { text -> handleHostChange(text) },
                placeholder = "例如 www.example.com",
                isError = hostError.isNotEmpty(),
                modifier = Modifier.padding(top = 6.dp)
            )
            InputError(errorText = hostError)
            SectionLabel(labelText = "端口")
            AppTextField(
                value = portText,
                onValueChange = { text -> handlePortChange(text) },
                placeholder = "默认 443",
                isError = portError.isNotEmpty(),
                modifier = Modifier.padding(top = 6.dp)
            )
            InputError(errorText = portError)
        }
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 14.dp)
                .height(48.dp)
                .clip(RoundedCornerShape(24.dp))
                .background(Brush.linearGradient(listOf(c.gradientStart, c.gradientEnd)))
                .clickable(enabled = !queryRunning) { startQuery() },
            contentAlignment = Alignment.Center
        ) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                if (queryRunning) {
                    CircularProgressIndicator(
                        modifier = Modifier.size(18.dp),
                        color = Color.White,
                        strokeWidth = 2.dp
                    )
                }
                Text(
                    text = if (queryRunning) "查询中…" else "开始查询",
                    fontSize = 16.sp,
                    fontWeight = FontWeight.Medium,
                    color = Color.White
                )
            }
        }
        ErrorRowArea(errorText = errorText)
        ResultCardArea(
            resultRows = resultList,
            heroVisible = !showDetail,
            copiedRowId = copiedRowId,
            onOpenDetail = { openDetail() },
            onCopyRow = { rowId, text, _, _ -> copyRowValue(rowId, text) }
        )
    }

    DetailOverlayArea(
        overlayVisible = showDetail,
        resultRows = resultList,
        copiedRowId = copiedRowId,
        onClose = { closeDetail() },
        onCopyRow = { rowId, text, _, _ -> copyRowValue(rowId, text) }
    )
}
