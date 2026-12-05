import '../../core/network/api_client.dart';
import 'alert_item.dart';

class AlertsPageData {
  const AlertsPageData(this.items, this.total);

  final List<AlertItem> items;
  final int total;
}

class AlertsRepository {
  AlertsRepository(this._api);

  final ApiClient _api;

  Future<AlertsPageData> fetch({
    required int page,
    required int pageSize,
    required bool unreadOnly,
  }) async {
    final unread = unreadOnly ? '&unread_only=true' : '';
    final data = await _api.get('/api/alerts?page=$page&page_size=$pageSize$unread')
        as Map<String, dynamic>;
    final items = (data['items'] as List)
        .map((e) => AlertItem.fromJson(e as Map<String, dynamic>))
        .toList();
    return AlertsPageData(items, data['total'] as int);
  }

  /// Unread alerts count: page_size=1 kudutthu 'total' mattum edukkum.
  Future<int> unreadCount() async {
    final data = await _api.get('/api/alerts?unread_only=true&page_size=1')
        as Map<String, dynamic>;
    return data['total'] as int;
  }

  Future<void> markRead(int alertId) async {
    await _api.patch('/api/alerts/$alertId/read');
  }
}
