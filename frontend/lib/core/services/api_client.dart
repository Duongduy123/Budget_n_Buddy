import 'dart:convert';
import 'package:http/http.dart' as http;
import '../constants/api_constants.dart';

class ApiClient {
  final http.Client _client;

  ApiClient({http.Client? client}) : _client = client ?? http.Client();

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
      headers: {'Accept': 'application/json'},
    ).timeout(ApiConstants.timeout);

    return _handleResponse(response);
  }

  /// POST request
  Future<dynamic> post(String url, {Map<String, dynamic>? body}) async {
    final uri = Uri.parse(url);
    final response = await _client.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      body: body != null ? jsonEncode(body) : null,
    ).timeout(ApiConstants.timeout);

    return _handleResponse(response);
  }

  /// PUT request
  Future<dynamic> put(String url, {Map<String, dynamic>? body}) async {
    final uri = Uri.parse(url);
    final response = await _client.put(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      body: body != null ? jsonEncode(body) : null,
    ).timeout(ApiConstants.timeout);

    return _handleResponse(response);
  }

  /// DELETE request
  Future<dynamic> delete(String url) async {
    final uri = Uri.parse(url);
    final response = await _client.delete(
      uri,
      headers: {'Accept': 'application/json'},
    ).timeout(ApiConstants.timeout);

    return _handleResponse(response);
  }

  dynamic _handleResponse(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.body.isEmpty) return null;
      return jsonDecode(utf8.decode(response.bodyBytes));
    } else {
      throw Exception('API Error [${response.statusCode}]: ${response.body}');
    }
  }
}

