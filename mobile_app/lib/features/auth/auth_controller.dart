import 'package:material_ui/material_ui.dart';

import '../../core/network/api_client.dart';
import 'auth_repository.dart';
import 'user_profile.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

class AuthController extends ChangeNotifier {
  AuthController(this._repo);

  final AuthRepository _repo;

  AuthStatus _status = AuthStatus.unknown;
  UserProfile? _user;

  AuthStatus get status => _status;
  UserProfile? get user => _user;

  void _set(AuthStatus status) {
    _status = status;
    notifyListeners();
  }

  /// App start-la: save panna token irundha profile eduthu paakkum.
  Future<void> restoreSession() async {
    if (!await _repo.hasToken()) {
      _set(AuthStatus.unauthenticated);
      return;
    }
    try {
      _user = await _repo.profile();
      _set(AuthStatus.authenticated);
    } on ApiException catch (e) {
      // Token expire/invalid na mattum delete. Server reach aagala na token appadiye irukkum.
      if (e.isUnauthorized) await _repo.clearToken();
      _user = null;
      _set(AuthStatus.unauthenticated);
    }
  }

  /// Fail aana ApiException throw aagum (UI message kaattum).
  Future<void> login(String email, String password) async {
    await _repo.login(email, password);
    _user = await _repo.profile();
    _set(AuthStatus.authenticated);
  }

  Future<void> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    await _repo.register(email: email, fullName: fullName, password: password);
    await login(email, password);
  }

  Future<void> logout() async {
    await _repo.logout();
    _user = null;
    _set(AuthStatus.unauthenticated);
  }

  /// Token expire aana (401) apram: local token delete panni login screen-ku anuppum.
  Future<void> handleSessionExpired() async {
    if (_status != AuthStatus.authenticated) return;
    await _repo.clearToken();
    _user = null;
    _set(AuthStatus.unauthenticated);
  }
}
