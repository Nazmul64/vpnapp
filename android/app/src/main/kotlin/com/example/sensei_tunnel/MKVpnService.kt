package com.example.sensei_tunnel

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.TrafficStats
import android.net.VpnService
import android.os.Build
import android.os.ParcelFileDescriptor
import android.os.Process
import android.util.Log
import androidx.core.app.NotificationCompat
import libv2ray.CoreCallbackHandler
import libv2ray.CoreController
import libv2ray.Libv2ray
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.net.InetSocketAddress
import java.net.Socket
import java.security.SecureRandom
import java.security.cert.X509Certificate
import java.util.concurrent.Executors
import java.util.concurrent.ScheduledExecutorService
import java.util.concurrent.TimeUnit
import javax.net.ssl.SSLContext
import javax.net.ssl.SSLSocket
import javax.net.ssl.TrustManager
import javax.net.ssl.X509TrustManager

class MKVpnService : VpnService() {

    companion object {
        private const val TAG = "MKVpnService"
        const val ACTION_START = "com.mktunnel.vpn.START"
        const val ACTION_STOP = "com.mktunnel.vpn.STOP"
        const val CHANNEL_ID = "mk_vpn_service_channel"
        const val NOTIFICATION_ID_TIMER = 2026
        const val NOTIFICATION_ID_CONNECTION = 2027
        const val GROUP_KEY_VPN = "com.mktunnel.vpn.NOTIF_GROUP"

        const val DEFAULT_HOST = "89.116.28.187"
        const val DEFAULT_UUID = "a8e93f12-4c28-4679-b1d7-2f3b9071c892"
        const val DEFAULT_WS_PATH = "/mktunnel"
        const val DEFAULT_CERT_SHA256 = "bc35c0934ff04a33d0f6a8a0717ee0f6a405caf4f57d80e8539cc2c19bf1f2c2"
        const val DEFAULT_REALITY_PUB = "9XjbpPU8nX3k5YTlNAzlkeEWy_zElEgE01zmZsLuzBw"
        const val DEFAULT_REALITY_SID = "6d6b3236"
        const val DEFAULT_SSH_USER = "free_user"
        const val DEFAULT_SSH_PASS = "vpnpass2026"
        const val DEFAULT_WG_SERVER_PUB = "4rCkbTN4+ATnSeyyiYfgRohbwGJrIWZKMvkDPEDR0xo="
        const val DEFAULT_WG_CLIENT_PRIV = "2NiPmk8KCzbgORUkav++0mfk4bBgHORx4QkbX3Vmq1A="
        const val DEFAULT_DNSTT_PUB = "6251546e02b40ee3669da72dcdbd3cb4ae6b42de257c396c18579872ed8c434e"
        const val DEFAULT_DNSTT_DOMAIN = "tns.mktunnelvpn.xyz"
        const val DEFAULT_OVPN_CA = """-----BEGIN CERTIFICATE-----
MIIDEzCCAfugAwIBAgIUdxfGnLZCaq7GSBV/hYTUobaOUAwwDQYJKoZIhvcNAQEL
BQAwGTEXMBUGA1UEAwwOTUtUdW5uZWxWUE4tQ0EwHhcNMjYxMTI0MTIxMDE3WhcN
MzYxMTIxMTIxMDE3WjAZMRcwFQYDVQQDDA5NS1R1bm5lbFZQTi1DQTCCASIwDQYJ
KoZIhvcNAQEBBQADggEPADCCAQoCggEBAJpkIqK50eint5xevFreOPJyS+9dr3SK
/61LyX+t4hNUZQGgqGtzbp+ZKxXQHL3RPGjed8SA3ACTcGcnxpY2M/ZVzTQhRz71
PtHa2UKZioBlhOmopVwCECCPlTDnhRh+Ze4NwtlYAYN+Ydr43f6iIfbFxbTPfoQo
jMeAScd83MZwqIw92dzmvjAJFT2i5bKLLHCZVjMJ3anagr06x+4AJw03FnWaMdHB
6kRexIDtCzwM/NTyT7mZtkxQjNXlXDPzddjOzRiRtXMKl+zLhahzjwDA2E1BQjZo
ORrsI8lgWR/gMsIvmXK2evdzfG2rdNe96+6WOUhBKtHs+HsMS47GNJcCAwEAAaNT
MFEwHQYDVR0OBBYEFBrKb1+eOOgCqPA/GSkXcKwN/wHwMB8GA1UdIwQYMBaAFBrK
b1+eOOgCqPA/GSkXcKwN/wHwMA8GA1UdEwEB/wQFMAMBAf8wDQYJKoZIhvcNAQEL
BQADggEBAB/v8h1Xswf6JZOPXNfgKOiMoxvGAsmZChDgXmBCxmH+BwOlEGvsnoTj
0o+hdDy0MYlXa7Q39cW8TyWrFM43n7P2ekutaEsYrRzC3VQERkZu3QFUNenhraZ2
bt+8EkECpwTNETT+rksmd1EzwPwQV0U42DQDC2Nqy5FdMIKoFqdkgMQh0eiANkxL
pCMaUafivQ0/vI8xseowd/+/ukOdaema2AL5NAtqUe+mPkB8qctGsFMk5Wj2zehS
OiWjTdWimRAslChqCB8l99ELLjedkmCAcwAE0qMkIKyp/sgdqy6BnwtgKwIlaq7h
zjDO12LzvDRMNTQOJPI5IFR/Tet2UQs=
-----END CERTIFICATE-----"""
        const val LOCAL_DNSTT_PORT = 17000
        const val LOCAL_OVPN_SOCKS_PORT = 10810

        @Volatile
        var isRunning: Boolean = false
            private set

        @Volatile
        var instance: MKVpnService? = null
            private set

        @Volatile
        var totalUploadBytes: Long = 0L
            private set

        @Volatile
        var totalDownloadBytes: Long = 0L
            private set

        @Volatile
        var uploadSpeedBps: Long = 0L
            private set

        @Volatile
        var downloadSpeedBps: Long = 0L
            private set

        @Volatile
        var lastError: String = ""
            private set

        @Volatile
        var activeMode: String = "vless"
            private set

        fun updateNotification(
            context: Context,
            serverTitle: String,
            timeLeft: String,
            uploadTraffic: String,
            downloadTraffic: String
        ) {
            instance?.updateLiveNotification(serverTitle, timeLeft, uploadTraffic, downloadTraffic)
        }
    }

    private var vpnInterface: ParcelFileDescriptor? = null
    private var coreController: CoreController? = null
    private var sshTunnel: SshSocksTunnel? = null
    private var dnsttProcess: java.lang.Process? = null
    private var ovpnProcess: java.lang.Process? = null
    private var workerExecutor = Executors.newSingleThreadExecutor()
    private var statsScheduler: ScheduledExecutorService? = null
    private var lastUidTxBytes: Long = -1L
    private var lastUidRxBytes: Long = -1L

    private var currentServerTitle: String = "Contabo Europe Node"
    private var currentTimeLeft: String = "01h:00m:00s"
    private var currentUploadTraffic: String = "0.00 KB"
    private var currentDownloadTraffic: String = "0.00 KB"

    override fun onCreate() {
        super.onCreate()
        instance = this
        createNotificationChannel()
        try {
            Libv2ray.initCoreEnv(filesDir.absolutePath, "")
        } catch (e: Exception) {
            Log.e(TAG, "Libv2ray.initCoreEnv error: ${e.message}")
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        instance = this
        val action = intent?.action ?: ACTION_START
        if (action == ACTION_STOP) {
            stopVpnTunnel()
            return START_NOT_STICKY
        }

        val mode = intent?.getStringExtra("mode") ?: "vless_ws"
        val host = intent?.getStringExtra("host")?.takeIf { it.isNotBlank() } ?: DEFAULT_HOST
        val port = intent?.getIntExtra("port", 80) ?: 80
        val sni = intent?.getStringExtra("sni") ?: ""
        val payload = intent?.getStringExtra("payload") ?: ""
        val uuid = intent?.getStringExtra("uuid")?.takeIf { it.isNotBlank() } ?: DEFAULT_UUID
        val wsPath = intent?.getStringExtra("wsPath")?.takeIf { it.isNotBlank() } ?: DEFAULT_WS_PATH
        val sshUser = intent?.getStringExtra("sshUser")?.takeIf { it.isNotBlank() } ?: DEFAULT_SSH_USER
        val sshPass = intent?.getStringExtra("sshPass")?.takeIf { it.isNotBlank() } ?: DEFAULT_SSH_PASS
        val serverTitle = intent?.getStringExtra("serverTitle")?.takeIf { it.isNotBlank() } ?: "Contabo Node ($host)"
        val useTls = intent?.getBooleanExtra("useTls", false) ?: false

        currentServerTitle = serverTitle
        lastError = ""

        val pendingIntent = getAppPendingIntent()
        val timerNotification = buildTimerNotification(currentTimeLeft, pendingIntent)
        startForeground(NOTIFICATION_ID_TIMER, timerNotification)

        val connNotification = buildConnectionNotification(currentServerTitle, currentUploadTraffic, currentDownloadTraffic, pendingIntent)
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
        manager?.notify(NOTIFICATION_ID_CONNECTION, connNotification)

        startVpnTunnel(
            mode = mode,
            host = host,
            port = port,
            sni = sni,
            payload = payload,
            uuid = uuid,
            wsPath = wsPath,
            sshUser = sshUser,
            sshPass = sshPass,
            useTls = useTls
        )
        return START_STICKY
    }

    override fun onRevoke() {
        Log.w(TAG, "VPN permission revoked by system")
        stopVpnTunnel()
        super.onRevoke()
    }

    fun updateLiveNotification(serverTitle: String, timeLeft: String, uploadTraffic: String, downloadTraffic: String) {
        if (!isRunning) return
        currentServerTitle = serverTitle
        currentTimeLeft = timeLeft
        currentUploadTraffic = uploadTraffic
        currentDownloadTraffic = downloadTraffic

        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
        val pendingIntent = getAppPendingIntent()

        manager.notify(NOTIFICATION_ID_TIMER, buildTimerNotification(timeLeft, pendingIntent))
        manager.notify(NOTIFICATION_ID_CONNECTION, buildConnectionNotification(serverTitle, uploadTraffic, downloadTraffic, pendingIntent))
    }

    private fun getAppPendingIntent(): PendingIntent? {
        val launchIntent = packageManager.getLaunchIntentForPackage(packageName) ?: return null
        return PendingIntent.getActivity(
            this,
            0,
            launchIntent,
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }
        )
    }

    private fun buildTimerNotification(timeLeft: String, pendingIntent: PendingIntent?): Notification {
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("VPN TIMER: Running")
            .setContentText("Time Left: $timeLeft")
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setGroup(GROUP_KEY_VPN)
            .setContentIntent(pendingIntent)
            .build()
    }

    private fun buildConnectionNotification(
        serverTitle: String,
        upload: String,
        download: String,
        pendingIntent: PendingIntent?
    ): Notification {
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("Connected to $serverTitle")
            .setContentText("↑ $upload - ↓ $download")
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setGroup(GROUP_KEY_VPN)
            .setContentIntent(pendingIntent)
            .build()
    }

    private fun startVpnTunnel(
        mode: String,
        host: String,
        port: Int,
        sni: String,
        payload: String,
        uuid: String,
        wsPath: String,
        sshUser: String,
        sshPass: String,
        useTls: Boolean
    ) {
        if (isRunning && vpnInterface != null && coreController?.isRunning == true) {
            return
        }

        if (workerExecutor.isShutdown) {
            workerExecutor = Executors.newSingleThreadExecutor()
        }

        workerExecutor.submit {
            try {
                totalUploadBytes = 0L
                totalDownloadBytes = 0L
                uploadSpeedBps = 0L
                downloadSpeedBps = 0L
                lastError = ""

                // Build Android TUN interface
                val builder = Builder()
                builder.setSession("MK Tunnel VPN")
                builder.setMtu(1360)
                builder.addAddress("10.8.0.2", 24)
                builder.addDnsServer("1.1.1.1")
                builder.addDnsServer("8.8.8.8")
                builder.addRoute("0.0.0.0", 0)
                try {
                    builder.addDisallowedApplication(packageName)
                } catch (_: Exception) {}

                val pfd = builder.establish()
                if (pfd == null) {
                    lastError = "Failed to establish Android VPN TUN interface"
                    stopVpnTunnel()
                    return@submit
                }
                vpnInterface = pfd

                val modeLower = mode.lowercase()
                val isWireGuard = modeLower.contains("wireguard") || modeLower == "wg"
                val isSlowDns = modeLower.contains("slowdns") || modeLower.contains("dnstt")
                val isOpenVpn = modeLower.contains("openvpn") || modeLower.contains("ovpn")
                val isSshMode = modeLower.contains("ssh") || modeLower.contains("http_direct")

                val xrayConfigJson = if (isWireGuard) {
                    activeMode = "wireguard"
                    val wgPort = if (port == 1194 || port == 22 || port == 80 || port == 8443) 51820 else port
                    buildXrayWireguardConfigJson(
                        host = host,
                        port = wgPort,
                        privateKey = DEFAULT_WG_CLIENT_PRIV,
                        serverPublicKey = DEFAULT_WG_SERVER_PUB
                    )
                } else if (isSlowDns) {
                    activeMode = "slowdns"
                    val libPath = File(applicationInfo.nativeLibraryDir, "libdnstt.so")
                    if (!libPath.exists()) {
                        throw IllegalStateException("SlowDNS native library missing")
                    }
                    val dnsEndpoint = "$host:5300"
                    val pb = ProcessBuilder(
                        libPath.absolutePath,
                        "-udp", dnsEndpoint,
                        "-pubkey", DEFAULT_DNSTT_PUB,
                        DEFAULT_DNSTT_DOMAIN,
                        "127.0.0.1:$LOCAL_DNSTT_PORT"
                    )
                    pb.redirectErrorStream(true)
                    dnsttProcess = pb.start()

                    var dnsttReady = false
                    for (attempt in 0 until 20) {
                        if (dnsttProcess?.isAlive != true) break
                        try {
                            Socket().use { s ->
                                s.connect(InetSocketAddress("127.0.0.1", LOCAL_DNSTT_PORT), 250)
                            }
                            dnsttReady = true
                            break
                        } catch (_: Exception) {
                            Thread.sleep(200)
                        }
                    }
                    if (!dnsttReady && dnsttProcess?.isAlive != true) {
                        throw IllegalStateException("SlowDNS daemon exited unexpectedly")
                    }

                    val ssh = SshSocksTunnel(this)
                    ssh.start(
                        host = "127.0.0.1",
                        port = LOCAL_DNSTT_PORT,
                        username = sshUser,
                        password = sshPass,
                        transportMode = "direct",
                        sniHost = "",
                        customPayload = ""
                    )
                    sshTunnel = ssh
                    buildXraySocksConfigJson(SshSocksTunnel.LOCAL_SOCKS_PORT)
                } else if (isOpenVpn) {
                    activeMode = "openvpn"
                    val libPath = File(applicationInfo.nativeLibraryDir, "libovpn.so")
                    if (!libPath.exists()) {
                        throw IllegalStateException("OpenVPN native library missing")
                    }
                    val caFile = File(filesDir, "mk_ovpn_ca.pem")
                    caFile.writeText(DEFAULT_OVPN_CA)

                    val useOvpnWs = modeLower.contains("ws")
                    val useOvpnSsl = modeLower.contains("ssl") || useTls
                    val ovpnPort = when {
                        useOvpnSsl -> 8443
                        useOvpnWs -> 80
                        else -> 1194
                    }

                    val cmd = mutableListOf(
                        libPath.absolutePath,
                        "-remote", host,
                        "-port", ovpnPort.toString(),
                        "-proto", "tcp",
                        "-user", sshUser,
                        "-pass", sshPass,
                        "-ca", caFile.absolutePath,
                        "-socks", "127.0.0.1:$LOCAL_OVPN_SOCKS_PORT",
                        "-timeout", "20"
                    )
                    if (useOvpnWs) cmd.add("-ws")
                    if (useOvpnSsl) cmd.add("-ssl")
                    if (sni.isNotBlank()) {
                        cmd.add("-sni")
                        cmd.add(sni)
                    }
                    if (payload.isNotBlank()) {
                        cmd.add("-payload")
                        cmd.add(payload)
                    }

                    val pb = ProcessBuilder(cmd)
                    pb.redirectErrorStream(true)
                    val proc = pb.start()
                    ovpnProcess = proc

                    var ovpnReady = false
                    for (attempt in 0 until 60) {
                        if (!proc.isAlive) break
                        try {
                            Socket().use { s ->
                                s.connect(InetSocketAddress("127.0.0.1", LOCAL_OVPN_SOCKS_PORT), 200)
                            }
                            ovpnReady = true
                            break
                        } catch (_: Exception) {
                            Thread.sleep(250)
                        }
                    }
                    if (!ovpnReady) {
                        val errMsg = try {
                            proc.inputStream.bufferedReader().readText().take(240).ifBlank { "OpenVPN handshake timeout" }
                        } catch (_: Exception) { "OpenVPN handshake timeout" }
                        throw IllegalStateException(errMsg)
                    }
                    buildXraySocksConfigJson(LOCAL_OVPN_SOCKS_PORT)
                } else if (isSshMode) {
                    activeMode = "ssh_socks"
                    val ssh = SshSocksTunnel(this)
                    val targetPort = when {
                        modeLower.contains("ssl") || useTls -> if (port == 22 || port == 80) 8443 else port
                        modeLower.contains("direct") && !modeLower.contains("http") -> 22
                        else -> if (port == 22) 80 else port
                    }
                    val transport = when {
                        modeLower.contains("ssl") || useTls -> "ssl"
                        modeLower.contains("direct") && !modeLower.contains("http") -> "direct"
                        else -> "ws"
                    }
                    ssh.start(
                        host = host,
                        port = targetPort,
                        username = sshUser,
                        password = sshPass,
                        transportMode = transport,
                        sniHost = sni,
                        customPayload = payload
                    )
                    sshTunnel = ssh
                    buildXraySocksConfigJson(SshSocksTunnel.LOCAL_SOCKS_PORT)
                } else if (modeLower.contains("vmess")) {
                    val vmessHost = effectiveSni(host, sni)
                    val vmessPort = when {
                        port == 80 || port == 8080 -> port
                        probeWebSocketPort(host, 80, "/vmess", vmessHost) -> 80
                        probeWebSocketPort(host, 8080, "/vmess", vmessHost) -> 8080
                        else -> 0
                    }
                    if (vmessPort != 0) {
                        activeMode = "vmess_ws"
                        buildXrayVmessConfigJson(
                            host = host,
                            port = vmessPort,
                            uuid = uuid,
                            wsPath = "/vmess",
                            sniHost = sni
                        )
                    } else if (probeTlsPort(host, 443, vmessHost)) {
                        activeMode = "vless_tls"
                        buildXrayVlessConfigJson(
                            host = host,
                            port = 443,
                            uuid = uuid,
                            wsPath = wsPath,
                            sniHost = sni,
                            useTls = true
                        )
                    } else if (probeTlsPort(host, 8443, vmessHost)) {
                        activeMode = "vless_tls"
                        buildXrayVlessConfigJson(
                            host = host,
                            port = 8443,
                            uuid = uuid,
                            wsPath = wsPath,
                            sniHost = sni,
                            useTls = true
                        )
                    } else {
                        throw IllegalStateException("Server unreachable on ports 80, 8080, 443, 8443 from your network")
                    }
                } else {
                    val effectiveHost = effectiveSni(host, sni)
                    val preferredTlsPorts = when {
                        useTls && port in listOf(443, 8443) -> listOf(port, if (port == 443) 8443 else 443).distinct()
                        else -> listOf(443, 8443)
                    }
                    var chosenConfig: String? = null

                    // Worldwide censorship bypass: when no custom SIM-pack SNI is forced,
                    // prefer VLESS + XTLS-Vision + REALITY on port 443 (indistinguishable from genuine TLS 1.3).
                    if (sni.isBlank()) {
                        val realityTargets = listOf("www.samsung.com", "www.microsoft.com")
                        for (realitySni in realityTargets) {
                            if (probeTlsPort(host, 443, realitySni)) {
                                activeMode = "vless_reality"
                                Log.i(TAG, "Probed VLESS REALITY Vision $host:443 (SNI=$realitySni) -> OK")
                                chosenConfig = buildXrayVlessRealityConfigJson(
                                    host = host,
                                    port = 443,
                                    uuid = uuid,
                                    serverName = realitySni
                                )
                                break
                            }
                            Log.w(TAG, "REALITY probe failed on $host:443 (SNI=$realitySni)")
                        }
                    }

                    if (chosenConfig == null) {
                        for (tlsPort in preferredTlsPorts) {
                            if (probeTlsPort(host, tlsPort, effectiveHost)) {
                                activeMode = "vless_tls"
                                Log.i(TAG, "Probed VLESS TLS route $host:$tlsPort (SNI=$effectiveHost) -> OK")
                                chosenConfig = buildXrayVlessConfigJson(
                                    host = host,
                                    port = tlsPort,
                                    uuid = uuid,
                                    wsPath = wsPath,
                                    sniHost = sni,
                                    useTls = true
                                )
                                break
                            }
                            Log.w(TAG, "TLS probe failed on $host:$tlsPort (SNI=$effectiveHost)")
                        }
                    }

                    if (chosenConfig == null && probeWebSocketPort(host, 80, "/vmess", effectiveHost)) {
                        activeMode = "vmess_ws"
                        Log.i(TAG, "Probed VMess WS fallback $host:80 -> OK")
                        chosenConfig = buildXrayVmessConfigJson(
                            host = host,
                            port = 80,
                            uuid = uuid,
                            wsPath = "/vmess",
                            sniHost = sni
                        )
                    }

                    if (chosenConfig == null && probeWebSocketPort(host, 8080, wsPath, effectiveHost)) {
                        activeMode = "vless_ws"
                        Log.i(TAG, "Probed VLESS WS fallback $host:8080 -> OK")
                        chosenConfig = buildXrayVlessConfigJson(
                            host = host,
                            port = 8080,
                            uuid = uuid,
                            wsPath = wsPath,
                            sniHost = sni,
                            useTls = false
                        )
                    }

                    chosenConfig
                        ?: throw IllegalStateException("Server unreachable on ports 443, 8443, 80, 8080. Check network or try SlowDNS / SNI.")
                }

                val controller = Libv2ray.newCoreController(object : CoreCallbackHandler {
                    override fun onEmitStatus(p0: Long, p1: String?): Long {
                        Log.i(TAG, "Xray status [$p0]: $p1")
                        return 0
                    }

                    override fun shutdown(): Long {
                        Log.i(TAG, "Xray core shutdown callback")
                        return 0
                    }

                    override fun startup(): Long {
                        Log.i(TAG, "Xray core startup callback")
                        return 0
                    }
                })

                coreController = controller
                try {
                    controller.startLoop(xrayConfigJson, pfd.fd)
                } catch (e: Exception) {
                    if (activeMode == "vless_reality" || activeMode == "vless_tls") {
                        Log.w(TAG, "$activeMode startLoop failed (${e.message}), trying VMess WS 80...")
                        activeMode = "vmess_ws"
                        val vmessFallback = buildXrayVmessConfigJson(
                            host = host,
                            port = 80,
                            uuid = uuid,
                            wsPath = "/vmess",
                            sniHost = sni
                        )
                        controller.startLoop(vmessFallback, pfd.fd)
                    } else {
                        throw e
                    }
                }
                val uid = Process.myUid()
                lastUidTxBytes = TrafficStats.getUidTxBytes(uid)
                lastUidRxBytes = TrafficStats.getUidRxBytes(uid)
                isRunning = true
                startStatsPolling()
                Log.i(TAG, "Real VPN Tunnel active ($activeMode) -> $host (tunFd=${pfd.fd})")
            } catch (e: Exception) {
                Log.e(TAG, "Tunnel startup error: ${e.message}", e)
                lastError = e.message ?: "Tunnel connection failed"
                stopVpnTunnel()
            }
        }
    }

    private fun startStatsPolling() {
        statsScheduler?.shutdownNow()
        statsScheduler = Executors.newSingleThreadScheduledExecutor()
        statsScheduler?.scheduleAtFixedRate({
            try {
                if (!isRunning) return@scheduleAtFixedRate
                val statsStr = coreController?.queryAllOutboundTrafficStats() ?: ""
                var xrayUp = 0L
                var xrayDown = 0L
                if (statsStr.isNotBlank()) {
                    val entries = statsStr.split(";")
                    for (entry in entries) {
                        if (entry.isBlank()) continue
                        val parts = entry.split(",")
                        if (parts.size == 3) {
                            val tag = parts[0]
                            val dir = parts[1]
                            val value = parts[2].toLongOrNull() ?: 0L
                            if (tag == "proxy" || tag == "dns-out") {
                                if (dir == "uplink") xrayUp += value
                                if (dir == "downlink") xrayDown += value
                            }
                        }
                    }
                }

                // Kernel UID socket byte counters capture Xray & SSH traffic accurately
                val uid = Process.myUid()
                val curTx = TrafficStats.getUidTxBytes(uid)
                val curRx = TrafficStats.getUidRxBytes(uid)
                var uidUp = 0L
                var uidDown = 0L
                if (curTx >= 0L) {
                    if (lastUidTxBytes >= 0L) {
                        uidUp = (curTx - lastUidTxBytes).coerceAtLeast(0L)
                    }
                    lastUidTxBytes = curTx
                }
                if (curRx >= 0L) {
                    if (lastUidRxBytes >= 0L) {
                        uidDown = (curRx - lastUidRxBytes).coerceAtLeast(0L)
                    }
                    lastUidRxBytes = curRx
                }

                val deltaUp = maxOf(xrayUp, uidUp)
                val deltaDown = maxOf(xrayDown, uidDown)
                uploadSpeedBps = deltaUp
                downloadSpeedBps = deltaDown
                totalUploadBytes += deltaUp
                totalDownloadBytes += deltaDown
            } catch (_: Exception) {}
        }, 1, 1, TimeUnit.SECONDS)
    }

    private fun effectiveSni(host: String, sniHost: String): String {
        val trimmedSni = sniHost.trim()
        if (trimmedSni.isNotBlank()) return trimmedSni
        val trimmedHost = host.trim()
        val isIpv4 = Regex("^\\d{1,3}(\\.\\d{1,3}){3}$").matches(trimmedHost)
        return if (isIpv4) "mktunnelvpn.xyz" else trimmedHost
    }

    private fun probeTlsPort(host: String, port: Int, sni: String, timeoutMs: Int = 4000): Boolean {
        return try {
            val rawSocket = Socket()
            protect(rawSocket)
            rawSocket.soTimeout = timeoutMs
            rawSocket.connect(InetSocketAddress(host, port), timeoutMs)
            val trustAll = arrayOf<TrustManager>(object : X509TrustManager {
                override fun checkClientTrusted(chain: Array<X509Certificate>, authType: String) {}
                override fun checkServerTrusted(chain: Array<X509Certificate>, authType: String) {}
                override fun getAcceptedIssuers(): Array<X509Certificate> = emptyArray()
            })
            val ctx = SSLContext.getInstance("TLS")
            ctx.init(null, trustAll, SecureRandom())
            val sslSock = ctx.socketFactory.createSocket(rawSocket, sni, port, true) as SSLSocket
            sslSock.use {
                it.soTimeout = timeoutMs
                it.startHandshake()
                it.session != null && it.session.isValid
            }
        } catch (e: Exception) {
            Log.w(TAG, "probeTlsPort($host:$port) failed: ${e.message}")
            false
        }
    }

    private fun probeWebSocketPort(
        host: String,
        port: Int,
        wsPath: String,
        hostHeader: String,
        timeoutMs: Int = 3500
    ): Boolean {
        return try {
            val sock = Socket()
            protect(sock)
            sock.soTimeout = timeoutMs
            sock.connect(InetSocketAddress(host, port), timeoutMs)
            sock.use { s ->
                val path = if (wsPath.startsWith("/")) wsPath else "/$wsPath"
                val req = (
                    "GET $path HTTP/1.1\r\n" +
                        "Host: $hostHeader\r\n" +
                        "Upgrade: websocket\r\n" +
                        "Connection: Upgrade\r\n" +
                        "Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==\r\n" +
                        "Sec-WebSocket-Version: 13\r\n\r\n"
                    ).toByteArray(Charsets.US_ASCII)
                s.getOutputStream().write(req)
                s.getOutputStream().flush()
                val buf = ByteArray(256)
                val n = s.getInputStream().read(buf)
                if (n <= 0) return false
                val resp = String(buf, 0, n, Charsets.US_ASCII)
                resp.contains("101")
            }
        } catch (e: Exception) {
            Log.w(TAG, "probeWebSocketPort($host:$port) failed: ${e.message}")
            false
        }
    }

    private fun buildXrayConfigWithProxy(proxyOutbound: JSONObject): String {
        val root = JSONObject()
        root.put("log", JSONObject().put("loglevel", "warning"))
        root.put("stats", JSONObject())
        root.put(
            "policy",
            JSONObject()
                .put("levels", JSONObject().put("0", JSONObject().put("statsUserUplink", true).put("statsUserDownlink", true)))
                .put("system", JSONObject().put("statsOutboundUplink", true).put("statsOutboundDownlink", true))
        )
        root.put(
            "dns",
            JSONObject().put(
                "servers",
                JSONArray().put("1.1.1.1").put("8.8.8.8")
            )
        )
        val tunInbound = JSONObject()
            .put("tag", "tun-in")
            .put("protocol", "tun")
            .put(
                "settings",
                JSONObject()
                    .put("name", "tun0")
                    .put("mtu", 1360)
                    .put("userLevel", 0)
            )
            .put(
                "sniffing",
                JSONObject()
                    .put("enabled", true)
                    .put("destOverride", JSONArray().put("http").put("tls").put("quic"))
                    .put("routeOnly", false)
            )
        root.put("inbounds", JSONArray().put(tunInbound))

        val dnsOutbound = JSONObject()
            .put("tag", "dns-out")
            .put("protocol", "dns")
        val directOutbound = JSONObject()
            .put("tag", "direct")
            .put("protocol", "freedom")
        root.put("outbounds", JSONArray().put(proxyOutbound).put(dnsOutbound).put(directOutbound))

        val rules = JSONArray()
            .put(
                JSONObject()
                    .put("type", "field")
                    .put("inboundTag", JSONArray().put("tun-in"))
                    .put("port", "53")
                    .put("outboundTag", "dns-out")
            )
            .put(
                JSONObject()
                    .put("type", "field")
                    .put("inboundTag", JSONArray().put("tun-in"))
                    .put("network", "tcp,udp")
                    .put("outboundTag", "proxy")
            )
        root.put(
            "routing",
            JSONObject()
                .put("domainStrategy", "AsIs")
                .put("rules", rules)
        )
        return root.toString()
    }

    private fun buildXrayVlessRealityConfigJson(
        host: String,
        port: Int,
        uuid: String,
        serverName: String
    ): String {
        val user = JSONObject()
            .put("id", uuid)
            .put("encryption", "none")
            .put("flow", "xtls-rprx-vision")
            .put("level", 0)
        val vnextItem = JSONObject()
            .put("address", host)
            .put("port", port)
            .put("users", JSONArray().put(user))
        val streamSettings = JSONObject()
            .put("network", "tcp")
            .put("security", "reality")
            .put(
                "realitySettings",
                JSONObject()
                    .put("show", false)
                    .put("fingerprint", "chrome")
                    .put("serverName", serverName)
                    .put("publicKey", DEFAULT_REALITY_PUB)
                    .put("shortId", DEFAULT_REALITY_SID)
                    .put("spiderX", "/")
            )
        val proxyOutbound = JSONObject()
            .put("tag", "proxy")
            .put("protocol", "vless")
            .put("settings", JSONObject().put("vnext", JSONArray().put(vnextItem)))
            .put("streamSettings", streamSettings)
        return buildXrayConfigWithProxy(proxyOutbound)
    }

    private fun buildXrayVlessConfigJson(
        host: String,
        port: Int,
        uuid: String,
        wsPath: String,
        sniHost: String,
        useTls: Boolean
    ): String {
        val root = JSONObject()
        root.put("log", JSONObject().put("loglevel", "warning"))
        root.put("stats", JSONObject())
        root.put(
            "policy",
            JSONObject()
                .put("levels", JSONObject().put("0", JSONObject().put("statsUserUplink", true).put("statsUserDownlink", true)))
                .put("system", JSONObject().put("statsOutboundUplink", true).put("statsOutboundDownlink", true))
        )

        root.put(
            "dns",
            JSONObject().put(
                "servers",
                JSONArray().put("1.1.1.1").put("8.8.8.8")
            )
        )

        val tunInbound = JSONObject()
            .put("tag", "tun-in")
            .put("protocol", "tun")
            .put(
                "settings",
                JSONObject()
                    .put("name", "tun0")
                    .put("mtu", 1360)
                    .put("userLevel", 0)
            )
            .put(
                "sniffing",
                JSONObject()
                    .put("enabled", true)
                    .put("destOverride", JSONArray().put("http").put("tls").put("quic"))
                    .put("routeOnly", false)
            )
        root.put("inbounds", JSONArray().put(tunInbound))

        val user = JSONObject()
            .put("id", uuid)
            .put("encryption", "none")
            .put("level", 0)
        val vnextItem = JSONObject()
            .put("address", host)
            .put("port", port)
            .put("users", JSONArray().put(user))

        val wsHost = effectiveSni(host, sniHost)
        val streamSettings = JSONObject()
            .put("network", "ws")
            .put(
                "wsSettings",
                JSONObject()
                    .put("path", wsPath)
                    .put("host", wsHost)
            )

        if (useTls) {
            streamSettings.put("security", "tls")
            streamSettings.put(
                "tlsSettings",
                JSONObject()
                    .put("pinnedPeerCertSha256", DEFAULT_CERT_SHA256)
                    .put("serverName", wsHost)
                    .put("alpn", JSONArray().put("http/1.1"))
            )
        } else {
            streamSettings.put("security", "none")
        }

        val proxyOutbound = JSONObject()
            .put("tag", "proxy")
            .put("protocol", "vless")
            .put("settings", JSONObject().put("vnext", JSONArray().put(vnextItem)))
            .put("streamSettings", streamSettings)

        val dnsOutbound = JSONObject()
            .put("tag", "dns-out")
            .put("protocol", "dns")

        val directOutbound = JSONObject()
            .put("tag", "direct")
            .put("protocol", "freedom")

        root.put("outbounds", JSONArray().put(proxyOutbound).put(dnsOutbound).put(directOutbound))

        val rules = JSONArray()
            .put(
                JSONObject()
                    .put("type", "field")
                    .put("inboundTag", JSONArray().put("tun-in"))
                    .put("port", "53")
                    .put("outboundTag", "dns-out")
            )
            .put(
                JSONObject()
                    .put("type", "field")
                    .put("inboundTag", JSONArray().put("tun-in"))
                    .put("network", "tcp,udp")
                    .put("outboundTag", "proxy")
            )

        root.put(
            "routing",
            JSONObject()
                .put("domainStrategy", "AsIs")
                .put("rules", rules)
        )

        return root.toString()
    }

    private fun buildXrayVmessConfigJson(
        host: String,
        port: Int,
        uuid: String,
        wsPath: String,
        sniHost: String
    ): String {
        val root = JSONObject()
        root.put("log", JSONObject().put("loglevel", "warning"))
        root.put("stats", JSONObject())
        root.put(
            "policy",
            JSONObject()
                .put("levels", JSONObject().put("0", JSONObject().put("statsUserUplink", true).put("statsUserDownlink", true)))
                .put("system", JSONObject().put("statsOutboundUplink", true).put("statsOutboundDownlink", true))
        )

        root.put(
            "dns",
            JSONObject().put(
                "servers",
                JSONArray().put("1.1.1.1").put("8.8.8.8")
            )
        )

        val tunInbound = JSONObject()
            .put("tag", "tun-in")
            .put("protocol", "tun")
            .put(
                "settings",
                JSONObject()
                    .put("name", "tun0")
                    .put("mtu", 1360)
                    .put("userLevel", 0)
            )
            .put(
                "sniffing",
                JSONObject()
                    .put("enabled", true)
                    .put("destOverride", JSONArray().put("http").put("tls").put("quic"))
                    .put("routeOnly", false)
            )
        root.put("inbounds", JSONArray().put(tunInbound))

        val user = JSONObject()
            .put("id", uuid)
            .put("security", "auto")
            .put("level", 0)
        val vnextItem = JSONObject()
            .put("address", host)
            .put("port", port)
            .put("users", JSONArray().put(user))

        val wsHost = effectiveSni(host, sniHost)
        val streamSettings = JSONObject()
            .put("network", "ws")
            .put("security", "none")
            .put(
                "wsSettings",
                JSONObject()
                    .put("path", wsPath)
                    .put("host", wsHost)
            )

        val proxyOutbound = JSONObject()
            .put("tag", "proxy")
            .put("protocol", "vmess")
            .put("settings", JSONObject().put("vnext", JSONArray().put(vnextItem)))
            .put("streamSettings", streamSettings)

        val dnsOutbound = JSONObject()
            .put("tag", "dns-out")
            .put("protocol", "dns")

        val directOutbound = JSONObject()
            .put("tag", "direct")
            .put("protocol", "freedom")

        root.put("outbounds", JSONArray().put(proxyOutbound).put(dnsOutbound).put(directOutbound))

        val rules = JSONArray()
            .put(
                JSONObject()
                    .put("type", "field")
                    .put("inboundTag", JSONArray().put("tun-in"))
                    .put("port", "53")
                    .put("outboundTag", "dns-out")
            )
            .put(
                JSONObject()
                    .put("type", "field")
                    .put("inboundTag", JSONArray().put("tun-in"))
                    .put("network", "tcp,udp")
                    .put("outboundTag", "proxy")
            )

        root.put(
            "routing",
            JSONObject()
                .put("domainStrategy", "AsIs")
                .put("rules", rules)
        )

        return root.toString()
    }

    private fun buildXraySocksConfigJson(localSocksPort: Int): String {
        val root = JSONObject()
        root.put("log", JSONObject().put("loglevel", "warning"))
        root.put("stats", JSONObject())
        root.put(
            "policy",
            JSONObject()
                .put("levels", JSONObject().put("0", JSONObject().put("statsUserUplink", true).put("statsUserDownlink", true)))
                .put("system", JSONObject().put("statsOutboundUplink", true).put("statsOutboundDownlink", true))
        )

        // Force DNS over TCP so it traverses SSH SOCKS5 cleanly
        root.put(
            "dns",
            JSONObject().put(
                "servers",
                JSONArray().put("tcp://8.8.8.8").put("tcp://1.1.1.1")
            )
        )

        val tunInbound = JSONObject()
            .put("tag", "tun-in")
            .put("protocol", "tun")
            .put(
                "settings",
                JSONObject()
                    .put("name", "tun0")
                    .put("mtu", 1360)
                    .put("userLevel", 0)
            )
            .put(
                "sniffing",
                JSONObject()
                    .put("enabled", true)
                    .put("destOverride", JSONArray().put("http").put("tls"))
                    .put("routeOnly", false)
            )
        root.put("inbounds", JSONArray().put(tunInbound))

        val proxyOutbound = JSONObject()
            .put("tag", "proxy")
            .put("protocol", "socks")
            .put(
                "settings",
                JSONObject().put(
                    "servers",
                    JSONArray().put(
                        JSONObject()
                            .put("address", "127.0.0.1")
                            .put("port", localSocksPort)
                    )
                )
            )

        val dnsOutbound = JSONObject()
            .put("tag", "dns-out")
            .put("protocol", "dns")
            .put(
                "settings",
                JSONObject()
                    .put("network", "tcp")
                    .put("address", "8.8.8.8")
                    .put("port", 53)
            )

        root.put("outbounds", JSONArray().put(proxyOutbound).put(dnsOutbound))

        val rules = JSONArray()
            .put(
                JSONObject()
                    .put("type", "field")
                    .put("inboundTag", JSONArray().put("tun-in"))
                    .put("port", "53")
                    .put("outboundTag", "dns-out")
            )
            .put(
                JSONObject()
                    .put("type", "field")
                    .put("inboundTag", JSONArray().put("tun-in"))
                    .put("network", "tcp,udp")
                    .put("outboundTag", "proxy")
            )

        root.put(
            "routing",
            JSONObject()
                .put("domainStrategy", "AsIs")
                .put("rules", rules)
        )

        return root.toString()
    }

    private fun buildXrayWireguardConfigJson(
        host: String,
        port: Int,
        privateKey: String,
        serverPublicKey: String
    ): String {
        val root = JSONObject()
        root.put("log", JSONObject().put("loglevel", "warning"))
        root.put("stats", JSONObject())
        root.put(
            "policy",
            JSONObject()
                .put("levels", JSONObject().put("0", JSONObject().put("statsUserUplink", true).put("statsUserDownlink", true)))
                .put("system", JSONObject().put("statsOutboundUplink", true).put("statsOutboundDownlink", true))
        )

        root.put(
            "dns",
            JSONObject().put(
                "servers",
                JSONArray().put("1.1.1.1").put("8.8.8.8")
            )
        )

        val tunInbound = JSONObject()
            .put("tag", "tun-in")
            .put("protocol", "tun")
            .put(
                "settings",
                JSONObject()
                    .put("name", "tun0")
                    .put("mtu", 1360)
                    .put("userLevel", 0)
            )
            .put(
                "sniffing",
                JSONObject()
                    .put("enabled", true)
                    .put("destOverride", JSONArray().put("http").put("tls").put("quic"))
                    .put("routeOnly", false)
            )
        root.put("inbounds", JSONArray().put(tunInbound))

        val peer = JSONObject()
            .put("publicKey", serverPublicKey)
            .put("allowedIPs", JSONArray().put("0.0.0.0/0"))
            .put("endpoint", "$host:$port")
            .put("keepAlive", 25)

        val wgOutbound = JSONObject()
            .put("tag", "proxy")
            .put("protocol", "wireguard")
            .put(
                "settings",
                JSONObject()
                    .put("secretKey", privateKey)
                    .put("address", JSONArray().put("10.66.66.2/32"))
                    .put("peers", JSONArray().put(peer))
                    .put("mtu", 1360)
                    .put("noKernelTun", true)
                    .put("domainStrategy", "ForceIPv4")
            )

        val dnsOutbound = JSONObject()
            .put("tag", "dns-out")
            .put("protocol", "dns")

        root.put("outbounds", JSONArray().put(wgOutbound).put(dnsOutbound))

        val rules = JSONArray()
            .put(
                JSONObject()
                    .put("type", "field")
                    .put("inboundTag", JSONArray().put("tun-in"))
                    .put("port", "53")
                    .put("outboundTag", "dns-out")
            )
            .put(
                JSONObject()
                    .put("type", "field")
                    .put("inboundTag", JSONArray().put("tun-in"))
                    .put("network", "tcp,udp")
                    .put("outboundTag", "proxy")
            )

        root.put(
            "routing",
            JSONObject()
                .put("domainStrategy", "AsIs")
                .put("rules", rules)
        )

        return root.toString()
    }

    private fun stopVpnTunnel() {
        isRunning = false
        uploadSpeedBps = 0L
        downloadSpeedBps = 0L

        try {
            statsScheduler?.shutdownNow()
            statsScheduler = null
        } catch (_: Exception) {}

        try {
            if (coreController?.isRunning == true) {
                coreController?.stopLoop()
            }
            coreController = null
        } catch (e: Exception) {
            Log.e(TAG, "Error stopping Xray core: ${e.message}")
        }

        try {
            sshTunnel?.stop()
            sshTunnel = null
        } catch (_: Exception) {}

        try {
            dnsttProcess?.destroyForcibly()
            dnsttProcess = null
        } catch (_: Exception) {}

        try {
            ovpnProcess?.destroyForcibly()
            ovpnProcess = null
        } catch (_: Exception) {}

        try {
            vpnInterface?.close()
            vpnInterface = null
        } catch (_: Exception) {}

        try {
            val manager = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            manager?.cancel(NOTIFICATION_ID_TIMER)
            manager?.cancel(NOTIFICATION_ID_CONNECTION)
        } catch (_: Exception) {}

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
        stopSelf()
    }

    override fun onDestroy() {
        stopVpnTunnel()
        try {
            workerExecutor.shutdownNow()
        } catch (_: Exception) {}
        if (instance == this) {
            instance = null
        }
        super.onDestroy()
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "VPN Tunnel Connection",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Notifies when VPN tunnel is active"
                setShowBadge(false)
            }
            val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            manager.createNotificationChannel(channel)
        }
    }
}
