package com.zmc.ipsubnetcalculator.model

import android.util.Log
import java.io.IOException
import java.net.InetSocketAddress
import java.security.MessageDigest
import java.security.cert.X509Certificate
import java.util.Calendar
import java.util.Date
import javax.net.ssl.SSLContext
import javax.net.ssl.SSLSocket
import javax.net.ssl.SSLException
import javax.net.ssl.X509TrustManager
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/** 移植自 HarmonyOS CertInspector.ets */

private const val CERT_CONNECT_TIMEOUT_MS = 10000

class CertificateSummary(
    val subject: String,
    val issuer: String,
    val versionText: String,
    val serialHex: String,
    val signatureAlg: String,
    val publicKeyAlg: String,
    val notBeforeText: String,
    val notAfterText: String,
    val validityText: String,
    val subjectAltNames: String,
    val sha256Fingerprint: String,
    val sha1Fingerprint: String,
    val derLength: Int
)

private fun pad2(value: Int): String {
    return if (value < 10) "0$value" else value.toString()
}

private fun formatCertDate(date: Date): String {
    val cal = Calendar.getInstance()
    cal.time = date
    return "${cal.get(Calendar.YEAR)}-${pad2(cal.get(Calendar.MONTH) + 1)}-" +
        "${pad2(cal.get(Calendar.DAY_OF_MONTH))} " +
        "${pad2(cal.get(Calendar.HOUR_OF_DAY))}:${pad2(cal.get(Calendar.MINUTE))}"
}

private fun buildValidityText(notBefore: Date?, notAfter: Date?): String {
    if (notBefore == null || notAfter == null) {
        return "—"
    }
    val nowMs = System.currentTimeMillis()
    if (nowMs < notBefore.time) {
        val days = Math.ceil((notBefore.time - nowMs) / 86400000.0).toInt()
        return "尚未生效（${days} 天后生效）"
    }
    if (nowMs > notAfter.time) {
        val days = Math.floor((nowMs - notAfter.time) / 86400000.0).toInt()
        return "已过期（过期 ${days} 天）"
    }
    val days = Math.floor((notAfter.time - nowMs) / 86400000.0).toInt()
    if (days >= 365) {
        val years = days / 365
        return "剩余 ${days} 天（约 ${years} 年）"
    }
    return "剩余 ${days} 天"
}

private fun hexWithColons(bytes: ByteArray): String {
    val result = StringBuilder()
    for (i in bytes.indices) {
        if (i > 0) {
            result.append(':')
        }
        val hex = (bytes[i].toInt() and 0xFF).toString(16).uppercase()
        result.append(if (hex.length < 2) "0$hex" else hex)
    }
    return result.toString()
}

private fun shaFingerprint(bytes: ByteArray, algName: String): String {
    val md = MessageDigest.getInstance(algName)
    return hexWithColons(md.digest(bytes))
}

class CertInspector {
    @Volatile
    private var current: SSLSocket? = null

    fun cancel() {
        val tls = current
        current = null
        if (tls != null) {
            try {
                tls.close()
            } catch (error: Exception) {
            }
        }
    }

    private fun closeQuietly(tls: SSLSocket) {
        if (current === tls) {
            current = null
        }
        try {
            tls.close()
        } catch (error: Exception) {
        }
    }

    suspend fun inspect(host: String, port: Int): CertificateSummary {
        return withContext(Dispatchers.IO) {
            this@CertInspector.cancel()
            val trustManager = object : X509TrustManager {
                override fun checkClientTrusted(chain: Array<X509Certificate>, authType: String) {
                }

                override fun checkServerTrusted(chain: Array<X509Certificate>, authType: String) {
                }

                override fun getAcceptedIssuers(): Array<X509Certificate> = arrayOf()
            }
            val sslContext = SSLContext.getInstance("TLS")
            sslContext.init(null, arrayOf(trustManager), null)
            val tls = sslContext.socketFactory.createSocket() as SSLSocket
            current = tls
            try {
                tls.soTimeout = CERT_CONNECT_TIMEOUT_MS
                tls.connect(InetSocketAddress(host, port), CERT_CONNECT_TIMEOUT_MS)
                tls.startHandshake()
                val peerCerts = tls.session.peerCertificates
                var x509: X509Certificate? = null
                if (peerCerts.isNotEmpty() && peerCerts[0] is X509Certificate) {
                    x509 = peerCerts[0] as X509Certificate
                }
                if (x509 == null) {
                    throw IOException("未获取到证书数据（len=-1）")
                }
                val der = x509.encoded
                val derLength = der.size
                if (derLength <= 0) {
                    throw IOException("未获取到证书数据（len=$derLength）")
                }
                val subject = x509.subjectX500Principal.name
                val issuer = x509.issuerX500Principal.name
                val serialHex = x509.serialNumber.toString(16).uppercase()
                val notBefore: Date = x509.notBefore
                val notAfter: Date = x509.notAfter
                var subjectAltNames = ""
                try {
                    val sanArray = x509.subjectAlternativeNames
                    val parts = ArrayList<String>()
                    if (sanArray != null) {
                        for (sanEntry in sanArray) {
                            if (sanEntry.size < 2) {
                                continue
                            }
                            val value = sanEntry[1]
                            val decoded = when (value) {
                                is String -> value
                                is ByteArray -> String(value, Charsets.UTF_8)
                                else -> value?.toString() ?: ""
                            }.trim()
                            if (decoded.isNotEmpty() && !parts.contains(decoded)) {
                                parts.add(decoded)
                            }
                        }
                    }
                    subjectAltNames = parts.joinToString(", ")
                } catch (error: Exception) {
                    subjectAltNames = ""
                }
                var publicKeyAlg = ""
                try {
                    val algNameRaw = x509.publicKey.algorithm
                    if (algNameRaw.isNotEmpty()) {
                        publicKeyAlg = algNameRaw
                    }
                } catch (error: Exception) {
                    publicKeyAlg = ""
                }
                val sha256 = shaFingerprint(der, "SHA-256")
                val sha1 = shaFingerprint(der, "SHA-1")
                var versionText = "—"
                try {
                    versionText = "v${x509.version}"
                } catch (error: Exception) {
                }
                var signatureAlg = "—"
                try {
                    signatureAlg = x509.sigAlgName
                } catch (error: Exception) {
                }
                val summary = CertificateSummary(
                    if (subject.isNotEmpty()) subject else "—",
                    if (issuer.isNotEmpty()) issuer else "—",
                    versionText,
                    if (serialHex.isNotEmpty()) serialHex else "—",
                    signatureAlg,
                    if (publicKeyAlg.isNotEmpty()) publicKeyAlg else "—",
                    formatCertDate(notBefore),
                    formatCertDate(notAfter),
                    buildValidityText(notBefore, notAfter),
                    if (subjectAltNames.isNotEmpty()) subjectAltNames else "—",
                    sha256,
                    sha1,
                    derLength
                )
                closeQuietly(tls)
                summary
            } catch (error: Exception) {
                closeQuietly(tls)
                val msgText = error.message ?: "no-message"
                Log.e("CertInspect", "inspect failed msg=$msgText")
                if (msgText.contains("timed out") || msgText.contains("timeout")) {
                    throw IOException("连接超时，请检查主机地址与端口")
                }
                if (msgText.contains("Connection refused")) {
                    throw IOException("连接被拒绝，目标端口未开放 TLS 服务")
                }
                if (error is SSLException) {
                    throw IOException("TLS 握手失败（2303501），目标可能非 TLS 服务或协议不兼容")
                }
                throw IOException("[-1] $msgText")
            }
        }
    }
}
