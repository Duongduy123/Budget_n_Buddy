// Live authentication probe: the real non-web Dart ApiClient + ApiAuthRepo
// against an explicitly authorised Java backend runtime.
//
// SKIPPED unless API_BASE_URL is defined, so it is inert in normal runs:
//   flutter test test/live/live_auth_probe_test.dart \
//     --dart-define=API_BASE_URL=http://127.0.0.1:53784/api
//
// Disposable account only. Passwords, tokens, cookies and response bodies are
// never printed; only scenario names, status codes and request counts are.
import 'dart:math';

import 'package:budget_buddy/core/constants/api_constants.dart';
import 'package:budget_buddy/core/services/api_client.dart';
import 'package:budget_buddy/data/repos/api_auth_repo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const _base = String.fromEnvironment('API_BASE_URL');

/// Counts requests per "METHOD path" without recording any header or body.
class _Counting extends http.BaseClient {
  final http.Client _inner = http.Client();
  final counts = <String, int>{};
  final statuses = <String, List<int>>{};

  int count(String method, String path) => counts['$method $path'] ?? 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final key = '${request.method} ${request.url.path}';
    counts[key] = (counts[key] ?? 0) + 1;
    final res = await _inner.send(request);
    (statuses[key] ??= []).add(res.statusCode);
    return res;
  }
}

/// Replaces the CSRF header on the next matching POST with a stale value, so
/// the REAL backend produces the rejection. Fault injection on the client
/// side only; backend configuration is untouched.
class _StaleCsrf extends http.BaseClient {
  final http.Client _inner = http.Client();
  bool armed = false;
  int loginPosts = 0;
  int csrfFetches = 0;
  int? firstStatus;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final p = request.url.path;
    if (request.method == 'GET' && p.endsWith('/auth/csrf')) csrfFetches++;
    final isLogin = request.method == 'POST' && p.endsWith('/auth/login');
    if (isLogin) {
      loginPosts++;
      if (armed) request.headers['X-XSRF-TOKEN'] = 'stale-token-value';
    }
    final res = await _inner.send(request);
    if (isLogin && armed) {
      firstStatus = res.statusCode;
      armed = false;
    }
    return res;
  }
}

String _rand(int n) {
  const chars = 'abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  final r = Random.secure();
  return List.generate(n, (_) => chars[r.nextInt(chars.length)]).join();
}

void main() {
  final live = _base.isNotEmpty;

  group('LIVE actual Dart ApiClient vs Java backend', () {
    late _Counting http_;
    late ApiClient api;
    late ApiAuthRepo repo;
    late String email;
    late String password;
    final report = <String>[];

    void note(String s) {
      report.add(s);
      // ignore: avoid_print
      print('[live] $s');
    }

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      http_ = _Counting();
      api = ApiClient(client: http_, manageSession: true);
      repo = ApiAuthRepo(client: api);
    });

    setUpAll(() {
      email =
          'fe-sec-02-${DateTime.now().millisecondsSinceEpoch}@example.invalid';
      password = 'Aa1-${_rand(20)}';
    });

    test('health and configured base URL', () async {
      expect(ApiConstants.baseUrl, _base.replaceAll(RegExp(r'/+$'), ''));
      expect(await api.isBackendAvailable(), isTrue);
      note('health ok');
    });

    test('register -> Bearer GET -> Bearer write -> financial write once -> logout', () async {
      // Registration: CSRF bootstrap + SESSION cookie handled internally.
      final user = await repo.register('FE SEC 02', email, password);
      expect(user, isNotNull);
      expect(api.authToken, isNotNull);
      expect(http_.count('GET', '/api/auth/csrf'), 1);
      expect(http_.count('POST', '/api/auth/register'), 1);
      note('register ok; csrf fetches=1 register posts=1');

      // Authenticated Bearer GET: a real request (getCurrentUser() would
      // return the cached user without calling the server).
      final meBefore = http_.count('GET', '/api/auth/me');
      final me = await api.get(ApiConstants.authMe);
      expect(me, isA<Map>());
      expect(me['id'], isNotNull);
      expect(http_.count('GET', '/api/auth/me'), meBefore + 1);
      note('bearer GET /auth/me ok (real request)');

      // Representative Bearer write: no extra CSRF bootstrap.
      final csrfBefore = http_.count('GET', '/api/auth/csrf');
      await repo.updateProfile(user!);
      expect(http_.count('GET', '/api/auth/csrf'), csrfBefore);
      note('bearer PUT profile ok; no extra csrf fetch');

      // Financial write with an invalid payload: rejected, sent exactly once,
      // never replayed, no CSRF bootstrap, nothing created.
      final txPath = Uri.parse(ApiConstants.transactions).path;
      Object? err;
      try {
        await api.post(ApiConstants.transactions, body: <String, dynamic>{});
      } catch (e) {
        err = e;
      }
      expect(err, isNotNull);
      expect(http_.count('POST', txPath), 1);
      expect(http_.count('GET', '/api/auth/csrf'), csrfBefore);
      note(
        'financial POST rejected once, status=${http_.statuses['POST $txPath']}',
      );

      // Logout, then credential clearing.
      final oldToken = api.authToken!;
      await repo.logout();
      expect(api.authToken, isNull);
      note('logout done; local credentials cleared');

      // Previously issued credential after logout (observed, not asserted:
      // revocation semantics are "as implemented" in the contract).
      final probe = ApiClient(client: http_, manageSession: true)
        ..setAuthToken(oldToken);
      try {
        await probe.get(ApiConstants.authMe);
        note('old bearer after logout: ACCEPTED (observation)');
      } catch (_) {
        note('old bearer after logout: REJECTED (observation)');
      }
    });

    test(
      'fresh login after logout; 401 callback; forbidden not replayed',
      () async {
        final user = await repo.login(email, password);
        expect(user, isNotNull);
        expect(http_.count('POST', '/api/auth/login'), 1);
        note('fresh login ok');

        // Unauthorized: invalid Bearer must surface 401 and fire the callback.
        var unauthorized = 0;
        final bad = ApiClient(client: http_, manageSession: true);
        bad.onUnauthorized = () {
          unauthorized++;
        };
        bad.setAuthToken('not-a-valid-token');
        await expectLater(bad.get(ApiConstants.authMe), throwsException);
        expect(unauthorized, 1);
        note('invalid bearer -> 401 handled once');

        // Bearer write with an invalid token: surfaces an error, sent once.
        final txPath = Uri.parse(ApiConstants.transactions).path;
        final before = http_.count('POST', txPath);
        await expectLater(
          bad.post(ApiConstants.transactions, body: <String, dynamic>{}),
          throwsException,
        );
        expect(http_.count('POST', txPath), before + 1);
        note('bearer write with invalid token sent once, not replayed');

        await repo.logout();
      },
    );

    test(
      'stale CSRF: real 403 surfaced once, state cleared, next attempt works',
      () async {
        final stale = _StaleCsrf();
        final c = ApiClient(client: stale, manageSession: true);
        final r = ApiAuthRepo(client: c);
        stale.armed = true;
        Object? err;
        try {
          await r.login(email, password);
        } catch (e) {
          err = e;
        }
        expect(err, isNotNull);
        expect(stale.firstStatus, 403);
        expect(stale.loginPosts, 1); // not replayed
        final shape = err.toString().replaceAll(RegExp(r'\s+'), ' ');
        note('stale csrf -> ${shape.substring(0, shape.length.clamp(0, 110))}');
        final fetches = stale.csrfFetches;
        final u = await r.login(email, password); // user-initiated retry
        expect(u, isNotNull);
        expect(stale.csrfFetches, fetches + 1); // re-bootstrapped
        expect(stale.loginPosts, 2);
        note('next attempt re-bootstrapped and succeeded');
        await r.logout();
      },
    );

    tearDownAll(() {
      // ignore: avoid_print
      print('[live] summary lines=${report.length}');
    });
  }, skip: live ? false : 'API_BASE_URL not defined (live runtime required)');
}
