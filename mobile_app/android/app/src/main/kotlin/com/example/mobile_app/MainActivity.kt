
package com.example.mobile_app

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.speech.tts.TextToSpeech
import java.util.Locale
import androidx.core.app.ActivityCompat
import com.phishingprotection.android.ProtectionManager
import com.phishingprotection.android.ProtectionState
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private lateinit var protectionManager: ProtectionManager
    private val mainHandler = Handler(Looper.getMainLooper())

    private var tts: TextToSpeech? = null
    private var ttsReady = false

    private var pendingStartResult: MethodChannel.Result? = null
    private var pendingSharedUrl: String? = null
    private var eventSink: EventChannel.EventSink? = null

    private val stateListener: () -> Unit = {
        mainHandler.post {
            eventSink?.success(protectionManager.getStatusMap())
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        protectionManager = ProtectionManager(applicationContext)
        captureSharedIntent(intent)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            METHOD_CHANNEL
        ).setMethodCallHandler(::handleMethodCall)

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            EVENT_CHANNEL
        ).setStreamHandler(object : EventChannel.StreamHandler {

            override fun onListen(
                arguments: Any?,
                events: EventChannel.EventSink?
            ) {
                eventSink = events
                ProtectionState.addListener(stateListener)
                events?.success(protectionManager.getStatusMap())
            }

            override fun onCancel(arguments: Any?) {
                ProtectionState.removeListener(stateListener)
                eventSink = null
            }
        })
    }

    private fun handleMethodCall(
        call: MethodCall,
        result: MethodChannel.Result
    ) {
        when (call.method) {

            "getStatus" ->
                result.success(protectionManager.getStatusMap())

            "prepareAndStart" -> {
                if (pendingStartResult != null) {
                    result.error(
                        "BUSY",
                        "Permission request already in progress",
                        null
                    )
                    return
                }

                pendingStartResult = result
                startWithPermissions()
            }

            "stop" -> {
                protectionManager.stopService()
                result.success(protectionManager.getStatusMap())
            }

            "updatePreferences" -> {
                val blockPhishing =
                    call.argument<Boolean>("blockPhishing") ?: true

                val notifySuspicious =
                    call.argument<Boolean>("notifySuspicious") ?: true

                protectionManager.updatePreferences(
                    blockPhishing,
                    notifySuspicious
                )

                result.success(protectionManager.getStatusMap())
            }

            "updateBlocklist" -> {
                val blocked =
                    call.argument<List<String>>("blockedHosts") ?: emptyList()

                val allowed =
                    call.argument<List<String>>("allowlistedHosts") ?: emptyList()

                protectionManager.updateBlocklist(blocked, allowed)
                result.success(protectionManager.getStatusMap())
            }

            "getHistory" ->
                result.success(protectionManager.getHistoryList())

            "clearHistory" -> {
                protectionManager.clearHistory()
                result.success(null)
            }

            "speakAlert" -> {
                val text =
                    call.argument<String>("text")?.trim().orEmpty()

                speakVoiceWarning(text)
                result.success(true)
            }

            "consumeSharedUrl" -> {
                val url = pendingSharedUrl
                pendingSharedUrl = null
                result.success(url)
            }

            // Chrome URL history
            "getChromeUrls" -> {
                result.success(
                    ChromeUrlStore.getAll(applicationContext)
                )
            }

            "clearChromeUrls" -> {
                ChromeUrlStore.clear(applicationContext)
                result.success(null)
            }

            // Open Android Accessibility Settings
            "openAccessibilitySettings" -> {
                try {
                    val accessibilityIntent =
                        Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)

                    startActivity(accessibilityIntent)
                    result.success(true)

                } catch (e: Exception) {
                    result.error(
                        "ACCESSIBILITY_SETTINGS_ERROR",
                        "Unable to open Accessibility Settings",
                        e.message
                    )
                }
            }

            else -> result.notImplemented()
        }
    }

    private fun startWithPermissions() {
        if (
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            !protectionManager.hasNotificationPermission()
        ) {
            ActivityCompat.requestPermissions(
                this,
                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                REQ_NOTIFICATIONS
            )
            return
        }

        requestVpnConsentOrStart()
    }

    private fun requestVpnConsentOrStart() {
        val prepareIntent = protectionManager.prepareVpnIntent()

        if (prepareIntent != null) {
            @Suppress("DEPRECATION")
            startActivityForResult(
                prepareIntent,
                REQ_VPN_CONSENT
            )
            return
        }

        protectionManager.startService()

        val res = pendingStartResult
        pendingStartResult = null

        res?.success(
            mapOf(
                "started" to true,
                "status" to protectionManager.getStatusMap()
            )
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(
            requestCode,
            permissions,
            grantResults
        )

        if (
            requestCode == REQ_NOTIFICATIONS &&
            pendingStartResult != null
        ) {
            requestVpnConsentOrStart()
        }
    }

    @Deprecated(
        "Required for VpnService.prepare ActivityResult compatibility on FlutterActivity"
    )
    override fun onActivityResult(
        requestCode: Int,
        resultCode: Int,
        data: Intent?
    ) {
        super.onActivityResult(requestCode, resultCode, data)

        if (requestCode != REQ_VPN_CONSENT) return

        val res = pendingStartResult ?: return
        pendingStartResult = null

        if (resultCode == Activity.RESULT_OK) {
            protectionManager.startService()

            res.success(
                mapOf(
                    "started" to true,
                    "status" to protectionManager.getStatusMap()
                )
            )
        } else {
            res.success(
                mapOf(
                    "started" to false,
                    "status" to protectionManager.getStatusMap()
                )
            )
        }
    }

    private fun speakVoiceWarning(text: String) {
        if (text.isEmpty()) return

        if (tts == null) {
            tts = TextToSpeech(applicationContext) { status ->
                ttsReady = status == TextToSpeech.SUCCESS

                if (ttsReady) {
                    tts?.language = Locale.US
                    tts?.speak(
                        text,
                        TextToSpeech.QUEUE_FLUSH,
                        null,
                        "phishguard_alert"
                    )
                }
            }
        } else if (ttsReady) {
            tts?.speak(
                text,
                TextToSpeech.QUEUE_FLUSH,
                null,
                "phishguard_alert"
            )
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        captureSharedIntent(intent)
    }

    private fun captureSharedIntent(intent: Intent?) {
        if (intent?.action != Intent.ACTION_SEND) return

        val raw =
            intent.getStringExtra(Intent.EXTRA_TEXT)?.trim() ?: return

        val match = Regex(
            "https?://[^\\s\"'<>]+",
            RegexOption.IGNORE_CASE
        ).find(raw)

        if (match != null) {
            pendingSharedUrl = match.value
            return
        }

        val firstToken =
            raw.split(Regex("\\s+")).firstOrNull()?.trim()

        if (
            firstToken != null &&
            firstToken.contains('.') &&
            !firstToken.contains('@')
        ) {
            pendingSharedUrl = "https://$firstToken"
        }
    }

    override fun onDestroy() {
        ProtectionState.removeListener(stateListener)
        eventSink = null

        tts?.stop()
        tts?.shutdown()
        tts = null

        super.onDestroy()
    }

    companion object {
        private const val METHOD_CHANNEL =
            "com.phishingprotection/android_protection"

        private const val EVENT_CHANNEL =
            "com.phishingprotection/android_protection_events"

        private const val REQ_NOTIFICATIONS = 7101
        private const val REQ_VPN_CONSENT = 7102
    }
}
