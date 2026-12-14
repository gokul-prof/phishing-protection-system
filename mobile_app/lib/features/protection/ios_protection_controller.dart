import 'package:material_ui/material_ui.dart';

import '../../core/network/api_client.dart';
import '../home/dashboard_repository.dart';
import 'ios_protection_bridge.dart';
import 'protection_event_sync.dart';
import 'protection_models.dart';

class IosProtectionController extends ChangeNotifier {
  IosProtectionController(
    this._dashboard, [
    IosProtectionBridge? bridge,
    VoidCallback? onEventsRecorded,
  ])  : _bridge = bridge ?? IosProtectionBridge(),
        _eventSync = ProtectionEventSync(
          _dashboard,
          source: 'ios_safari',
          onEventsRecorded: onEventsRecorded,
        );

  final DashboardRepository _dashboard;
  final IosProtectionBridge _bridge;
  final ProtectionEventSync _eventSync;

  IosProtectionStatus status = IosProtectionStatus.unsupported();
  List<ProtectionHistoryEvent> history = const [];
  bool loading = false;
  bool busy = false;
  bool syncing = false;
  String? error;

  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    await refresh();
  }

  Future<void> refresh() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      status = await _bridge.getStatus();
      history = await _bridge.getHistory();
      await _eventSync.sync(history);
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<bool> syncThreatList({bool silent = false}) async {
    if (syncing) return false;
    syncing = true;
    if (!silent) error = null;
    notifyListeners();
    try {
      final data = await _dashboard.fetchThreatBlocklist();
      status = await _bridge.updateBlocklist(
        blockedHosts: data.blockedHosts,
        allowlistedHosts: data.allowlistedHosts,
      );
      return true;
    } on ApiException catch (e) {
      if (!silent) error = e.message;
      return false;
    } finally {
      syncing = false;
      notifyListeners();
    }
  }

  Future<void> setEnabled(bool enabled) async {
    if (busy) return;
    busy = true;
    error = null;
    notifyListeners();
    try {
      if (enabled) {
        await syncThreatList(silent: true);
        if (!status.hasNotificationPermission) {
          await _bridge.requestNotificationPermission();
        }
      }
      status = await _bridge.setEnabled(enabled);
      try {
        await _dashboard.setProtection(enabled);
      } on ApiException {
        // Keep local App Group state updated even if offline.
      }
      history = await _bridge.getHistory();
      await _eventSync.sync(history);
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> updatePreferences({bool? blockPhishing, bool? notifySuspicious}) async {
    final nextBlock = blockPhishing ?? status.blockPhishing;
    final nextNotify = notifySuspicious ?? status.notifySuspicious;
    status = await _bridge.updatePreferences(
      blockPhishing: nextBlock,
      notifySuspicious: nextNotify,
    );
    notifyListeners();
    try {
      await _dashboard.updatePreferences(
        blockPhishing: nextBlock,
        notifySuspicious: nextNotify,
      );
    } on ApiException {
      // Local extension settings stay applied immediately.
    }
  }

  Future<void> clearHistory() async {
    status = await _bridge.clearHistory();
    history = const [];
    notifyListeners();
  }

  Future<void> openSettings() => _bridge.openAppSettings();
}
