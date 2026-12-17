
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/i18n/app_strings.dart';
import '../../core/network/api_client.dart';
import '../home/dashboard_repository.dart';
import 'android_protection_bridge.dart';
import 'protection_event_sync.dart';
import 'protection_models.dart';

class AndroidProtectionController extends ChangeNotifier {
  AndroidProtectionController(
    this._dashboard, [
    AndroidProtectionBridge? bridge,
    VoidCallback? onEventsRecorded,
  ])  : _bridge = bridge ?? AndroidProtectionBridge(),
        _eventSync = ProtectionEventSync(
          _dashboard,
          source: 'android_vpn',
          onEventsRecorded: onEventsRecorded,
        );

  final DashboardRepository _dashboard;
  final AndroidProtectionBridge _bridge;
  final ProtectionEventSync _eventSync;

  AndroidProtectionStatus status = AndroidProtectionStatus.unsupported();

  List<ProtectionHistoryEvent> history = const [];

  // Chrome URLs captured by Android Accessibility Service.
  List<Map<String, dynamic>> chromeUrls = const [];

  bool loading = false;
  bool busy = false;
  bool syncing = false;
  String? error;

  StreamSubscription<AndroidProtectionStatus>? _sub;
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    await refresh();

    _sub = _bridge.statusStream().listen((next) async {
      status = next;
      history = await _bridge.getHistory();
      chromeUrls = await _bridge.getChromeUrls();

      notifyListeners();

      await _eventSync.sync(history);
    });
  }

  Future<void> refresh() async {
    loading = true;
    error = null;
    notifyListeners();

    try {
      status = await _bridge.getStatus();
      history = await _bridge.getHistory();
      chromeUrls = await _bridge.getChromeUrls();

      await _eventSync.sync(history);
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  /// Refresh Chrome captured URL history.
  Future<void> refreshChromeUrls() async {
    chromeUrls = await _bridge.getChromeUrls();
    notifyListeners();
  }

  /// Clear Chrome captured URL history only.
  Future<void> clearChromeUrls() async {
    await _bridge.clearChromeUrls();
    chromeUrls = const [];
    notifyListeners();
  }

  /// Fetches latest active threats + admin false-positive overrides from backend.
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

  /// Requests Android notification + VPN consent if needed,
  /// then starts DNS VPN service.
  Future<bool> startProtection() async {
    if (busy) return false;

    busy = true;
    error = null;
    notifyListeners();

    try {
      await syncThreatList(silent: true);

      final outcome = await _bridge.prepareAndStart();

      status = outcome.status;

      if (!outcome.started) {
        error = AppStrings.current.vpnConsentDeclined;
        return false;
      }

      try {
        await _dashboard.setProtection(true);
      } on ApiException {
        // Keep local VPN protection active even if backend sync fails offline.
      }

      history = await _bridge.getHistory();
      chromeUrls = await _bridge.getChromeUrls();

      await _eventSync.sync(history);

      return true;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> stopProtection() async {
    if (busy) return;

    busy = true;
    error = null;
    notifyListeners();

    try {
      status = await _bridge.stop();

      try {
        await _dashboard.setProtection(false);
      } on ApiException {
        // Ignore offline backend sync failure when stopping local VPN.
      }
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> updatePreferences({
    bool? blockPhishing,
    bool? notifySuspicious,
  }) async {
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
      // Local protection preference stays updated immediately.
    }
  }

  Future<void> clearHistory() async {
    await _bridge.clearHistory();

    history = const [];

    status = await _bridge.getStatus();

    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
