import '../../core/network/api_client.dart';
import 'dashboard_models.dart';

class DashboardRepository {
  DashboardRepository(this._api);

  final ApiClient _api;

  Future<ProtectionStatus> protectionStatus() async {
    final data = await _api.get('/api/protection/status');
    return ProtectionStatus.fromJson(data as Map<String, dynamic>);
  }

  Future<ProtectionStatus> setProtection(bool enabled) async {
    final path = enabled ? '/api/protection/enable' : '/api/protection/disable';
    final data = await _api.postJson(path, {});
    return ProtectionStatus.fromJson(data as Map<String, dynamic>);
  }

  Future<MyStats> myStats() async {
    final data = await _api.get('/api/stats/me');
    return MyStats.fromJson(data as Map<String, dynamic>);
  }
}
