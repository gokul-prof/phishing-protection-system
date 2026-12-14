package com.phishingprotection.android

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import java.util.concurrent.ConcurrentHashMap

class ProtectionNotifier(private val context: Context) {
    private val manager = NotificationManagerCompat.from(context)
    private val lastAlertMsByDomain = ConcurrentHashMap<String, Long>()

    fun ensureChannels() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val systemManager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        val statusChannel = NotificationChannel(
            CHANNEL_STATUS,
            "Protection Service Status",
            NotificationManager.IMPORTANCE_LOW,
        ).apply {
            description = "Persistent status notification while DNS protection is active"
            setShowBadge(false)
        }

        val alertChannel = NotificationChannel(
            CHANNEL_ALERTS,
            "Phishing & Suspicious Domain Alerts",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "Security warnings when a dangerous or suspicious domain is detected"
        }

        systemManager.createNotificationChannel(statusChannel)
        systemManager.createNotificationChannel(alertChannel)
    }

    fun buildForegroundNotification(blockedCount: Long, warnedCount: Long): Notification {
        ensureChannels()
        val launchPending = launchAppPendingIntent()
        val stopIntent = Intent(context, PhishingVpnService::class.java).apply {
            action = PhishingVpnService.ACTION_STOP
        }
        val stopPending = PendingIntent.getService(
            context,
            REQ_STOP,
            stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val summary = if (blockedCount == 0L && warnedCount == 0L) {
            "DNS domain monitoring active (HTTPS contents are not intercepted)"
        } else {
            "DNS active · Blocked: $blockedCount · Warned: $warnedCount"
        }

        return NotificationCompat.Builder(context, CHANNEL_STATUS)
            .setSmallIcon(smallIconRes())
            .setContentTitle("Phishing Protection Active")
            .setContentText(summary)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .setContentIntent(launchPending)
            .addAction(0, "Stop", stopPending)
            .build()
    }

    fun notifyThreat(domain: String, blocked: Boolean, reason: String) {
        if (!hasNotificationPermission(context)) return
        val now = System.currentTimeMillis()
        val prev = lastAlertMsByDomain[domain] ?: 0L
        if (now - prev < ALERT_COOLDOWN_MS) return
        lastAlertMsByDomain[domain] = now

        ensureChannels()
        val title = if (blocked) {
            "Blocked phishing domain"
        } else {
            "Suspicious domain warning"
        }
        val body = if (blocked) {
            "$domain was blocked at DNS level ($reason)."
        } else {
            "$domain looks suspicious ($reason). Check full link in the app before entering sensitive details."
        }

        val notification = NotificationCompat.Builder(context, CHANNEL_ALERTS)
            .setSmallIcon(smallIconRes())
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setContentIntent(launchAppPendingIntent())
            .build()

        val notificationId = ALERT_ID_BASE + (domain.hashCode() and 0x0FFF)
        try {
            manager.notify(notificationId, notification)
        } catch (_: SecurityException) {
            // Permission revoked concurrently
        }
    }

    private fun launchAppPendingIntent(): PendingIntent? {
        val intent = context.packageManager.getLaunchIntentForPackage(context.packageName) ?: return null
        intent.flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        return PendingIntent.getActivity(
            context,
            REQ_LAUNCH,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun smallIconRes(): Int {
        val appIcon = context.applicationInfo.icon
        return if (appIcon != 0) appIcon else android.R.drawable.ic_dialog_alert
    }

    companion object {
        const val FOREGROUND_ID = 7001
        private const val ALERT_ID_BASE = 7100
        private const val REQ_LAUNCH = 101
        private const val REQ_STOP = 102
        private const val ALERT_COOLDOWN_MS = 30_000L
        private const val CHANNEL_STATUS = "phishing_protection_status"
        private const val CHANNEL_ALERTS = "phishing_security_alerts"

        fun hasNotificationPermission(context: Context): Boolean {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return true
            return ContextCompat.checkSelfPermission(
                context,
                Manifest.permission.POST_NOTIFICATIONS,
            ) == PackageManager.PERMISSION_GRANTED
        }
    }
}
