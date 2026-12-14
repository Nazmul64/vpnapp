package com.example.sensei_tunnel

import android.net.VpnService
import android.util.Log
import com.jcraft.jsch.ChannelDirectTCPIP
import com.jcraft.jsch.JSch
import com.jcraft.jsch.Session
import com.jcraft.jsch.SocketFactory
import java.io.InputStream
import java.io.OutputStream
import java.net.InetAddress
import java.net.InetSocketAddress
import java.net.ServerSocket
import java.net.Socket
import java.security.SecureRandom
import java.security.cert.X509Certificate
import java.util.Properties
import java.util.concurrent.Executors
import javax.net.ssl.SNIHostName
import javax.net.ssl.SSLContext
import javax.net.ssl.SSLSocket
import javax.net.ssl.TrustManager
import javax.net.ssl.X509TrustManager

class SshSocksTunnel(
    private val vpnService: VpnService
) {
    companion object {
        private const val TAG = "MKSshTunnel"
        const val LOCAL_SOCKS_PORT = 10809
    }

    @Volatile
    private var running = false
    private var sshSession: Session? = null
    private var serverSocket: ServerSocket? = null
    private val executor = Executors.newCachedThreadPool()

    fun start(
        host: String,
        port: Int,
        username: String,
        password: String,
        transportMode: String, // "direct", "ws", "ssl", "http"
        sniHost: String,
        customPayload: String
    ) {
        stop()
        running = true

        val jsch = JSch()
        val session = jsch.getSession(username, host, port)
        session.setPassword(password)

        val config = Properties()
        config["StrictHostKeyChecking"] = "no"
        config["PreferredAuthentications"] = "password,keyboard-interactive"
        config["Compression"] = "no"
        session.setConfig(config)
        val connectTimeout = if (host == "127.0.0.1" || host == "localhost") 28000 else 15000
        session.timeout = connectTimeout

        session.setSocketFactory(object : SocketFactory {
            override fun createSocket(h: String, p: Int): Socket {
                return openTransportSocket(h, p, transportMode, sniHost, customPayload)
            }

            override fun getInputStream(socket: Socket): InputStream = socket.getInputStream()
            override fun getOutputStream(socket: Socket): OutputStream = socket.getOutputStream()
        })

        session.connect(connectTimeout)
        session.setServerAliveInterval(20000)
        session.setServerAliveCountMax(3)
        sshSession = session

        val localServer = ServerSocket()
        localServer.reuseAddress = true
        localServer.bind(InetSocketAddress("127.0.0.1", LOCAL_SOCKS_PORT))
        serverSocket = localServer

        executor.submit {
            while (running && !localServer.isClosed) {
                try {
                    val client = localServer.accept()
                    executor.submit { handleSocksClient(client) }
                } catch (_: Exception) {
                    if (!running) break
                }
            }
        }

        Log.i(TAG, "SSH SOCKS5 tunnel started on 127.0.0.1:$LOCAL_SOCKS_PORT -> $host:$port ($transportMode)")
    }

    private fun openTransportSocket(
        host: String,
        port: Int,
        transportMode: String,
        sniHost: String,
        customPayload: String
    ): Socket {
        val rawSocket = Socket()
        vpnService.protect(rawSocket)
        rawSocket.tcpNoDelay = true
        rawSocket.connect(InetSocketAddress(host, port), 12000)

        val modeLower = transportMode.lowercase()
        val socket: Socket = if (modeLower.contains("ssl") || modeLower.contains("tls") || port == 8443) {
            val trustAll = arrayOf<TrustManager>(object : X509TrustManager {
                override fun checkClientTrusted(chain: Array<X509Certificate>?, authType: String?) {}
                override fun checkServerTrusted(chain: Array<X509Certificate>?, authType: String?) {}
                override fun getAcceptedIssuers(): Array<X509Certificate> = arrayOf()
            })
            val sslCtx = SSLContext.getInstance("TLS")
            sslCtx.init(null, trustAll, SecureRandom())
            val sslSocket = sslCtx.socketFactory.createSocket(rawSocket, host, port, true) as SSLSocket
            if (sniHost.isNotBlank()) {
                val params = sslSocket.sslParameters
                params.serverNames = listOf(SNIHostName(sniHost.trim()))
                sslSocket.sslParameters = params
            }
            sslSocket.startHandshake()
            sslSocket
        } else {
            rawSocket
        }

        if (modeLower != "direct" && port != 22) {
            val effectiveHost = if (sniHost.isNotBlank()) sniHost.trim() else host
            val payloadText = if (customPayload.isNotBlank()) {
                var p = customPayload
                    .replace("[host_port]", "$host:$port")
                    .replace("[host]", effectiveHost)
                    .replace("[protocol]", "HTTP/1.1")
                    .replace("[crlf]", "\r\n")
                    .replace("[lf]", "\n")
                    .replace("[cr]", "\r")
                if (!p.contains("/ssh") && !p.contains("X-Tunnel-Mode")) {
                    // Ensure smart wstunnel routes HTTP/WS payload to SSH daemon
                    p = p.replaceFirst("\r\n", "\r\nX-Tunnel-Mode: ssh\r\n")
                }
                if (!p.endsWith("\r\n\r\n")) "$p\r\n\r\n" else p
            } else {
                "GET /ssh HTTP/1.1\r\n" +
                    "Host: $effectiveHost\r\n" +
                    "Upgrade: websocket\r\n" +
                    "Connection: Upgrade\r\n" +
                    "X-Tunnel-Mode: ssh\r\n\r\n"
            }

            val out = socket.getOutputStream()
            out.write(payloadText.toByteArray(Charsets.UTF_8))
            out.flush()

            // Read HTTP 101 / 200 header line-by-line until empty line
            val inp = socket.getInputStream()
            val headerBuf = StringBuilder()
            var curr: Int
            var headerEnded = false
            while (!headerEnded) {
                curr = inp.read()
                if (curr == -1) break
                headerBuf.append(curr.toChar())
                if (headerBuf.length >= 4 && headerBuf.endsWith("\r\n\r\n")) {
                    headerEnded = true
                }
                if (headerBuf.length > 8192) break
            }
            Log.d(TAG, "WS/HTTP handshake response: ${headerBuf.toString().trim()}")
        }

        return socket
    }

    private fun handleSocksClient(client: Socket) {
        var channel: ChannelDirectTCPIP? = null
        try {
            client.tcpNoDelay = true
            val inp = client.getInputStream()
            val out = client.getOutputStream()

            // 1. SOCKS5 Greeting
            val ver = inp.read()
            if (ver != 0x05) {
                client.close()
                return
            }
            val nMethods = inp.read()
            if (nMethods <= 0) {
                client.close()
                return
            }
            val methods = ByteArray(nMethods)
            readFully(inp, methods)
            // Reply: SOCKS5, NO AUTH (0x00)
            out.write(byteArrayOf(0x05, 0x00))
            out.flush()

            // 2. SOCKS5 Request
            val reqHead = ByteArray(4)
            readFully(inp, reqHead)
            val cmd = reqHead[1].toInt() and 0xFF
            val atyp = reqHead[3].toInt() and 0xFF

            if (cmd != 0x01) {
                // Only CONNECT supported
                out.write(byteArrayOf(0x05, 0x07, 0x00, 0x01, 0, 0, 0, 0, 0, 0))
                out.flush()
                client.close()
                return
            }

            val targetHost: String = when (atyp) {
                0x01 -> {
                    val addr = ByteArray(4)
                    readFully(inp, addr)
                    InetAddress.getByAddress(addr).hostAddress ?: "0.0.0.0"
                }
                0x03 -> {
                    val len = inp.read()
                    val dom = ByteArray(len)
                    readFully(inp, dom)
                    String(dom, Charsets.UTF_8)
                }
                0x04 -> {
                    val addr = ByteArray(16)
                    readFully(inp, addr)
                    InetAddress.getByAddress(addr).hostAddress ?: "::"
                }
                else -> {
                    client.close()
                    return
                }
            }

            val portBytes = ByteArray(2)
            readFully(inp, portBytes)
            val targetPort = ((portBytes[0].toInt() and 0xFF) shl 8) or (portBytes[1].toInt() and 0xFF)

            val session = sshSession
            if (session == null || !session.isConnected) {
                out.write(byteArrayOf(0x05, 0x01, 0x00, 0x01, 0, 0, 0, 0, 0, 0))
                out.flush()
                client.close()
                return
            }

            channel = session.openChannel("direct-tcpip") as ChannelDirectTCPIP
            channel.setHost(targetHost)
            channel.setPort(targetPort)
            channel.setOrgIPAddress("127.0.0.1")
            channel.setOrgPort(0)
            channel.connect(10000)

            // Reply SOCKS5 Success
            out.write(byteArrayOf(0x05, 0x00, 0x00, 0x01, 0, 0, 0, 0, 0, 0))
            out.flush()

            val sshIn = channel.inputStream
            val sshOut = channel.outputStream

            val t1 = executor.submit {
                pipeStreams(inp, sshOut)
            }
            pipeStreams(sshIn, out)
            t1.cancel(true)
        } catch (_: Exception) {
        } finally {
            try { channel?.disconnect() } catch (_: Exception) {}
            try { client.close() } catch (_: Exception) {}
        }
    }

    private fun pipeStreams(src: InputStream, dst: OutputStream) {
        val buf = ByteArray(16384)
        try {
            while (running) {
                val n = src.read(buf)
                if (n <= 0) break
                dst.write(buf, 0, n)
                dst.flush()
            }
        } catch (_: Exception) {}
    }

    private fun readFully(inp: InputStream, buf: ByteArray) {
        var offset = 0
        while (offset < buf.size) {
            val n = inp.read(buf, offset, buf.size - offset)
            if (n < 0) throw IllegalStateException("EOF")
            offset += n
        }
    }

    fun stop() {
        running = false
        try { serverSocket?.close() } catch (_: Exception) {}
        serverSocket = null
        try { sshSession?.disconnect() } catch (_: Exception) {}
        sshSession = null
    }
}
