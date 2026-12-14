import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../i18n/app_strings.dart';
import '../storage/token_storage.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient(this._tokens);

  final TokenStorage _tokens;

  /// Login pannina request-ku 401 vandha (token expire), idhu call aagum.
  void Function()? onUnauthorized;

  static const Duration _timeout = Duration(seconds: 15);
  static const Duration _downloadTimeout = Duration(seconds: 30);

  Uri _uri(String path) => Uri.parse('${AppConfig.apiBaseUrl}$path');

  Future<Map<String, String>> _headers({
    required bool auth,
    String? contentType,
    String accept = 'application/json',
  }) async {
    final headers = <String, String>{'Accept': accept};
    if (contentType != null) headers['Content-Type'] = contentType;
    if (auth) {
      final token = await _tokens.read();
      if (token != null) headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  Future<dynamic> get(String path, {bool auth = true}) async {
    final headers = await _headers(auth: auth);
    return _send(() => http.get(_uri(path), headers: headers), auth: auth);
  }

  /// PDF maadhiri binary download-ku.
  Future<Uint8List> getBytes(String path, {String accept = 'application/pdf'}) async {
    final headers = await _headers(auth: true, accept: accept);
    final response = await _sendRaw(
      () => http.get(_uri(path), headers: headers),
      auth: true,
      timeout: _downloadTimeout,
    );
    return response.bodyBytes;
  }

  Future<dynamic> postJson(
    String path,
    Map<String, dynamic> body, {
    bool auth = true,
  }) async {
    final headers = await _headers(auth: auth, contentType: 'application/json');
    return _send(
      () => http.post(_uri(path), headers: headers, body: jsonEncode(body)),
      auth: auth,
    );
  }

  /// Login endpoint form-encoded (OAuth2 password form) edhirpaarkkum.
  Future<dynamic> postForm(String path, Map<String, String> body) async {
    final headers = await _headers(auth: false);
    return _send(
      () => http.post(_uri(path), headers: headers, body: body),
      auth: false,
    );
  }

  Future<dynamic> patch(
    String path, {
    Map<String, dynamic>? body,
    bool auth = true,
  }) async {
    final headers = await _headers(
      auth: auth,
      contentType: body != null ? 'application/json' : null,
    );
    return _send(
      () => http.patch(
        _uri(path),
        headers: headers,
        body: body != null ? jsonEncode(body) : null,
      ),
      auth: auth,
    );
  }

  Future<dynamic> delete(String path, {bool auth = true}) async {
    final headers = await _headers(auth: auth);
    return _send(() => http.delete(_uri(path), headers: headers), auth: auth);
  }

  /// JSON response-kaaga.
  Future<dynamic> _send(
    Future<http.Response> Function() request, {
    required bool auth,
  }) async {
    final response = await _sendRaw(request, auth: auth, timeout: _timeout);
    if (response.bodyBytes.isEmpty) return null;
    return jsonDecode(utf8.decode(response.bodyBytes));
  }

  /// 2xx na response tharum, illana ApiException throw pannum.
  Future<http.Response> _sendRaw(
    Future<http.Response> Function() request, {
    required bool auth,
    required Duration timeout,
  }) async {
    final strings = AppStrings.current;
    http.Response response;
    try {
      response = await request().timeout(timeout);
    } on TimeoutException {
      throw ApiException(strings.errTimeout);
    } on SocketException {
      throw ApiException(strings.errUnreachable);
    } on http.ClientException {
      throw ApiException(strings.errUnreachable);
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return response;
    }

    final error = ApiException(
      _errorMessage(response, strings),
      statusCode: response.statusCode,
    );
    if (auth && error.isUnauthorized) onUnauthorized?.call();
    throw error;
  }

  String _errorMessage(http.Response response, AppStrings strings) {
    try {
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      final detail = data is Map ? data['detail'] : null;
      if (detail is String) return detail;
      if (detail is List && detail.isNotEmpty) {
        final first = detail.first;
        if (first is Map && first['msg'] is String) {
          return (first['msg'] as String).replaceFirst('Value error, ', '');
        }
      }
    } catch (_) {
      // body JSON illa na generic message
    }
    return strings.errGeneric(response.statusCode);
  }
}
