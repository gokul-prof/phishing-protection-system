import 'package:material_ui/material_ui.dart';

import '../../core/network/api_client.dart';
import '../scan/detect_result.dart';
import 'history_repository.dart';
import 'scan_item.dart';

class HistoryController extends ChangeNotifier {
  HistoryController(this._repo);

  final HistoryRepository _repo;
  static const int pageSize = 20;

  List<ScanItem> items = [];
  Verdict? filter;
  bool loading = false;
  bool loadingMore = false;
  bool hasMore = false;
  String? error;

  int _page = 1;
  int _requestId = 0; // filter vegama maathina pazhaya response-a ignore panna

  Future<void> refresh() async {
    final id = ++_requestId;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final data = await _repo.fetch(page: 1, pageSize: pageSize, verdict: filter);
      if (id == _requestId) {
        items = data.items;
        _page = 1;
        hasMore = data.items.length < data.total;
      }
    } on ApiException catch (e) {
      if (id == _requestId) error = e.message;
    } finally {
      if (id == _requestId) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadMore() async {
    if (loading || loadingMore || !hasMore) return;
    final id = _requestId;
    loadingMore = true;
    notifyListeners();
    try {
      final data = await _repo.fetch(page: _page + 1, pageSize: pageSize, verdict: filter);
      if (id == _requestId) {
        items = [...items, ...data.items];
        _page += 1;
        hasMore = items.length < data.total;
      }
    } on ApiException catch (e) {
      if (id == _requestId) error = e.message;
    } finally {
      loadingMore = false;
      notifyListeners();
    }
  }

  Future<void> setFilter(Verdict? value) async {
    if (filter == value) return;
    filter = value;
    await refresh();
  }

  /// Fail aana ApiException throw aagum.
  Future<void> delete(String scanId) async {
    await _repo.delete(scanId);
    items = items.where((i) => i.scanId != scanId).toList();
    notifyListeners();
  }
}
