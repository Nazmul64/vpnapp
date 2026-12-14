package com.example.sensei_tunnel

import android.content.Context
import android.os.Debug
import android.util.Base64
import java.io.File
import java.security.MessageDigest

/**
 * Encrypted native credential vault with package-name binding and anti-tamper checks.
 * Prevents plaintext extraction of server IP, UUID, REALITY keys, SSH/WG/SlowDNS secrets via jadx/strings.
 */
object TunnelVault {
    private const val EXPECTED_PKG = "com.mktunnel.vpn"
    private const val SALT_SUFFIX = "::MK_VAULT_2026_SHIELD_9941"

    private const val ENC_HOST = "12hfsZbf/ZrgXjM35w=="
    private const val ENC_UUID = "jmkUuZSP4pr1RGE96HaQhtK5e4po3amWvsMm9ONQngNsSSiS"
    private const val ENC_WS_PATH = "wDwa9NKHvc20"
    private const val ENC_CERT_SHA256 = "jTJCtcTZ6pvsFmQ/5DqXg4GwMN44gf+Lu5Qi879QzwRuRSGVJKjVvF5lVUsIS6GoMJNP6xpr3eqVJ1PHnLLqYA=="
    private const val ENC_REALITY_PUB = "1gkb4te5hpC2KDFk5QLw3KvBLIQy3Nvs9fpv07Ylznc/QGvNHbr//UISFQ=="
    private const val ENC_REALITY_SID = "2TVH4pTb4J4="
    private const val ENC_SSH_USER = "iSMU5ficoM2q"
    private const val ENC_SSH_PASS = "mSEf8MaaoJroQjQ="
    private const val ENC_WG_SERVER_PUB = "2yMy68W9nZzzMVZhgz7dyYzZMI8L1vbZ++Jf5JM383lCB3rkF4z32ggoDRI="
    private const val ENC_WG_CLIENT_PRIV = "3R8Y0MqC6+ObCmBonwnx24T2fcNp1PjQuMdX8ZIv+0o7IHrCH/rl5UlhIxI="
    private const val ENC_DNSTT_PUB = "2WNEsZLd5c3oQmA74D7Bg9O2b4w4jqzf78F38ukDywZuFCfCc/vX7QplVUwDQvLzNJhDv0BhienJIQ2VzrO9Nw=="
    private const val ENC_DNSTT_DOMAIN = "mz8CrsqCp922HmdjpivKnp35LA=="

    fun verifyIntegrity(context: Context): Boolean {
        if (context.packageName != EXPECTED_PKG) return false
        if (Debug.isDebuggerConnected()) return false
        try {
            val maps = File("/proc/self/maps")
            if (maps.canRead()) {
                val content = maps.readText().lowercase()
                if (content.contains("frida") || content.contains("xposed") || content.contains("lsposed")) {
                    return false
                }
            }
        } catch (_: Exception) {}
        return true
    }

    private fun decrypt(context: Context, encoded: String): String {
        if (!verifyIntegrity(context)) {
            throw SecurityException("App integrity verification failed")
        }
        val key = MessageDigest.getInstance("SHA-256")
            .digest("${context.packageName}$SALT_SUFFIX".toByteArray(Charsets.UTF_8))
        val raw = Base64.decode(encoded, Base64.DEFAULT)
        val out = ByteArray(raw.size)
        for (i in raw.indices) {
            val k = key[i % key.size].toInt() and 0xFF
            val mask = ((i * 31) + 17) and 0xFF
            out[i] = ((raw[i].toInt() and 0xFF) xor k xor mask).toByte()
        }
        return String(out, Charsets.UTF_8)
    }

    fun host(context: Context): String = decrypt(context, ENC_HOST)
    fun uuid(context: Context): String = decrypt(context, ENC_UUID)
    fun wsPath(context: Context): String = decrypt(context, ENC_WS_PATH)
    fun certSha256(context: Context): String = decrypt(context, ENC_CERT_SHA256)
    fun realityPub(context: Context): String = decrypt(context, ENC_REALITY_PUB)
    fun realitySid(context: Context): String = decrypt(context, ENC_REALITY_SID)
    fun sshUser(context: Context): String = decrypt(context, ENC_SSH_USER)
    fun sshPass(context: Context): String = decrypt(context, ENC_SSH_PASS)
    fun wgServerPub(context: Context): String = decrypt(context, ENC_WG_SERVER_PUB)
    fun wgClientPriv(context: Context): String = decrypt(context, ENC_WG_CLIENT_PRIV)
    fun dnsttPub(context: Context): String = decrypt(context, ENC_DNSTT_PUB)
    fun dnsttDomain(context: Context): String = decrypt(context, ENC_DNSTT_DOMAIN)
}
