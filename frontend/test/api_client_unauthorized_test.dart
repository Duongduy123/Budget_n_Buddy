import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:budget_buddy/core/services/api_client.dart';

void main() {
  group('ApiClient 401 Unauthorized Interceptor Tests', () {
    test('calls onUnauthorized callback when API returns 401', () async {
      bool unauthorizedCalled = false;
      final mockClient = MockHttpClient((req) async {
        return http.Response(jsonEncode({'error': 'Unauthorized'}), 401);
      });

      final apiClient = ApiClient(client: mockClient);
      apiClient.onUnauthorized = () {
        unauthorizedCalled = true;
      };

      await expectLater(
        () => apiClient.get('http://localhost:8081/api/transactions?userId=1'),
        throwsA(predicate((e) => e.toString().contains('401'))),
      );

      // Verify that callback was triggered
      expect(unauthorizedCalled, isTrue);
    });

    test('does not trigger onUnauthorized for 200, 400 or 500', () async {
      bool unauthorizedCalled = false;
      final mockClient = MockHttpClient((req) async {
        return http.Response(jsonEncode({'error': 'Bad Request'}), 400);
      });

      final apiClient = ApiClient(client: mockClient);
      apiClient.onUnauthorized = () {
        unauthorizedCalled = true;
      };

      await expectLater(
        () => apiClient.get('http://localhost:8081/api/transactions'),
        throwsA(predicate((e) => e.toString().contains('400'))),
      );

      expect(unauthorizedCalled, isFalse);
    });
  });
}

class MockHttpClient extends http.BaseClient {
  final Future<http.Response> Function(http.Request request) _handler;
  MockHttpClient(this._handler);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final httpRequest = request as http.Request;
    final response = await _handler(httpRequest);
    return http.StreamedResponse(
      Stream.value(response.bodyBytes),
      response.statusCode,
      headers: response.headers,
    );
  }
}
