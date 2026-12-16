package com.phishingprotection.android

import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.net.VpnService
import android.os.Build
import android.os.ParcelFileDescriptor
import androidx.core.app.ServiceCompat
import java.io.FileInputStream
import java.io.FileOutputStream
import java.net.DatagramPacket
import java.net.DatagramSocket
import java.net.InetAddress
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicInteger

/**
 * Battery-efficient, DNS-only local VpnService.
 * Routes only 10.120.0.2/32 (DNS) through the TUN interface so regular HTTPS
 * traffic goes directly over Wi-Fi/cellular with zero MITM or certificate injection.
 */
class PhishingVpnService : VpnService() {
    private val running = AtomicBoolean(false)
    private val packetIdSeq = AtomicInteger(1)
    private val tunWriteLock = Any()

    @Volatile
    private var tunInterface: ParcelFileDescriptor? = null

    @Volatile
    private var tunOutput: FileOutputStream? = null

    private var readerThread: Thread? = null
    private var dnsExecutor: ExecutorService? = null

    private lateinit var blocklistStore: LocalBlocklistStore
    private lateinit var historyStore: ProtectionHistoryStore
    private lateinit var notifier: ProtectionNotifier

    override fun onCreate() {
        super.onCreate()
        blocklistStore = LocalBlocklistStore(this)
        historyStore = ProtectionHistoryStore(this)
        notifier = ProtectionNotifier(this)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            stopProtection()
            stopSelf()
            return START_NOT_STICKY
        }

        startForegroundNotification()
        if (!running.get()) {
            startTunnel()
        }
        return START_STICKY
    }

    override fun onRevoke() {
        stopProtection()
        stopSelf()
        super.onRevoke()
    }

    override fun onDestroy() {
        stopProtection()
        super.onDestroy()
    }

    private fun startForegroundNotification() {
        val counters = historyStore.getCounters()
        val notification = notifier.buildForegroundNotification(
            blockedCount = counters.blockedCount,
            warnedCount = counters.warnedCount,
        )
        val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
        } else {
            0
        }
        ServiceCompat.startForeground(this, ProtectionNotifier.FOREGROUND_ID, notification, type)
    }

    private fun refreshForegroundNotification() {
        val counters = historyStore.getCounters()
        val notification = notifier.buildForegroundNotification(
            blockedCount = counters.blockedCount,
            warnedCount = counters.warnedCount,
        )
        val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
        } else {
            0
        }
        ServiceCompat.startForeground(this, ProtectionNotifier.FOREGROUND_ID, notification, type)
    }

    private fun startTunnel() {
        if (prepare(this) != null) {
            ProtectionState.update(VpnRunState.ERROR, "VPN permission is not granted")
            stopSelf()
            return
        }

        ProtectionState.update(VpnRunState.CONNECTING)
        try {
            val builder = Builder()
                .setSession("Phishing Protection DNS")
                .setMtu(1500)
                .addAddress(VPN_CLIENT_IP, 32)
                .addDnsServer(VPN_DNS_IP)
                .addRoute(VPN_DNS_IP, 32)
                .setBlocking(true)

            try {
                builder.addDisallowedApplication(packageName)
            } catch (_: PackageManager.NameNotFoundException) {
                // Ignore if package name lookup fails
            }

            val pfd = builder.establish()
            if (pfd == null) {
                ProtectionState.update(VpnRunState.ERROR, "Unable to establish local VPN interface")
                stopSelf()
                return
            }

            tunInterface = pfd
            tunOutput = FileOutputStream(pfd.fileDescriptor)
            dnsExecutor = Executors.newFixedThreadPool(4)
            running.set(true)

            val thread = Thread({ runPacketLoop(pfd) }, "PhishingDnsVpnReader")
            readerThread = thread
            thread.start()
            ProtectionState.update(VpnRunState.ACTIVE)
        } catch (e: Exception) {
            ProtectionState.update(VpnRunState.ERROR, e.message ?: "Failed to start VPN")
            stopProtection()
            stopSelf()
        }
    }

    private fun runPacketLoop(pfd: ParcelFileDescriptor) {
        val input = FileInputStream(pfd.fileDescriptor)
        val buffer = ByteArray(2048)

        while (running.get()) {
            val len = try {
                input.read(buffer)
            } catch (_: Exception) {
                break
            }
            if (len <= 0) {
                if (!running.get()) break
                continue
            }

            val udpPacket = IpUdpPacket.parseIpv4Udp(buffer, len) ?: continue
            if (udpPacket.dstPort != IpUdpPacket.DNS_PORT) continue

            val question = DnsPacketCodec.parseQuery(udpPacket.payload)
            if (question == null) {
                dispatchUpstreamForward(udpPacket)
                continue
            }

            historyStore.recordInspected()
            val snapshot = blocklistStore.snapshot()
            val result = DomainThreatClassifier.classify(
                rawDomain = question.domain,
                blockedHosts = snapshot.blockedHosts,
                allowlistedHosts = snapshot.allowlistedHosts,
            )

            when (result.verdict) {
                DomainVerdict.BLOCKED -> {
                    if (snapshot.blockPhishing) {
                        val nxResponse = DnsPacketCodec.buildNxDomainResponse(udpPacket.payload, question)
                        writeTunReply(udpPacket, nxResponse)
                        historyStore.recordEvent(
                            domain = result.domain,
                            action = ProtectionHistoryStore.ACTION_BLOCKED,
                            reason = result.reason,
                        )
                        notifier.notifyThreat(result.domain, blocked = true, reason = result.reason)
                        refreshForegroundNotification()
                        ProtectionState.notifyChanged()
                    } else {
                        dispatchUpstreamForward(udpPacket)
                    }
                }

                DomainVerdict.SUSPICIOUS -> {
                    if (snapshot.notifySuspicious) {
                        historyStore.recordEvent(
                            domain = result.domain,
                            action = ProtectionHistoryStore.ACTION_WARNED,
                            reason = result.reason,
                        )
                        notifier.notifyThreat(result.domain, blocked = false, reason = result.reason)
                        refreshForegroundNotification()
                        ProtectionState.notifyChanged()
                    }
                    dispatchUpstreamForward(udpPacket)
                }

               
DomainVerdict.ALLOWED -> {
    historyStore.recordEvent(
        domain = result.domain,
        action = ProtectionHistoryStore.ACTION_ALLOWED,
        reason = "Domain is allowed"
    )

    dispatchUpstreamForward(udpPacket)
    ProtectionState.notifyChanged()
}

            }
        }
    }

    private fun dispatchUpstreamForward(udpPacket: ParsedUdpPacket) {
        val executor = dnsExecutor ?: return
        if (!running.get()) return
        try {
            executor.execute {
                val upstreams = PrivateDnsInspector.resolveUpstreamDnsServers(this)
                forwardDnsQuery(udpPacket, upstreams)
            }
        } catch (_: Exception) {
            // Executor already shutting down
        }
    }

    private fun forwardDnsQuery(udpPacket: ParsedUdpPacket, upstreams: List<InetAddress>) {
        for (server in upstreams) {
            if (!running.get()) return
            var socket: DatagramSocket? = null
            try {
                socket = DatagramSocket()
                if (!protect(socket)) {
                    socket.close()
                    continue
                }
                socket.soTimeout = UPSTREAM_TIMEOUT_MS

                val outPacket = DatagramPacket(
                    udpPacket.payload,
                    udpPacket.payload.size,
                    server,
                    IpUdpPacket.DNS_PORT,
                )
                socket.send(outPacket)

                val recvBuf = ByteArray(2048)
                val inPacket = DatagramPacket(recvBuf, recvBuf.size)
                socket.receive(inPacket)

                val dnsReply = recvBuf.copyOfRange(0, inPacket.length)
                writeTunReply(udpPacket, dnsReply)
                return
            } catch (_: Exception) {
                // Try next upstream DNS server
            } finally {
                try {
                    socket?.close()
                } catch (_: Exception) {
                }
            }
        }
    }

    private fun writeTunReply(request: ParsedUdpPacket, dnsPayload: ByteArray) {
        val output = tunOutput ?: return
        val ipPacket = IpUdpPacket.buildIpv4UdpReply(
            request = request,
            replyPayload = dnsPayload,
            packetId = packetIdSeq.getAndIncrement(),
        )
        synchronized(tunWriteLock) {
            try {
                output.write(ipPacket)
            } catch (_: Exception) {
                // Tunnel closed concurrently
            }
        }
    }

    private fun stopProtection() {
        val wasRunning = running.getAndSet(false)
        try {
            tunInterface?.close()
        } catch (_: Exception) {
        }
        tunInterface = null
        tunOutput = null

        readerThread?.interrupt()
        readerThread = null

        dnsExecutor?.shutdownNow()
        dnsExecutor = null

        if (::historyStore.isInitialized) {
            historyStore.flushCounts()
        }

        ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
        if (wasRunning || ProtectionState.runState != VpnRunState.ERROR) {
            ProtectionState.update(VpnRunState.STOPPED)
        }
    }

    companion object {
        const val ACTION_START = "com.phishingprotection.android.START"
        const val ACTION_STOP = "com.phishingprotection.android.STOP"
        private const val VPN_CLIENT_IP = "10.120.0.1"
        private const val VPN_DNS_IP = "10.120.0.2"
        private const val UPSTREAM_TIMEOUT_MS = 2500

        fun startIntent(context: Context): Intent =
            Intent(context, PhishingVpnService::class.java).apply { action = ACTION_START }

        fun stopIntent(context: Context): Intent =
            Intent(context, PhishingVpnService::class.java).apply { action = ACTION_STOP }
    }
}
