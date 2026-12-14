package com.phishingprotection.android

import java.util.concurrent.CopyOnWriteArraySet

enum class VpnRunState(val wireName: String) {
    STOPPED("stopped"),
    CONNECTING("connecting"),
    ACTIVE("active"),
    ERROR("error"),
}

object ProtectionState {
    @Volatile
    var runState: VpnRunState = VpnRunState.STOPPED
        private set

    @Volatile
    var lastError: String? = null
        private set

    private val listeners = CopyOnWriteArraySet<() -> Unit>()

    fun addListener(listener: () -> Unit) {
        listeners.add(listener)
    }

    fun removeListener(listener: () -> Unit) {
        listeners.remove(listener)
    }

    fun update(state: VpnRunState, error: String? = null) {
        runState = state
        lastError = error
        notifyChanged()
    }

    fun notifyChanged() {
        for (listener in listeners) {
            listener.invoke()
        }
    }
}
