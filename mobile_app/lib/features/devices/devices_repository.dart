import '../../core/network/api_client.dart';
import 'device_info.dart';

class DevicesRepository {
  DevicesRepository(this._api);

  final ApiClient _api;

  Future<List<DeviceInfo>> list() async {
    final data = await _api.get('/api/devices') as List;
    return data.map((e) => DeviceInfo.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<DeviceInfo> register({required String name, required String platform}) async {
    final data = await _api.postJson(
      '/api/devices/register',
      {'name': name, 'platform': platform},
    );
    return DeviceInfo.fromJson(data as Map<String, dynamic>);
  }

  Future<void> delete(String deviceId) async {
    await _api.delete('/api/devices/$deviceId');
  }
}
