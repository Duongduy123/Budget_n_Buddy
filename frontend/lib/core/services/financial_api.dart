import 'api_client.dart';

/// The [ApiClient] seen through the strict financial response boundary: every
/// parsed response (get/post/put/patch) is decoded with exact numeric tokens,
/// 204 is the only absence, and an empty or non-JSON 2xx is an explicit data
/// error. `delete` is unchanged (its body is not parsed). Requests, credentials,
/// CSRF, redirects and one-send behavior are exactly those of [ApiClient].
class FinancialApi {
  final ApiClient _client;
  FinancialApi(this._client);

  Future<dynamic> get(String url, {Map<String, String>? queryParams}) =>
      _client.get(url, queryParams: queryParams, financial: true);

  Future<dynamic> post(String url, {Map<String, dynamic>? body}) =>
      _client.post(url, body: body, financial: true);

  Future<dynamic> put(String url, {Map<String, dynamic>? body}) =>
      _client.put(url, body: body, financial: true);

  Future<dynamic> patch(String url, {Map<String, dynamic>? body}) =>
      _client.patch(url, body: body, financial: true);

  Future<dynamic> delete(String url) => _client.delete(url);
}
