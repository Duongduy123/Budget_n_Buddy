// Permanent secure-boundary contract tests; all tokens are fictional.
import 'package:budget_buddy/core/services/api_client.dart';
import 'package:budget_buddy/data/local/auth_token_store.dart';
import 'package:budget_buddy/data/repos/api_auth_repo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class _Http extends http.BaseClient {
  String? lastAuth;
  int meCalls = 0;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest r) async {
    lastAuth = r.headers['authorization'];
    http.StreamedResponse ok(String b) => http.StreamedResponse(
      Stream.value(b.codeUnits),
      200,
      headers: {'content-type': 'application/json'},
    );
    const user =
        '{"id":1,"name":"T","email":"t@x","currency":"VND","notificationsEnabled":true,"budgetAlertsEnabled":true}';
    if (r.url.path.contains('/auth/login')) {
      return ok('{"token":"tok-1","user":$user}');
    }
    if (r.url.path.contains('/auth/me')) {
      meCalls++;
      return lastAuth == 'Bearer tok-1'
          ? ok(user)
          : http.StreamedResponse(Stream.value('no'.codeUnits), 401);
    }
    return http.StreamedResponse(Stream.value(''.codeUnits), 204);
  }
}

class _Store implements AuthTokenStore {
  String? value;
  bool failRead = false, failWrite = false, failDelete = false;
  int deletes = 0, purges = 0;
  @override
  Future<String?> read() async {
    if (failRead) throw const AuthTokenStoreException('read', 'x');
    return value;
  }

  @override
  Future<void> write(String t) async {
    if (failWrite) throw const AuthTokenStoreException('write', 'x');
    value = t;
  }

  @override
  Future<void> delete() async {
    deletes++;
    if (failDelete) throw const AuthTokenStoreException('delete', 'x');
    value = null;
  }

  @override
  Future<void> purgeLegacy() async {
    purges++;
    final p = await SharedPreferences.getInstance();
    await p.remove('budgetbuddy_auth_token');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'login persists only in the secure store, never in SharedPreferences',
    () async {
      final s = _Store();
      final repo = ApiAuthRepo(
        client: ApiClient(client: _Http()),
        tokenStore: s,
      );
      await repo.login('a', 'b');
      expect(s.value, 'tok-1');
      final p = await SharedPreferences.getInstance();
      expect(
        p.getKeys().where((k) => p.get(k).toString().contains('tok-1')),
        isEmpty,
      );
    },
  );

  test('restore reads secure store and fetches /me with the Bearer', () async {
    final s = _Store()..value = 'tok-1';
    final h = _Http();
    final c = ApiClient(client: h);
    final u = await ApiAuthRepo(client: c, tokenStore: s).getCurrentUser();
    expect(u, isNotNull);
    expect(c.authToken, 'tok-1');
  });

  test('legacy plaintext token is purged and never used', () async {
    SharedPreferences.setMockInitialValues({'budgetbuddy_auth_token': 'tok-1'});
    final s = _Store();
    final c = ApiClient(client: _Http());
    final u = await ApiAuthRepo(client: c, tokenStore: s).getCurrentUser();
    expect(u, isNull);
    expect(c.authToken, isNull);
    final p = await SharedPreferences.getInstance();
    expect(p.containsKey('budgetbuddy_auth_token'), isFalse);
  });

  test(
    'write failure: session works in memory, no plaintext fallback',
    () async {
      final s = _Store()..failWrite = true;
      final c = ApiClient(client: _Http());
      final repo = ApiAuthRepo(client: c, tokenStore: s);
      final u = await repo.login('a', 'b');
      expect(u, isNotNull);
      expect(c.authToken, 'tok-1');
      expect(repo.tokenPersistenceFailed, isTrue);
      final p = await SharedPreferences.getInstance();
      expect(p.getKeys(), isEmpty);
    },
  );

  test('read failure behaves as signed out and clears nothing', () async {
    final s = _Store()
      ..value = 'tok-1'
      ..failRead = true;
    final u = await ApiAuthRepo(
      client: ApiClient(client: _Http()),
      tokenStore: s,
    ).getCurrentUser();
    expect(u, isNull);
    expect(s.value, 'tok-1');
    expect(s.deletes, 0);
  });

  test(
    '401 on restore clears the stored token; a bad token never survives',
    () async {
      final s = _Store()..value = 'stale';
      final u = await ApiAuthRepo(
        client: ApiClient(client: _Http()),
        tokenStore: s,
      ).getCurrentUser();
      expect(u, isNull);
      expect(s.value, isNull);
    },
  );

  test(
    'logout removes the token (and retries once when removal fails)',
    () async {
      final s = _Store()..value = 'tok-1';
      final c = ApiClient(client: _Http())..setAuthToken('tok-1');
      await ApiAuthRepo(client: c, tokenStore: s).logout();
      expect(c.authToken, isNull);
      expect(s.value, isNull);

      final f = _Store()
        ..value = 'tok-1'
        ..failDelete = true;
      final c2 = ApiClient(client: _Http())..setAuthToken('tok-1');
      await ApiAuthRepo(client: c2, tokenStore: f).logout();
      expect(c2.authToken, isNull);
      expect(f.deletes, 2);
    },
  );

  test('Web store persists nothing and removes the legacy copy', () async {
    SharedPreferences.setMockInitialValues({'budgetbuddy_auth_token': 'old'});
    const w = WebAuthTokenStore();
    await w.write('tok-1');
    expect(await w.read(), isNull);
    await w.purgeLegacy();
    final p = await SharedPreferences.getInstance();
    expect(p.getKeys(), isEmpty);
  });

  test('default native store without a keystore (VM): fails explicitly, no plaintext', () async {
    final repo = ApiAuthRepo(client: ApiClient(client: _Http()));
    final u = await repo.login('a', 'b');
    expect(u, isNotNull);
    expect(repo.tokenPersistenceFailed, isTrue);
    final p = await SharedPreferences.getInstance();
    expect(p.getKeys(), isEmpty);
  });
}
