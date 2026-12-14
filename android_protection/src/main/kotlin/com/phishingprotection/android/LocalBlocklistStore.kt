package com.phishingprotection.android

import android.content.Context
import org.json.JSONArray
import java.util.concurrent.atomic.AtomicReference

data class BlocklistSnapshot(
    val blockedHosts: Set<String>,
    val allowlistedHosts: Set<String>,
    val blockPhishing: Boolean,
    val notifySuspicious: Boolean,
    val lastSyncMs: Long,
)

/**
 * Thread-safe local threat blocklist & protection preferences store.
 * State is shared process-wide in companion so PhishingVpnService and ProtectionManager
 * always see preference and blocklist updates immediately.
 */
class LocalBlocklistStore(context: Context) {
    private val prefs = context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    init {
        ensureLoaded()
    }

    fun snapshot(): BlocklistSnapshot = ensureLoaded()

    fun updatePreferences(blockPhishing: Boolean, notifySuspicious: Boolean) {
        prefs.edit()
            .putBoolean(KEY_BLOCK_PHISHING, blockPhishing)
            .putBoolean(KEY_NOTIFY_SUSPICIOUS, notifySuspicious)
            .apply()
        val current = ensureLoaded()
        sharedSnapshot.set(
            current.copy(
                blockPhishing = blockPhishing,
                notifySuspicious = notifySuspicious,
            ),
        )
    }

    fun updateBlocklist(
        blockedHosts: Collection<String>,
        allowlistedHosts: Collection<String>,
        syncedAtMs: Long = System.currentTimeMillis(),
    ) {
        val cleanBlocked = blockedHosts
            .asSequence()
            .map { DomainThreatClassifier.normalizeHost(it) }
            .filter { it.isNotEmpty() && it.contains('.') }
            .toSet()

        val cleanAllowed = allowlistedHosts
            .asSequence()
            .map { DomainThreatClassifier.normalizeHost(it) }
            .filter { it.isNotEmpty() && it.contains('.') }
            .toSet()

        prefs.edit()
            .putString(KEY_BLOCKED_JSON, JSONArray(cleanBlocked.toList()).toString())
            .putString(KEY_ALLOWED_JSON, JSONArray(cleanAllowed.toList()).toString())
            .putLong(KEY_LAST_SYNC_MS, syncedAtMs)
            .apply()

        val current = ensureLoaded()
        sharedSnapshot.set(
            current.copy(
                blockedHosts = cleanBlocked,
                allowlistedHosts = cleanAllowed,
                lastSyncMs = syncedAtMs,
            ),
        )
    }

    private fun ensureLoaded(): BlocklistSnapshot {
        sharedSnapshot.get()?.let { return it }
        synchronized(initLock) {
            sharedSnapshot.get()?.let { return it }
            val loaded = BlocklistSnapshot(
                blockedHosts = parseHostSet(prefs.getString(KEY_BLOCKED_JSON, null)),
                allowlistedHosts = parseHostSet(prefs.getString(KEY_ALLOWED_JSON, null)),
                blockPhishing = prefs.getBoolean(KEY_BLOCK_PHISHING, true),
                notifySuspicious = prefs.getBoolean(KEY_NOTIFY_SUSPICIOUS, true),
                lastSyncMs = prefs.getLong(KEY_LAST_SYNC_MS, 0L),
            )
            sharedSnapshot.set(loaded)
            return loaded
        }
    }

    private fun parseHostSet(raw: String?): Set<String> {
        if (raw.isNullOrBlank()) return emptySet()
        return try {
            val arr = JSONArray(raw)
            buildSet(arr.length()) {
                for (i in 0 until arr.length()) {
                    val host = DomainThreatClassifier.normalizeHost(arr.optString(i, ""))
                    if (host.isNotEmpty()) add(host)
                }
            }
        } catch (_: Exception) {
            emptySet()
        }
    }

    companion object {
        private const val PREFS_NAME = "phishing_protection_blocklist"
        private const val KEY_BLOCKED_JSON = "blocked_hosts_json"
        private const val KEY_ALLOWED_JSON = "allowed_hosts_json"
        private const val KEY_BLOCK_PHISHING = "block_phishing"
        private const val KEY_NOTIFY_SUSPICIOUS = "notify_suspicious"
        private const val KEY_LAST_SYNC_MS = "last_sync_ms"

        private val initLock = Any()
        private val sharedSnapshot = AtomicReference<BlocklistSnapshot?>(null)
    }
}
