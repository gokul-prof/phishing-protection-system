package com.example.mobile_app

import android.accessibilityservice.AccessibilityService
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import android.util.Log

class ChromeUrlAccessibilityService : AccessibilityService() {

    private var lastCapturedUrl = ""

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return
        if (event.packageName?.toString() != "com.android.chrome") return

        if (event.eventType != AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED &&
            event.eventType != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED
        ) return

        val root = rootInActiveWindow ?: return

        try {
            findChromeUrl(root)
        } finally {
            root.recycle()
        }
    }

    private fun findChromeUrl(node: AccessibilityNodeInfo) {
        val viewId = node.viewIdResourceName.orEmpty()
        val description = node.contentDescription?.toString().orEmpty()
        val text = node.text?.toString().orEmpty()

        val isUrlField =
            viewId.contains("url_bar", ignoreCase = true) ||
            viewId.contains("location_bar", ignoreCase = true)

        val candidate = if (isUrlField) {
            text.ifBlank { description }.trim()
        } else {
            ""
        }

        if ((candidate.startsWith("https://", true) ||
             candidate.startsWith("http://", true)) &&
            candidate != lastCapturedUrl
        ) {
            lastCapturedUrl = candidate
            ChromeUrlStore.save(applicationContext, candidate)
            Log.d("ChromeUrlCapture", "Saved Chrome URL: $candidate")
        }

        for (i in 0 until node.childCount) {
            val child = node.getChild(i) ?: continue
            try {
                findChromeUrl(child)
            } finally {
                child.recycle()
            }
        }
    }

    override fun onInterrupt() {
        Log.d("ChromeUrlCapture", "Accessibility service interrupted")
    }
}
