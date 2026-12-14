package com.phishingprotection.android

import android.content.Context
import android.content.Intent
import android.net.VpnService
import androidx.core.content.ContextCompat

/**
 * Host app entry point (Flutter MethodChannel / EventChannel) for Phase 7 Android protection.
 */
class ProtectionManager(context: Context) {
    private val appContext = context.applicationContext
    private val blocklistStore = LocalBlocklistStore(appContext)
    private val historyStore = ProtectionHistoryStore(appContext)

    fun prepareVpnIntent(): Intent? = VpnService.prepare(appContext)

    fun hasVpnConsent(): Boolean = VpnService.prepare(appContext) == null

    fun hasNotificationPermission(): Boolean = ProtectionNotifier.hasNotificationPermission(appContext)

    fun startService() {
        val intent = PhishingVpnService.startIntent(appContext)
        ContextCompat.startForegroundService(appContext, intent)
    }

    fun stopService() {
        val intent = PhishingVpnService.stopIntent(appContext)
        appContext.startService(intent)
    }

    fun updatePreferences(blockPhishing: Boolean, notifySuspicious: Boolean) {
        blocklistStore.updatePreferences(blockPhishing = blockPhishing, notifySuspicious = notifySuspicious)
        ProtectionState.notifyChanged()
    }

    fun updateBlocklist(blockedHosts: Collection<String>, allowlistedHosts: Collection<String>) {
        blocklistStore.updateBlocklist(blockedHosts = blockedHosts, allowlistedHosts = allowlistedHosts)
        ProtectionState.notifyChanged()
    }

    fun getStatusMap(): Map<String, Any?> {
        val snapshot = blocklistStore.snapshot()
        val counters = historyStore.getCounters()
        val privateDns = PrivateDnsInspector.inspectPrivateDns(appContext)

        return mapOf(
            "supported" to true,
            "state" to ProtectionState.runState.wireName,
            "lastError" to ProtectionState.lastError,
            "hasVpnConsent" to hasVpnConsent(),
            "hasNotificationPermission" to hasNotificationPermission(),
            "privateDnsActive" to privateDns.isActive,
            "privateDnsServer" to privateDns.serverName,
            "blockPhishing" to snapshot.blockPhishing,
            "notifySuspicious" to snapshot.notifySuspicious,
            "inspectedCount" to counters.inspectedCount,
            "blockedCount" to counters.blockedCount,
            "warnedCount" to counters.warnedCount,
            "blocklistCount" to (snapshot.blockedHosts.size + DomainThreatClassifier.DEFAULT_TEST_BLOCKED_HOSTS.size),
            "lastSyncMs" to snapshot.lastSyncMs,
        )
    }

    fun getHistoryList(): List<Map<String, Any>> =
        historyStore.getEvents().map { it.toMap() }

    fun clearHistory() {
        historyStore.clear()
        ProtectionState.notifyChanged()
    }
}
