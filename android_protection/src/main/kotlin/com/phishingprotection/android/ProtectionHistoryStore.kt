
package com.phishingprotection.android

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicLong

data class ProtectionEvent(
    val domain: String,
    val action: String, // blocked | warned | allowed
    val reason: String,
    val timestampMs: Long,
) {
    fun toMap(): Map<String, Any> = mapOf(
        "domain" to domain,
        "action" to action,
        "reason" to reason,
        "timestampMs" to timestampMs,
    )
}

data class ProtectionCounters(
    val inspectedCount: Long,
    val blockedCount: Long,
    val warnedCount: Long,
)

class ProtectionHistoryStore(context: Context) {

    private val prefs = context.applicationContext
        .getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    init {
        ensureCountersLoaded()
    }

    fun recordInspected() {
        ensureCountersLoaded()

        val next = inspected.incrementAndGet()

        if (next % 10L == 0L) {
            prefs.edit()
                .putLong(KEY_INSPECTED, next)
                .apply()
        }
    }

    fun flushCounts() {
        ensureCountersLoaded()

        prefs.edit()
            .putLong(KEY_INSPECTED, inspected.get())
            .putLong(KEY_BLOCKED, blocked.get())
            .putLong(KEY_WARNED, warned.get())
            .apply()
    }

    fun recordEvent(
        domain: String,
        action: String,
        reason: String,
        timestampMs: Long = System.currentTimeMillis(),
    ) {
        ensureCountersLoaded()

        synchronized(eventsLock) {

            val list = readEventsLocked().toMutableList()
            val newest = list.firstOrNull()

            // Avoid duplicate DNS history events
            if (
                newest != null &&
                newest.domain == domain &&
                newest.action == action &&
                (timestampMs - newest.timestampMs) in 0L..DEDUP_WINDOW_MS
            ) {
                return
            }

            when (action) {

                ACTION_BLOCKED -> {
                    val b = blocked.incrementAndGet()

                    prefs.edit()
                        .putLong(KEY_BLOCKED, b)
                        .putLong(KEY_INSPECTED, inspected.get())
                        .apply()
                }

                ACTION_WARNED -> {
                    val w = warned.incrementAndGet()

                    prefs.edit()
                        .putLong(KEY_WARNED, w)
                        .putLong(KEY_INSPECTED, inspected.get())
                        .apply()
                }

                ACTION_ALLOWED -> {
                    // Allowed events are saved in history.
                    // They do not increase blocked or warned counters.
                }
            }

            list.add(
                0,
                ProtectionEvent(
                    domain = domain,
                    action = action,
                    reason = reason,
                    timestampMs = timestampMs,
                ),
            )

            val trimmed = if (list.size > MAX_EVENTS) {
                list.subList(0, MAX_EVENTS)
            } else {
                list
            }

            val arr = JSONArray()

            for (ev in trimmed) {
                arr.put(
                    JSONObject().apply {
                        put("domain", ev.domain)
                        put("action", ev.action)
                        put("reason", ev.reason)
                        put("timestampMs", ev.timestampMs)
                    },
                )
            }

            prefs.edit()
                .putString(KEY_EVENTS_JSON, arr.toString())
                .apply()
        }
    }

    fun getEvents(): List<ProtectionEvent> =
        synchronized(eventsLock) {
            readEventsLocked()
        }

    fun getCounters(): ProtectionCounters {
        ensureCountersLoaded()

        return ProtectionCounters(
            inspectedCount = inspected.get(),
            blockedCount = blocked.get(),
            warnedCount = warned.get(),
        )
    }

    fun clear() {
        ensureCountersLoaded()

        inspected.set(0L)
        blocked.set(0L)
        warned.set(0L)

        synchronized(eventsLock) {
            prefs.edit()
                .remove(KEY_EVENTS_JSON)
                .putLong(KEY_INSPECTED, 0L)
                .putLong(KEY_BLOCKED, 0L)
                .putLong(KEY_WARNED, 0L)
                .apply()
        }
    }

    private fun ensureCountersLoaded() {
        if (countersInitialized.get()) return

        synchronized(eventsLock) {
            if (countersInitialized.get()) return

            inspected.set(prefs.getLong(KEY_INSPECTED, 0L))
            blocked.set(prefs.getLong(KEY_BLOCKED, 0L))
            warned.set(prefs.getLong(KEY_WARNED, 0L))

            countersInitialized.set(true)
        }
    }

    private fun readEventsLocked(): List<ProtectionEvent> {

        val raw = prefs.getString(KEY_EVENTS_JSON, null)
            ?: return emptyList()

        return try {
            val arr = JSONArray(raw)

            buildList(arr.length()) {

                for (i in 0 until arr.length()) {

                    val obj = arr.optJSONObject(i) ?: continue

                    val domain = obj.optString("domain", "")
                    val action = obj.optString("action", "")

                    if (domain.isNotEmpty() && action.isNotEmpty()) {

                        add(
                            ProtectionEvent(
                                domain = domain,
                                action = action,
                                reason = obj.optString("reason", ""),
                                timestampMs = obj.optLong(
                                    "timestampMs",
                                    0L,
                                ),
                            ),
                        )
                    }
                }
            }

        } catch (_: Exception) {
            emptyList()
        }
    }

    companion object {

        const val ACTION_BLOCKED = "blocked"
        const val ACTION_WARNED = "warned"
        const val ACTION_ALLOWED = "allowed"

        private const val MAX_EVENTS = 200
        private const val DEDUP_WINDOW_MS = 5_000L

        private const val PREFS_NAME =
            "phishing_protection_history"

        private const val KEY_EVENTS_JSON = "events_json"
        private const val KEY_INSPECTED = "inspected_count"
        private const val KEY_BLOCKED = "blocked_count"
        private const val KEY_WARNED = "warned_count"

        private val eventsLock = Any()

        private val countersInitialized =
            AtomicBoolean(false)

        private val inspected = AtomicLong(0L)
        private val blocked = AtomicLong(0L)
        private val warned = AtomicLong(0L)
    }
}
