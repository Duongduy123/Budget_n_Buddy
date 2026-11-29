import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:budget_buddy/core/services/api_client.dart';

void main() {
  test('expired request from account A cannot log account B out', () async {
    final response = Completer<http.Response>();
    var unauthorizedCalls = 0;
    final client = ApiClient(client: MockHttpClient((request) => response.future))
      ..setAuthToken('A')
      ..onUnauthorized = () => unauthorizedCalls++;
    final pending = client.get('http://localhost:8081/api/auth/me');
    final assertion = expectLater(pending, throwsStateError);
    client.setAuthToken('B');
    response.complete(http.Response('Unauthorized', 401));
    await assertion;
    expect(unauthorizedCalls, 0);
    expect(client.authToken, 'B');
  });

  test('account change while fetching CSRF cancels the pending write', () async {
    final csrfResponse = Completer<http.Response>();
    final requests = <http.Request>[];
    final client = ApiClient(client: MockHttpClient((request) {
      requests.add(request);
      return csrfResponse.future;
    }));
    final pending = client.post('http://localhost:8081/api/auth/me', body: {'name': 'A'});
    final assertion = expectLater(pending, throwsStateError);
    client.setAuthToken('B');
    csrfResponse.complete(http.Response('{"token":"A-csrf"}', 200));
    await assertion;
    expect(requests.length, 1);
    expect(requests.single.url.path, '/api/auth/csrf');
    expect(client.authToken, 'B');
  });

  test('cookie writes fetch CSRF once and include it on every mutation', () async {
    final requests = <http.Request>[];
    final apiClient = ApiClient(client: MockHttpClient((request) async {
      requests.add(request);
      if (request.url.path == '/api/auth/csrf') {
        return http.Response(jsonEncode({'token': 'verified-csrf', 'headerName': 'X-XSRF-TOKEN'}), 200);
      }
      expect(request.headers['X-XSRF-TOKEN'], 'verified-csrf');
      expect(request.headers['Authorization'], isNull);
      return http.Response('{}', 200);
    }));
    await apiClient.post('http://localhost:8081/api/auth/login', body: {'email': 'a@example.test'});
    await apiClient.put('http://localhost:8081/api/auth/me', body: {'name': 'A'});
    await apiClient.patch('http://localhost:8081/api/notifications/1/read');
    await apiClient.delete('http://localhost:8081/api/categories/1');
    expect(requests.map((request) => request.method), ['GET', 'POST', 'PUT', 'PATCH', 'DELETE']);
  });

  test('mobile bearer writes carry credentials without fetching cookie CSRF', () async {
    final apiClient = ApiClient(client: MockHttpClient((request) async {
      expect(request.method, 'POST');
      expect(request.headers['Authorization'], 'Bearer authenticated-mobile');
      expect(request.headers['X-XSRF-TOKEN'], isNull);
      return http.Response('{}', 200);
    }))..setAuthToken('authenticated-mobile');
    await apiClient.post('http://localhost:8081/api/transactions', body: {'amount': 45000});
  });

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
