package com.example.sensei_tunnel

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.VpnService
import android.os.Build
import android.provider.Settings
import android.telephony.SubscriptionManager
import android.telephony.SubscriptionInfo
import android.telephony.TelephonyManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.MessageDigest
import java.util.Locale

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.mktunnel.vpn/service"
    private val VPN_REQUEST_CODE = 2048
    private var pendingVpnResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "prepareVpn" -> {
                    try {
                        val intent = VpnService.prepare(this)
                        if (intent != null) {
                            pendingVpnResult = result
                            startActivityForResult(intent, VPN_REQUEST_CODE)
                        } else {
                            result.success(true)
                        }
                    } catch (e: Exception) {
                        result.success(true)
                    }
                }
                "startVpn" -> {
                    try {
                        val intent = Intent(this, MKVpnService::class.java).apply {
                            action = MKVpnService.ACTION_START
                            putExtra("mode", call.argument<String>("mode") ?: "vless_ws")
                            putExtra("host", call.argument<String>("host") ?: "auto")
                            putExtra("port", call.argument<Int>("port") ?: 443)
                            putExtra("sni", call.argument<String>("sni") ?: "")
                            putExtra("payload", call.argument<String>("payload") ?: "")
                            putExtra("uuid", call.argument<String>("uuid") ?: "auto")
                            putExtra("wsPath", call.argument<String>("wsPath") ?: "auto")
                            putExtra("sshUser", call.argument<String>("sshUser") ?: "auto")
                            putExtra("sshPass", call.argument<String>("sshPass") ?: "auto")
                            putExtra("serverTitle", call.argument<String>("serverTitle") ?: "MK Secure Node")
                            putExtra("useTls", call.argument<Boolean>("useTls") ?: false)
                        }
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            startForegroundService(intent)
                        } else {
                            startService(intent)
                        }
                        result.success(true)
                    } catch (e: Exception) {
                        e.printStackTrace()
                        result.success(false)
                    }
                }
                "stopVpn" -> {
                    try {
                        val intent = Intent(this, MKVpnService::class.java).apply {
                            action = MKVpnService.ACTION_STOP
                        }
                        startService(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        e.printStackTrace()
                        result.success(false)
                    }
                }
                "isVpnRunning" -> {
                    result.success(MKVpnService.isRunning)
                }
                "getTrafficStats" -> {
                    result.success(
                        mapOf(
                            "isRunning" to MKVpnService.isRunning,
                            "uploadSpeedBps" to MKVpnService.uploadSpeedBps,
                            "downloadSpeedBps" to MKVpnService.downloadSpeedBps,
                            "totalUploadBytes" to MKVpnService.totalUploadBytes,
                            "totalDownloadBytes" to MKVpnService.totalDownloadBytes,
                            "lastError" to MKVpnService.lastError,
                            "activeMode" to MKVpnService.activeMode
                        )
                    )
                }
                "updateNotification" -> {
                    val serverTitle = call.argument<String>("serverTitle") ?: "IP Server [0][3] ⚡"
                    val timeLeft = call.argument<String>("timeLeft") ?: "00h:00m:00s"
                    val uploadTraffic = call.argument<String>("uploadTraffic") ?: "0.00 KB"
                    val downloadTraffic = call.argument<String>("downloadTraffic") ?: "0.00 MB"
                    MKVpnService.updateNotification(this, serverTitle, timeLeft, uploadTraffic, downloadTraffic)
                    result.success(true)
                }
                "getNetworkInfo" -> {
                    val info = getCarrierNetworkInfo(this)
                    result.success(info)
                }
                "getDetailedSimInfo" -> {
                    val details = getDetailedSimInfo(this)
                    result.success(details)
                }
                "getDeviceHwid" -> {
                    try {
                        val androidId = Settings.Secure.getString(contentResolver, Settings.Secure.ANDROID_ID)
                            ?: "${Build.MANUFACTURER}-${Build.MODEL}-${Build.BOARD}"
                        val hash = MessageDigest.getInstance("SHA-256")
                            .digest("MK_HWID::$androidId".toByteArray(Charsets.UTF_8))
                            .joinToString("") { "%02X".format(it) }
                            .take(16)
                        result.success("MK-${hash.substring(0, 4)}-${hash.substring(4, 8)}-${hash.substring(8, 12)}-${hash.substring(12, 16)}")
                    } catch (e: Exception) {
                        result.success("")
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == VPN_REQUEST_CODE) {
            val success = (resultCode == Activity.RESULT_OK)
            pendingVpnResult?.success(success)
            pendingVpnResult = null
        }
    }

    private fun getCarrierNetworkInfo(context: Context): String {
        try {
            val tm = context.getSystemService(Context.TELEPHONY_SERVICE) as? TelephonyManager
            var operator = tm?.simOperatorName?.trim()
            if (operator.isNullOrEmpty()) {
                operator = tm?.networkOperatorName?.trim()
            }
            var country = tm?.simCountryIso?.uppercase()?.trim()
            if (country.isNullOrEmpty()) {
                country = tm?.networkCountryIso?.uppercase()?.trim()
            }
            if (country.isNullOrEmpty()) {
                country = Locale.getDefault().country.uppercase()
            }
            if (country.isEmpty()) country = "BD"

            if (!operator.isNullOrEmpty()) {
                val fullName = resolveFullOperatorName(operator, country)
                return "$fullName [$country]"
            }

            // Check if wifi is active
            val cm = context.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
            val active = cm?.activeNetwork
            val caps = cm?.getNetworkCapabilities(active)
            if (caps != null && caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)) {
                return "WiFi [$country]"
            }

            return "Grameenphone [$country]"
        } catch (_: Exception) {
            return "Grameenphone [BD]"
        }
    }

    private fun resolveFullOperatorName(raw: String, country: String): String {
        val lower = raw.lowercase().trim()

        // Bangladesh Operators
        if (lower == "gp" || lower.contains("grameen") || lower == "47001") return "Grameenphone"
        if (lower == "bl" || lower.contains("banglalink") || lower == "47003") return "Banglalink"
        if (lower == "robi" || lower == "aktel" || lower == "47002") return "Robi"
        if (lower.contains("airtel") || lower == "47007") return "Airtel"
        if (lower.contains("teletalk") || lower == "47004") return "Teletalk"

        // Saudi Arabia Operators
        if (lower.contains("mobily") || lower == "42003") return "Mobily"
        if (lower.contains("stc") || lower.contains("jawwy") || lower.contains("aljawal") || lower == "42001") return "STC"
        if (lower.contains("zain") || lower == "42004") return "Zain"
        if (lower.contains("salam") || lower == "42006") return "Salam"
        if (lower.contains("virgin") || lower.contains("red bull")) return "Virgin Mobile"

        // India Operators
        if (lower.contains("jio") || lower.contains("reliance")) return "Jio"
        if (lower.contains("airtel") || lower.contains("bharti")) return "Airtel"
        if (lower.contains("vodafone") || lower.contains("idea") || lower == "vi") return "Vi"
        if (lower.contains("bsnl")) return "BSNL"

        // Middle East & Others
        if (lower.contains("etisalat")) return "Etisalat"
        if (lower.contains("du")) return "du"
        if (lower.contains("ooredoo")) return "Ooredoo"

        // Fallback: title case the name
        return raw.split(" ")
            .filter { it.isNotEmpty() }
            .joinToString(" ") { word ->
                word.lowercase().replaceFirstChar { if (it.isLowerCase()) it.titlecase(Locale.getDefault()) else it.toString() }
            }
    }

    private fun getDetailedSimInfo(context: Context): Map<String, Any?> {
        val result = mutableMapOf<String, Any?>()
        try {
            val tm = context.getSystemService(Context.TELEPHONY_SERVICE) as? TelephonyManager
            var simCountry = tm?.simCountryIso?.uppercase()?.trim() ?: ""
            var simOperator = tm?.simOperatorName?.trim() ?: ""
            var networkCountry = tm?.networkCountryIso?.uppercase()?.trim() ?: ""
            var networkOperator = tm?.networkOperatorName?.trim() ?: ""
            val simOperatorNumeric = tm?.simOperator ?: "" // MCC+MNC (e.g. 50501 or 47001)

            var mcc = ""
            var mnc = ""
            if (simOperatorNumeric.length >= 5) {
                mcc = simOperatorNumeric.substring(0, 3)
                mnc = simOperatorNumeric.substring(3)
            }

            if (simCountry.isEmpty()) {
                simCountry = if (networkCountry.isNotEmpty()) networkCountry else Locale.getDefault().country.uppercase()
            }
            if (simCountry.isEmpty()) simCountry = "BD"

            val isRoaming = tm?.isNetworkRoaming ?: false

            result["sim_country_iso"] = simCountry
            result["sim_operator_name"] = if (simOperator.isNotEmpty()) resolveFullOperatorName(simOperator, simCountry) else "Standard Mobile"
            result["network_country_iso"] = if (networkCountry.isNotEmpty()) networkCountry else simCountry
            result["network_operator_name"] = if (networkOperator.isNotEmpty()) resolveFullOperatorName(networkOperator, networkCountry) else result["sim_operator_name"]
            result["mcc"] = mcc
            result["mnc"] = mnc
            result["is_roaming"] = isRoaming

            // Dual SIM detection via SubscriptionManager
            val simList = mutableListOf<Map<String, String>>()
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP_MR1) {
                try {
                    val sm = context.getSystemService(Context.TELEPHONY_SUBSCRIPTION_SERVICE) as? SubscriptionManager
                    val activeSubs = sm?.activeSubscriptionInfoList
                    if (activeSubs != null) {
                        for (sub in activeSubs) {
                            val subMap = mutableMapOf<String, String>()
                            subMap["slot_index"] = sub.simSlotIndex.toString()
                            subMap["carrier_name"] = sub.carrierName?.toString() ?: ""
                            subMap["country_iso"] = sub.countryIso?.uppercase() ?: simCountry
                            subMap["mcc"] = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) sub.mccString ?: "" else sub.mcc.toString()
                            subMap["mnc"] = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) sub.mncString ?: "" else sub.mnc.toString()
                            simList.add(subMap)
                        }
                    }
                } catch (_: Exception) {}
            }
            result["sim_slots"] = simList
            result["is_dual_sim"] = (simList.size > 1)
        } catch (_: Exception) {
            result["sim_country_iso"] = "BD"
            result["sim_operator_name"] = "Grameenphone"
            result["is_roaming"] = false
            result["is_dual_sim"] = false
        }
        return result
    }
}
