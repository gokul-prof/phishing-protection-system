import 'package:flutter/services.dart';

class VoiceAlertBridge {
  static const _channel =
      MethodChannel('com.phishingprotection/android_protection');

  static Future<void> speak(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    try {
      await _channel.invokeMethod('speakAlert', {'text': trimmed});
    } on MissingPluginException {
      // Unsupported platform or widget test environment
    } on PlatformException {
      // Non-blocking voice fallback
    }
  }
}
