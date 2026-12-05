import 'package:material_ui/material_ui.dart';

import '../../core/network/api_client.dart';
import 'alert_item.dart';
import 'alerts_repository.dart';

class AlertsController extends ChangeNotifier {
  AlertsController(this._repo);

  final AlertsRepository _repo;
  static const int pageSize = 20;

  List<AlertItem> items = [];
  int unreadCount = 0;
  bool unreadOnly = false;
  bool loading = false;
  bool loadingMore = false;
  bool hasMore = false;
  String? error;

  int _page = 1;
  int _requestId = 0;

  Future<void> refresh() async {
    final id = ++_requestId;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final data = await _repo.fetch(page: 1, pageSize: pageSize, unreadOnly: unreadOnly);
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
    await refreshUnreadCount();
  }

  Future<void> loadMore() async {
    if (loading || loadingMore || !hasMore) return;
    final id = _requestId;
    loadingMore = true;
    notifyListeners();
    try {
      final data = await _repo.fetch(
        page: _page + 1,
        pageSize: pageSize,
        unreadOnly: unreadOnly,
      );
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

  /// Badge-ku. Fail aana silent-aa ignore (badge mukkiyam illa).
  Future<void> refreshUnreadCount() async {
    try {
      unreadCount = await _repo.unreadCount();
      notifyListeners();
    } on ApiException {
      // ignore
    }
  }

  Future<void> setUnreadOnly(bool value) async {
    if (unreadOnly == value) return;
    unreadOnly = value;
    await refresh();
  }

  /// Fail aana ApiException throw aagum.
  Future<void> markRead(AlertItem item) async {
    if (item.isRead) return;
    await _repo.markRead(item.id);
    if (unreadOnly) {
      items = items.where((a) => a.id != item.id).toList();
    } else {
      items = [
        for (final a in items) a.id == item.id ? a.copyWith(isRead: true) : a,
      ];
    }
    if (unreadCount > 0) unreadCount -= 1;
    notifyListeners();
  }
}
