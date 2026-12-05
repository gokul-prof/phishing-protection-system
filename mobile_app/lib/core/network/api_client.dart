import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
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
  static const String _unreachable =
      'Cannot reach the server. Check the USB connection and that the backend is running.';

  Uri _uri(String path) => Uri.parse('${AppConfig.apiBaseUrl}$path');

  Future<Map<String, String>> _headers({
    required bool auth,
    String? contentType,
  }) async {
    final headers = <String, String>{'Accept': 'application/json'};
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

  Future<dynamic> patch(String path, {bool auth = true}) async {
    final headers = await _headers(auth: auth);
    return _send(() => http.patch(_uri(path), headers: headers), auth: auth);
  }

  Future<dynamic> delete(String path, {bool auth = true}) async {
    final headers = await _headers(auth: auth);
    return _send(() => http.delete(_uri(path), headers: headers), auth: auth);
  }

  Future<dynamic> _send(
    Future<http.Response> Function() request, {
    required bool auth,
  }) async {
    http.Response response;
    try {
      response = await request().timeout(_timeout);
    } on TimeoutException {
      throw ApiException('The server took too long to respond. Please try again.');
    } on SocketException {
      throw ApiException(_unreachable);
    } on http.ClientException {
      throw ApiException(_unreachable);
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.bodyBytes.isEmpty) return null;
      return jsonDecode(utf8.decode(response.bodyBytes));
    }

    final error = ApiException(
      _errorMessage(response),
      statusCode: response.statusCode,
    );
    if (auth && error.isUnauthorized) onUnauthorized?.call();
    throw error;
  }

  String _errorMessage(http.Response response) {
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
    return 'Something went wrong (${response.statusCode}).';
  }
}
