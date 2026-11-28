import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:budget_buddy/core/services/api_client.dart';
import 'package:budget_buddy/data/repos/api_auth_repo.dart';

class MockHttpPersistenceClient extends http.BaseClient {
  String? lastPath;
  String? lastAuthHeader;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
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

