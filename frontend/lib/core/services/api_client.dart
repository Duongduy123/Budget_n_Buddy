import 'dart:convert';
import 'package:http/http.dart' as http;
import '../constants/api_constants.dart';
import 'http_client_factory.dart'
    if (dart.library.js_interop) 'http_client_factory_web.dart'
    if (dart.library.html) 'http_client_factory_web.dart';

class ApiClient {
  final http.Client _client;
  String? _authToken;

  /// Callback triggered when server returns HTTP 401 Unauthorized (session expired or token invalid).
  void Function()? onUnauthorized;

  ApiClient({http.Client? client}) : _client = client ?? createHttpClient();

  /// Set or clear the active session bearer token
  void setAuthToken(String? token) {
    _authToken = token;
  }

  String? get authToken => _authToken;

  Map<String, String> _buildHeaders([Map<String, String>? extra]) {
    final headers = <String, String>{
      'Accept': 'application/json',
    };
    if (_authToken != null && _authToken!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_authToken';
    }
    if (extra != null) {
      headers.addAll(extra);
    }
    return headers;
  }

  /// Check if the backend is reachable
  Future<bool> isBackendAvailable() async {
    try {
      final uri = Uri.parse(ApiConstants.health);
      final response = await _client.get(uri).timeout(const Duration(seconds: 2));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// GET request
  Future<dynamic> get(String url, {Map<String, String>? queryParams}) async {
    Uri uri = Uri.parse(url);
    if (queryParams != null && queryParams.isNotEmpty) {
      uri = uri.replace(queryParameters: queryParams);
    }

    final response = await _client.get(
      uri,
      headers: _buildHeaders(),
    ).timeout(ApiConstants.timeout);

    return _handleResponse(response);
  }

  /// POST request with optional custom timeout (overrides ApiConstants.timeout)
  Future<dynamic> post(String url, {Map<String, dynamic>? body, Duration? timeout}) async {
    final uri = Uri.parse(url);
    final response = await _client.post(
      uri,
      headers: _buildHeaders({'Content-Type': 'application/json'}),
      body: body != null ? jsonEncode(body) : null,
    ).timeout(timeout ?? ApiConstants.timeout);

    return _handleResponse(response);
  }

  /// PUT request
  Future<dynamic> put(String url, {Map<String, dynamic>? body}) async {
    final uri = Uri.parse(url);
    final response = await _client.put(
      uri,
      headers: _buildHeaders({'Content-Type': 'application/json'}),
      body: body != null ? jsonEncode(body) : null,
    ).timeout(ApiConstants.timeout);

    return _handleResponse(response);
  }

  /// PATCH request
  Future<dynamic> patch(String url, {Map<String, dynamic>? body}) async {
    final uri = Uri.parse(url);
    final response = await _client.patch(
      uri,
      headers: _buildHeaders({'Content-Type': 'application/json'}),
      body: body != null ? jsonEncode(body) : null,
    ).timeout(ApiConstants.timeout);

    return _handleResponse(response);
  }

  /// DELETE request
  Future<dynamic> delete(String url) async {
    final uri = Uri.parse(url);
    final response = await _client.delete(
      uri,
      headers: _buildHeaders(),
    ).timeout(ApiConstants.timeout);

    return _handleResponse(response);
  }

  dynamic _handleResponse(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.body.isEmpty) return null;
      return jsonDecode(utf8.decode(response.bodyBytes));
    } else if (response.statusCode == 401) {
      onUnauthorized?.call();
      throw Exception('API Error [401]: Phiên đăng nhập đã hết hạn hoặc không hợp lệ.');
    } else {
      throw Exception('API Error [${response.statusCode}]: ${response.body}');
    }
  }
}

