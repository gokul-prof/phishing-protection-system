import '../../core/network/api_client.dart';
import '../scan/detect_result.dart';
import 'scan_item.dart';

class HistoryPageData {
  const HistoryPageData(this.items, this.total);

  final List<ScanItem> items;
  final int total;
}

class HistoryRepository {
  HistoryRepository(this._api);

  final ApiClient _api;

  Future<HistoryPageData> fetch({
    required int page,
    required int pageSize,
    Verdict? verdict,
  }) async {
    final filter = verdict == null ? '' : '&verdict=${verdict.name}';
    final data = await _api.get('/api/history?page=$page&page_size=$pageSize$filter')
        as Map<String, dynamic>;
    final items = (data['items'] as List)
        .map((e) => ScanItem.fromJson(e as Map<String, dynamic>))
        .toList();
    return HistoryPageData(items, data['total'] as int);
  }

  Future<void> delete(String scanId) async {
    await _api.delete('/api/history/$scanId');
  }
}
