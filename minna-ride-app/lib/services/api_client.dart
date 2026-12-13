import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';

class ApiException implements Exception {
  ApiException(this.message, [this.status]);
  final String message;
  final int? status;
  @override
  String toString() => message;
}

/// Thin JSON client for the Django API.
class ApiClient {
  ApiClient({String? baseUrl}) : baseUrl = baseUrl ?? AppConfig.apiBaseUrl;

  final String baseUrl;
  String? token;
  static const _timeout = Duration(seconds: 8);

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (token != null) 'Authorization': 'Token $token',
      };

  Uri _uri(String path) => Uri.parse('$baseUrl/api/$path');

  Future<dynamic> get(String path) async => _handle(await http.get(_uri(path), headers: _headers).timeout(_timeout));

  Future<dynamic> post(String path, [Map<String, dynamic>? body]) async => _handle(
      await http.post(_uri(path), headers: _headers, body: jsonEncode(body ?? {})).timeout(_timeout));

  Future<dynamic> patch(String path, Map<String, dynamic> body) async =>
      _handle(await http.patch(_uri(path), headers: _headers, body: jsonEncode(body)).timeout(_timeout));

  Future<dynamic> delete(String path) async =>
      _handle(await http.delete(_uri(path), headers: _headers).timeout(_timeout));

  dynamic _handle(http.Response res) {
    final text = utf8.decode(res.bodyBytes);
    final data = text.isEmpty ? null : jsonDecode(text);
    if (res.statusCode >= 200 && res.statusCode < 300) return data;
    var msg = 'Something went wrong (${res.statusCode})';
    if (data is Map && data['detail'] != null) {
      msg = '${data['detail']}';
    } else if (data is Map && data.isNotEmpty) {
      final first = data.values.first;
      msg = first is List && first.isNotEmpty ? '${first.first}' : '$first';
    }
    throw ApiException(msg, res.statusCode);
  }

  /// True when the API answers within a couple of seconds.
  Future<bool> ping() async {
    try {
      final res = await http.get(_uri('config/')).timeout(const Duration(seconds: 3));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }
}
