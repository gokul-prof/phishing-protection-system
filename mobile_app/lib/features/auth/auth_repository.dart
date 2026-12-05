import '../../core/network/api_client.dart';
import '../../core/storage/token_storage.dart';
import 'user_profile.dart';

class AuthRepository {
  AuthRepository(this._api, this._tokens);

  final ApiClient _api;
  final TokenStorage _tokens;

  Future<bool> hasToken() async => (await _tokens.read()) != null;

  Future<void> clearToken() => _tokens.clear();

  Future<void> register({
    required String email,
    required String fullName,
    required String password,
  }) async {
    await _api.postJson(
      '/api/auth/register',
      {'email': email, 'full_name': fullName, 'password': password},
      auth: false,
    );
  }

  Future<void> login(String email, String password) async {
    final data = await _api.postForm(
      '/api/auth/login',
      {'username': email, 'password': password},
    );
    await _tokens.write(data['access_token'] as String);
  }

  Future<UserProfile> profile() async {
    final data = await _api.get('/api/auth/profile');
    return UserProfile.fromJson(data as Map<String, dynamic>);
  }

  Future<void> logout() async {
    try {
      await _api.postJson('/api/auth/logout', {});
    } catch (_) {
      // Server-ku reach aagala na kooda local token-a delete pannanum
    } finally {
      await _tokens.clear();
    }
  }
}
