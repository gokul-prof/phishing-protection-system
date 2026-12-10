import 'package:shared_preferences/shared_preferences.dart';

/// Indha phone-oda server device_id (secret illa, adhunaala normal preferences).
class DeviceStorage {
  static const String _key = 'device_id';

  Future<String?> read() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_key);
  }

  Future<void> write(String deviceId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, deviceId);
  }
}
