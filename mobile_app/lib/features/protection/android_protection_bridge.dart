
import 'dart:io';

import 'package:flutter/services.dart';

import 'protection_models.dart';

class StartVpnOutcome {
  const StartVpnOutcome({required this.started, required this.status});

  final bool started;
  final AndroidProtectionStatus status;
}

/// Abstracts Android native VPN protection MethodChannel/EventChannel calls.
class AndroidProtectionBridge {
  static const MethodChannel _method =
      MethodChannel('com.phishingprotection/android_protection');

  static const EventChannel _events =
      EventChannel('com.phishingprotection/android_protection_events');

  bool get _isAndroid => Platform.isAndroid;

  Future<AndroidProtectionStatus> getStatus() async {
    if (!_isAndroid) return AndroidProtectionStatus.unsupported();

    try {
      final raw =
          await _method.invokeMapMethod<Object?, Object?>('getStatus');

      return raw == null
          ? AndroidProtectionStatus.unsupported()
          : AndroidProtectionStatus.fromMap(raw);
    } on MissingPluginException {
      return AndroidProtectionStatus.unsupported();
    }
  }

  Future<StartVpnOutcome> prepareAndStart() async {
    if (!_isAndroid) {
      return StartVpnOutcome(
        started: false,
        status: AndroidProtectionStatus.unsupported(),
      );
    }

    try {
      final raw =
          await _method.invokeMapMethod<Object?, Object?>('prepareAndStart');

      final started = (raw?['started'] as bool?) ?? false;
      final statusMap = raw?['status'] as Map<Object?, Object?>?;

      return StartVpnOutcome(
        started: started,
        status: statusMap == null
            ? AndroidProtectionStatus.unsupported()
            : AndroidProtectionStatus.fromMap(statusMap),
      );
    } on MissingPluginException {
      return StartVpnOutcome(
        started: false,
        status: AndroidProtectionStatus.unsupported(),
      );
    }
  }

  Future<AndroidProtectionStatus> stop() async {
    if (!_isAndroid) return AndroidProtectionStatus.unsupported();

    try {
      final raw = await _method.invokeMapMethod<Object?, Object?>('stop');

      return raw == null
          ? AndroidProtectionStatus.unsupported()
          : AndroidProtectionStatus.fromMap(raw);
    } on MissingPluginException {
      return AndroidProtectionStatus.unsupported();
    }
  }

  Future<AndroidProtectionStatus> updatePreferences({
    required bool blockPhishing,
    required bool notifySuspicious,
  }) async {
    if (!_isAndroid) return AndroidProtectionStatus.unsupported();

    try {
      final raw = await _method.invokeMapMethod<Object?, Object?>(
        'updatePreferences',
        {
          'blockPhishing': blockPhishing,
          'notifySuspicious': notifySuspicious,
        },
      );

      return raw == null
          ? AndroidProtectionStatus.unsupported()
          : AndroidProtectionStatus.fromMap(raw);
    } on MissingPluginException {
      return AndroidProtectionStatus.unsupported();
    }
  }

  Future<AndroidProtectionStatus> updateBlocklist({
    required List<String> blockedHosts,
    required List<String> allowlistedHosts,
  }) async {
    if (!_isAndroid) return AndroidProtectionStatus.unsupported();

    try {
      final raw = await _method.invokeMapMethod<Object?, Object?>(
        'updateBlocklist',
        {
          'blockedHosts': blockedHosts,
          'allowlistedHosts': allowlistedHosts,
        },
      );

      return raw == null
          ? AndroidProtectionStatus.unsupported()
          : AndroidProtectionStatus.fromMap(raw);
    } on MissingPluginException {
      return AndroidProtectionStatus.unsupported();
    }
  }

  Future<List<ProtectionHistoryEvent>> getHistory() async {
    if (!_isAndroid) return const [];

    try {
      final raw = await _method.invokeMethod<List<dynamic>>('getHistory');

      if (raw == null) return const [];

      return raw
          .whereType<Map<Object?, Object?>>()
          .map(ProtectionHistoryEvent.fromMap)
          .toList();
    } on MissingPluginException {
      return const [];
    }
  }

  Future<void> clearHistory() async {
    if (!_isAndroid) return;

    try {
      await _method.invokeMethod<void>('clearHistory');
    } on MissingPluginException {
      // Ignore in widget tests / non-Android shells.
    }
  }

  // Get URLs captured from Chrome's visible address bar.
  Future<List<Map<String, dynamic>>> getChromeUrls() async {
    if (!_isAndroid) return const [];

    try {
      final raw =
          await _method.invokeMethod<List<dynamic>>('getChromeUrls');

      if (raw == null) return const [];

      return raw
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    } on MissingPluginException {
      return const [];
    }
  }

  // Clear locally stored Chrome URLs.
  Future<void> clearChromeUrls() async {
    if (!_isAndroid) return;

    try {
      await _method.invokeMethod<void>('clearChromeUrls');
    } on MissingPluginException {
      // Ignore in widget tests / non-Android shells.
    }
  }

  Future<String?> consumeSharedUrl() async {
    if (!_isAndroid) return null;

    try {
      final raw =
          await _method.invokeMethod<String>('consumeSharedUrl');

      final trimmed = raw?.trim();

      return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    } on MissingPluginException {
      return null;
    }
  }

  Stream<AndroidProtectionStatus> statusStream() {
    if (!_isAndroid) return const Stream.empty();

    return _events.receiveBroadcastStream().map((event) {
      if (event is Map<Object?, Object?>) {
        return AndroidProtectionStatus.fromMap(event);
      }

      return AndroidProtectionStatus.unsupported();
    });
  }
}

