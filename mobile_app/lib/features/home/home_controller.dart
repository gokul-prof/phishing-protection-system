import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/network/api_client.dart';
import '../devices/device_storage.dart';
import '../devices/devices_repository.dart';
import 'dashboard_models.dart';
import 'dashboard_repository.dart';

class HomeController extends ChangeNotifier {
  HomeController(this._dashboard, this._devices, this._deviceStorage);

  final DashboardRepository _dashboard;
  final DevicesRepository _devices;
  final DeviceStorage _deviceStorage;

  ProtectionStatus? protection;
  MyStats? stats;
  bool loading = false;
  bool busy = false; // switch maatrumbodhu
  String? error;

  bool _refreshing = false;

  Future<void> refresh() async {
    if (_refreshing) return; // rendu thadava device register aagaama
    _refreshing = true;
    loading = true;
    error = null;
    notifyListeners();
    try {
      await _ensureDeviceRegistered();
      final results = await Future.wait<Object>([
        _dashboard.protectionStatus(),
        _dashboard.myStats(),
      ]);
      protection = results[0] as ProtectionStatus;
      stats = results[1] as MyStats;
    } on ApiException catch (e) {
      error = e.message;
    } finally {
      _refreshing = false;
      loading = false;
      notifyListeners();
    }
  }

  /// Indha phone account-la illa na "Android phone" nu register pannum.
  Future<void> _ensureDeviceRegistered() async {
    try {
      final storedId = await _deviceStorage.read();
      final devices = await _devices.list();
      if (storedId != null && devices.any((d) => d.deviceId == storedId)) return;
      final device = await _devices.register(
        name: Platform.isIOS ? 'iPhone' : 'Android phone',
        platform: Platform.isIOS ? 'ios' : 'android',
      );
      await _deviceStorage.write(device.deviceId);
    } on ApiException {
      // Device register fail aanaalum dashboard load aagattum
    }
  }

  /// Fail aana ApiException throw aagum (UI snackbar kaattum).
  Future<void> setProtection(bool enabled) async {
    busy = true;
    notifyListeners();
    try {
      protection = await _dashboard.setProtection(enabled);
    } finally {
      busy = false;
      notifyListeners();
    }
  }
}
