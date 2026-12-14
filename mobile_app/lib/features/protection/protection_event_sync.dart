import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/network/api_client.dart';
import '../home/dashboard_repository.dart';
import 'protection_models.dart';

/// Shared uploader for Android VPN and iOS Safari background threat events.
/// Only uploads blocked/warned domains (never normal browsing) and deduplicates via timestamp.
class ProtectionEventSync {
  ProtectionEventSync(
    this._dashboard, {
    required this.source,
    this.onEventsRecorded,
  });

  final DashboardRepository _dashboard;
  final String source;
  final VoidCallback? onEventsRecorded;

  bool _syncing = false;

  String get _prefsKey => 'protection_events_last_sync_ms_$source';

  Future<void> sync(List<ProtectionHistoryEvent> events) async {
    if (_syncing || events.isEmpty) return;
    _syncing = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastMs = prefs.getInt(_prefsKey) ?? 0;
      final unsynced = events
          .where((e) => e.timestamp.millisecondsSinceEpoch > lastMs)
          .toList()
        ..sort((a, b) => a.timestamp.compareTo(b.timestamp));

      if (unsynced.isEmpty) return;

      final batch = unsynced.take(50).toList();
      final recorded = await _dashboard.reportProtectionEvents(
        source: source,
        events: batch,
      );
      final newestMs = batch.last.timestamp.millisecondsSinceEpoch;
      await prefs.setInt(_prefsKey, newestMs);
      if (recorded > 0) {
        onEventsRecorded?.call();
      }
    } on ApiException {
      // Keep unsynced events locally and retry on next refresh/event.
    } catch (_) {
      // SharedPreferences unavailable in isolated unit tests without binding.
    } finally {
      _syncing = false;
    }
  }
}
