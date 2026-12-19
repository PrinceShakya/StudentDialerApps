import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'api_exception.dart';
import 'token_store.dart';

class ApiClient {
  ApiClient({required this.baseUrl, required this.tokens, http.Client? client, this.onUnauthorized})
      : _http = client ?? http.Client();

  final Uri baseUrl;
  final TokenStore tokens;
  final http.Client _http;
  void Function()? onUnauthorized;
  String? _revoked;

  Future<dynamic> get(String path, {Map<String, String>? query}) => _send('GET', path, query: query);
  Future<dynamic> post(String path, {Object? body}) => _send('POST', path, body: body);
  Future<dynamic> put(String path, {Object? body}) => _send('PUT', path, body: body);
  Future<dynamic> delete(String path) => _send('DELETE', path);

  Future<dynamic> _send(String method, String path, {Map<String, String>? query, Object? body}) async {
    final token = await tokens.read();
    final req = http.Request(method, baseUrl.resolve('/api/$path').replace(queryParameters: query))
      ..headers['Accept'] = 'application/json';
    if (token != null) req.headers['Authorization'] = 'Bearer $token';
    if (body != null) {
      req.headers['Content-Type'] = 'application/json';
      req.body = jsonEncode(body);
    }

    final http.Response res;
    try {
      res = await _http.send(req).then(http.Response.fromStream).timeout(const Duration(seconds: 20));
    } on SocketException {
      throw const ApiException(0, network: true);
    } on TimeoutException {
      throw const ApiException(0, network: true);
    } on http.ClientException {
      throw const ApiException(0, network: true);
    }

    if (res.statusCode == 401) {
      // Fire once per revoked token, even when several requests fail together, and
      // never for a token that has since been replaced (a late reply for the last user).
      if (token == null || _revoked != token) {
        _revoked = token;
        if (await tokens.read() == token) {
          await tokens.clear();
          onUnauthorized?.call();
        }
      }
      throw const ApiException(401);
    }
    final decoded = res.body.isEmpty ? null : _tryJson(res.body);
    if (res.statusCode >= 200 && res.statusCode < 300) return decoded;
    throw ApiException(res.statusCode, code: decoded is Map ? decoded['error'] as String? : null);
  }

  static dynamic _tryJson(String s) {
    try {
      return jsonDecode(s);
    } on FormatException {
      return null;
    }
  }
}
