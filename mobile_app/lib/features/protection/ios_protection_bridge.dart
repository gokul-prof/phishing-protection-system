import 'dart:io';

import 'package:flutter/services.dart';

import 'protection_models.dart';

/// Abstracts iOS Safari Content Blocker + Safari Web Extension MethodChannel calls.
class IosProtectionBridge {
  static const MethodChannel _method = MethodChannel('com.phishingprotection/ios_protection');

  bool get _isIos => Platform.isIOS;

  Future<IosProtectionStatus> getStatus() async {
    if (!_isIos) return IosProtectionStatus.unsupported();
    try {
      final raw = await _method.invokeMapMethod<Object?, Object?>('getStatus');
      return raw == null ? IosProtectionStatus.unsupported() : IosProtectionStatus.fromMap(raw);
    } on MissingPluginException {
      return IosProtectionStatus.unsupported();
    }
  }

  Future<IosProtectionStatus> setEnabled(bool enabled) async {
    if (!_isIos) return IosProtectionStatus.unsupported();
    try {
      final raw = await _method.invokeMapMethod<Object?, Object?>('setEnabled', {'enabled': enabled});
      return raw == null ? IosProtectionStatus.unsupported() : IosProtectionStatus.fromMap(raw);
    } on MissingPluginException {
      return IosProtectionStatus.unsupported();
    }
  }

  Future<IosProtectionStatus> updatePreferences({
    required bool blockPhishing,
    required bool notifySuspicious,
  }) async {
    if (!_isIos) return IosProtectionStatus.unsupported();
    try {
      final raw = await _method.invokeMapMethod<Object?, Object?>('updatePreferences', {
        'blockPhishing': blockPhishing,
        'notifySuspicious': notifySuspicious,
      });
      return raw == null ? IosProtectionStatus.unsupported() : IosProtectionStatus.fromMap(raw);
    } on MissingPluginException {
      return IosProtectionStatus.unsupported();
    }
  }

  Future<IosProtectionStatus> updateBlocklist({
    required List<String> blockedHosts,
    required List<String> allowlistedHosts,
  }) async {
    if (!_isIos) return IosProtectionStatus.unsupported();
    try {
      final raw = await _method.invokeMapMethod<Object?, Object?>('updateBlocklist', {
        'blockedHosts': blockedHosts,
        'allowlistedHosts': allowlistedHosts,
      });
      return raw == null ? IosProtectionStatus.unsupported() : IosProtectionStatus.fromMap(raw);
    } on MissingPluginException {
      return IosProtectionStatus.unsupported();
    }
  }

  Future<bool> requestNotificationPermission() async {
    if (!_isIos) return false;
    try {
      final granted = await _method.invokeMethod<bool>('requestNotificationPermission');
      return granted ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<List<ProtectionHistoryEvent>> getHistory() async {
    if (!_isIos) return const [];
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

  Future<IosProtectionStatus> clearHistory() async {
    if (!_isIos) return IosProtectionStatus.unsupported();
    try {
      final raw = await _method.invokeMapMethod<Object?, Object?>('clearHistory');
      return raw == null ? IosProtectionStatus.unsupported() : IosProtectionStatus.fromMap(raw);
    } on MissingPluginException {
      return IosProtectionStatus.unsupported();
    }
  }

  Future<bool> openAppSettings() async {
    if (!_isIos) return false;
    try {
      final opened = await _method.invokeMethod<bool>('openAppSettings');
      return opened ?? false;
    } on MissingPluginException {
      return false;
    }
  }
}
