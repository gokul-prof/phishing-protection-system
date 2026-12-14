import '../../core/network/api_client.dart';
import '../protection/protection_models.dart';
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

  Future<ProtectionStatus> updatePreferences({
    bool? blockPhishing,
    bool? notifySuspicious,
  }) async {
    final body = <String, dynamic>{};
    if (blockPhishing != null) body['block_phishing'] = blockPhishing;
    if (notifySuspicious != null) body['notify_suspicious'] = notifySuspicious;
    final data = await _api.patch('/api/protection/preferences', body: body);
    return ProtectionStatus.fromJson(data as Map<String, dynamic>);
  }

  Future<ThreatSyncData> fetchThreatBlocklist({int limit = 1000}) async {
    final data = await _api.get('/api/protection/threats?limit=$limit');
    return ThreatSyncData.fromJson(data as Map<String, dynamic>);
  }

  /// Syncs background-detected blocked/warned hostnames so activity stats & alerts stay up to date.
  Future<int> reportProtectionEvents({
    required String source,
    required List<ProtectionHistoryEvent> events,
  }) async {
    if (events.isEmpty) return 0;
    final payload = [
      for (final e in events)
        {
          'domain': e.domain,
          'action': e.action,
          'reason': e.reason.length > 100 ? e.reason.substring(0, 100) : e.reason,
          'timestamp_ms': e.timestamp.millisecondsSinceEpoch,
        },
    ];
    final data = await _api.postJson(
      '/api/protection/events',
      {'source': source, 'events': payload},
    );
    if (data is Map<String, dynamic>) {
      return (data['recorded'] as num?)?.toInt() ?? 0;
    }
    return 0;
  }

  Future<MyStats> myStats() async {
    final data = await _api.get('/api/stats/me');
    return MyStats.fromJson(data as Map<String, dynamic>);
  }
}
