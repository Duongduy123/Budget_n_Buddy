import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart' as testing;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:budget_buddy/core/services/api_client.dart';
import 'package:budget_buddy/data/repos/api_auth_repo.dart';
import 'package:budget_buddy/features/auth/presentation/controllers/auth_controller.dart';

class MockHttpPersistenceClient extends http.BaseClient {
  String? lastPath;
  String? lastAuthHeader;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request.url.path == '/api/auth/csrf') {
      return http.StreamedResponse(Stream.value(
        '{"token":"test-csrf","headerName":"X-XSRF-TOKEN"}'.codeUnits), 200,
        headers: {'content-type': 'application/json'});
    }
    lastPath = request.url.path;
    lastAuthHeader = request.headers['authorization'];

    if (request.url.path.contains('/api/auth/login')) {
      final responseBody = '''{
        "token": "test-jwt-token-12345",
        "user": {
          "id": 1,
          "name": "Test User",
          "email": "test@budgetbuddy.vn",
          "currency": "VND",
          "notificationsEnabled": true,
          "budgetAlertsEnabled": true
        }
      }''';
      return http.StreamedResponse(
        Stream.value(responseBody.codeUnits),
        200,
        headers: {'content-type': 'application/json'},
      );
    }

    if (request.url.path.contains('/api/auth/me')) {
      if (lastAuthHeader == 'Bearer test-jwt-token-12345') {
        final responseBody = '''{
          "id": 1,
          "name": "Test User",
          "email": "test@budgetbuddy.vn",
          "currency": "VND",
          "notificationsEnabled": true,
          "budgetAlertsEnabled": true
        }''';
        return http.StreamedResponse(
          Stream.value(responseBody.codeUnits),
          200,
          headers: {'content-type': 'application/json'},
        );
      } else {
        return http.StreamedResponse(
          Stream.value('Unauthorized'.codeUnits),
          401,
        );
      }
    }

    if (request.url.path.contains('/api/auth/logout')) {
      return http.StreamedResponse(
        Stream.value(''.codeUnits),
        204,
      );
    }

    return http.StreamedResponse(
      Stream.value('Not Found'.codeUnits),
      404,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('cookie-only restored account sends authenticated server logout', () async {
    SharedPreferences.setMockInitialValues({});
    final paths = <String>[];
    final client = ApiClient(client: testing.MockClient((request) async {
      paths.add(request.url.path);
      if (request.url.path == '/api/auth/csrf') {
        return http.Response('{"token":"cookie-csrf"}', 200);
      }
      if (request.url.path == '/api/auth/me') {
        return http.Response('{"id":9,"name":"Cookie user","email":"cookie@example.test"}', 200);
      }
      expect(request.url.path, '/api/auth/logout');
      expect(request.headers['X-XSRF-TOKEN'], 'cookie-csrf');
      return http.Response('', 204);
    }));
    final repo = ApiAuthRepo(client: client);
    expect((await repo.getCurrentUser())?.id, 9);
    expect(client.authToken, isNull);
    await repo.logout();
    expect(paths, ['/api/auth/me', '/api/auth/csrf', '/api/auth/logout']);
  });

  test('stale session check cannot clear a newer login or its persisted token', () async {
    SharedPreferences.setMockInitialValues({'budgetbuddy_auth_token': 'A-token'});
    final oldResponse = Completer<http.Response>();
    final oldRequested = Completer<void>();
    final client = ApiClient(client: testing.MockClient((request) async {
      if (request.url.path == '/api/auth/me') {
        oldRequested.complete();
        return oldResponse.future;
      }
      if (request.url.path == '/api/auth/csrf') return http.Response('{"token":"login-csrf"}', 200);
      return http.Response(jsonEncode({'token': 'B-token', 'user': {
        'id': 2, 'name': 'B', 'email': 'b@example.test',
      }}), 200);
    }));
    final controller = AuthController(ApiAuthRepo(client: client));
    final oldCheck = controller.checkAuth();
    await oldRequested.future;
    expect(await controller.login('b@example.test', 'password123'), isTrue);
    oldResponse.complete(http.Response('Unauthorized', 401));
    expect(await oldCheck, isFalse);
    expect(controller.isAuthenticated, isTrue);
    expect(controller.user?.id, 2);
    expect(client.authToken, 'B-token');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('budgetbuddy_auth_token'), 'B-token');
    controller.dispose();
  });

  group('Auth Session Persistence (F5 Refresh)', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('Login saves auth_token into SharedPreferences', () async {
      final mockHttp = MockHttpPersistenceClient();
      final client = ApiClient(client: mockHttp);
      final repo = ApiAuthRepo(client: client);

      final user = await repo.login('test@budgetbuddy.vn', 'password123');
      expect(user, isNotNull);
      expect(user!.name, 'Test User');
      expect(client.authToken, 'test-jwt-token-12345');

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('budgetbuddy_auth_token'), 'test-jwt-token-12345');
    });

    test('Simulating F5 Refresh: New ApiAuthRepo without token in RAM restores token from SharedPreferences and fetches /me', () async {
      // 1. Pre-populate SharedPreferences with existing token (as if saved prior to F5)
      SharedPreferences.setMockInitialValues({
        'budgetbuddy_auth_token': 'test-jwt-token-12345',
      });

      // 2. Initialize fresh client (RAM is clean, authToken is null)
      final mockHttp = MockHttpPersistenceClient();
      final client = ApiClient(client: mockHttp);
      expect(client.authToken, isNull);

      final repo = ApiAuthRepo(client: client);

      // 3. Call getCurrentUser() as checkAuth() would do on page reload
      final restoredUser = await repo.getCurrentUser();

      expect(restoredUser, isNotNull);
      expect(restoredUser!.name, 'Test User');
      expect(client.authToken, 'test-jwt-token-12345');
      expect(mockHttp.lastAuthHeader, 'Bearer test-jwt-token-12345');
    });

    test('Logout clears auth_token from SharedPreferences and ApiClient', () async {
      SharedPreferences.setMockInitialValues({
        'budgetbuddy_auth_token': 'test-jwt-token-12345',
      });

      final mockHttp = MockHttpPersistenceClient();
      final client = ApiClient(client: mockHttp);
      client.setAuthToken('test-jwt-token-12345');

      final repo = ApiAuthRepo(client: client);
      await repo.logout();

      expect(client.authToken, isNull);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('budgetbuddy_auth_token'), isNull);
    });
  });
}

