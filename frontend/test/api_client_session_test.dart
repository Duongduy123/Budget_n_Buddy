import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:budget_buddy/core/services/api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart' as http_testing;

class _Req {
  final String method;
  final String path;
  final bool bearer;
  final String? cookie;
  final String? xsrf;
  _Req(this.method, this.path, this.bearer, this.cookie, this.xsrf);
}

/// Contract-shaped local stub (NOT the Java backend): session cookie, CSRF on
/// unauthenticated writes, Bearer-exempt writes, session rotation on login.
/// A CSRF rejection is deliberately a bare 403, like Spring's default.
class _Stub {
  late HttpServer server;
  final sessions = <String, String>{}; // sessionId -> csrf token
  final bearers = <String>{};
  int csrfFetches = 0;
  final log = <_Req>[];
  Completer<void>? holdCsrf; // delays the /auth/csrf response
  String setCookieOverride = '';
  bool lockedLogin = false; // login answers a business 403
  String? redirectTo; // /api/redir answers a redirect to this absolute URL
  int redirectCode = 302;
  String? csrfRedirectTo; // /auth/csrf answers a redirect
  int csrfRedirectCode = 302;
  String csrfMode = 'ok'; // 'ok' | 'empty' (200 {}) | 'fail' (500)
  int _n = 0;

  String get base => 'http://127.0.0.1:${server.port}/api';

  int count(String method, String path) =>
      log.where((r) => r.method == method && r.path == path).length;

  Future<void> start() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      await utf8.decoder.bind(req).join();
      String? sid;
      final cookie = req.headers.value(HttpHeaders.cookieHeader);
      for (final part in (cookie ?? '').split('; ')) {
        if (part.startsWith('SESSION=')) sid = part.substring(8);
      }
      final auth = req.headers.value('authorization');
      final bearerOk = auth != null && bearers.contains(auth.substring(7));
      log.add(
        _Req(
          req.method,
          req.uri.path,
          auth != null,
          cookie,
          req.headers.value('x-xsrf-token'),
        ),
      );
      void send(int code, Object? json) {
        req.response.statusCode = code;
        req.response.headers.contentType = ContentType.json;
        if (json != null) req.response.write(jsonEncode(json));
        req.response.close();
      }

      final path = req.uri.path;
      if (path == '/api/auth/csrf') {
        csrfFetches++;
        final gate = holdCsrf;
        if (gate != null) await gate.future;
        if (csrfRedirectTo != null) {
          req.response.statusCode = csrfRedirectCode;
          req.response.headers.add('location', csrfRedirectTo!);
          req.response.headers.add(
            'set-cookie',
            'SESSION=redirect-resp; Path=/',
          );
          return req.response.close();
        }
        if (csrfMode != 'ok') {
          req.response.headers.add(
            'set-cookie',
            'SESSION=rejected-resp; Path=/',
          );
          return send(
            csrfMode == 'fail' ? 500 : 200,
            csrfMode == 'fail' ? null : {},
          );
        }
        sid ??= 's${++_n}';
        final token = 'csrf-${sessions.length}-$csrfFetches';
        sessions[sid] = token;
        req.response.headers.add(
          'set-cookie',
          setCookieOverride.isNotEmpty
              ? setCookieOverride.replaceAll('{sid}', sid)
              : 'SESSION=$sid; Path=/; HttpOnly; SameSite=Lax',
        );
        return send(200, {'token': token, 'headerName': 'X-XSRF-TOKEN'});
      }
      final write = req.method != 'GET';
      final isAuthWrite =
          path == '/api/auth/register' || path == '/api/auth/login';
      // Login/register ignore any Bearer for CSRF purposes (bootstrap).
      if (write && (isAuthWrite || !bearerOk)) {
        final ok =
            sid != null &&
            sessions[sid] != null &&
            req.headers.value('x-xsrf-token') == sessions[sid];
        if (!ok) return send(403, null);
      }
      if (isAuthWrite) {
        if (path == '/api/auth/login' && lockedLogin) {
          return send(403, {'code': 'ACCOUNT_LOCKED', 'message': 'locked'});
        }
        final newSid = 's${++_n}';
        sessions[newSid] = 'csrf-rotated-$newSid';
        final tok = 'bearer-$newSid';
        bearers.add(tok);
        req.response.headers.add(
          'set-cookie',
          'SESSION=$newSid; Path=/; HttpOnly',
        );
        return send(200, {
          'token': tok,
          'user': {'id': 1},
        });
      }
      if (path == '/api/auth/me') {
        return bearerOk ? send(200, {'id': 1}) : send(401, {'message': 'no'});
      }
      if (path == '/api/auth/logout') {
        bearers.remove(auth?.substring(7));
        return send(204, null);
      }
      if (path == '/api/transactions' && write) {
        // Financial mutation: Bearer auth, business-level 403.
        return bearerOk ? send(403, {'code': 'NOT_ALLOWED'}) : send(401, null);
      }
      if (path == '/api/things' && write) {
        return bearerOk ? send(200, {'ok': true}) : send(401, null);
      }
      if (path == '/api/redir' && redirectTo != null) {
        req.response.statusCode = redirectCode;
        req.response.headers.add('location', redirectTo!);
        return req.response.close();
      }
      send(404, null);
    });
  }

  Future<void> stop() => server.close(force: true);
}

void main() {
  late _Stub stub;
  late ApiClient api;

  ApiClient make({bool? manualCookies}) => ApiClient(
    client: http.Client(),
    manageSession: true,
    manualCookies: manualCookies,
    csrfUrl: '${stub.base}/auth/csrf',
  );

  setUp(() async {
    stub = _Stub();
    await stub.start();
    api = make();
  });
  tearDown(() => stub.stop());

  Future<dynamic> register() => api.post(
    '${stub.base}/auth/register',
    body: {'email': 'probe@example.invalid', 'password': 'x'},
  );

  Future<void> swallow(Future<dynamic> f) => f.then((_) {}, onError: (_) {});

  group('production wiring policy', () {
    test('default ApiClient() (all app wiring) enables session support', () {
      final c = ApiClient();
      expect(c.csrfEnabled, isTrue);
      expect(c.manualCookies, isTrue); // native test host: kIsWeb == false
    });
    test('injected client keeps legacy behaviour unless enabled', () {
      expect(ApiClient(client: http.Client()).csrfEnabled, isFalse);
      expect(
        ApiClient(client: http.Client(), manageSession: true).csrfEnabled,
        isTrue,
      );
    });
    test('web mode: CSRF header yes, manual Cookie header never', () async {
      final web = make(manualCookies: false);
      // The stub needs the browser-managed cookie, so this is rejected (403).
      await expectLater(
        () => web.post('${stub.base}/auth/login', body: {}),
        throwsException,
      );
      final login = stub.log.last;
      expect(login.xsrf, isNotNull);
      expect(login.cookie, isNull);
    });
  });

  group('real HTTP happy path', () {
    test('register then Bearer GET/POST; Bearer write needs no CSRF', () async {
      final r = await register();
      api.setAuthToken(r['token'] as String);
      expect((await api.get('${stub.base}/auth/me'))['id'], 1);
      final before = stub.csrfFetches;
      expect((await api.post('${stub.base}/things', body: {}))['ok'], true);
      expect(stub.csrfFetches, before);
    });

    test('logout clears credentials; login re-bootstraps fresh CSRF', () async {
      final r = await register();
      api.setAuthToken(r['token'] as String);
      await api.post('${stub.base}/auth/logout');
      api.setAuthToken(null);
      final before = stub.csrfFetches;
      final l = await api.post(
        '${stub.base}/auth/login',
        body: {'email': 'probe@example.invalid', 'password': 'x'},
      );
      expect(stub.csrfFetches, before + 1);
      api.setAuthToken(l['token'] as String);
      expect((await api.get('${stub.base}/auth/me'))['id'], 1);
    });

    test('login with a stale Bearer present sends no Bearer', () async {
      api.setAuthToken('stale-token');
      final l = await api.post('${stub.base}/auth/login', body: {});
      expect(l['token'], isNotNull);
      final login = stub.log.lastWhere((r) => r.path == '/api/auth/login');
      expect(login.bearer, isFalse);
      expect(login.xsrf, isNotNull);
    });
  });

  group('retry safety (no automatic replay)', () {
    test('stale CSRF: error once, state cleared, next attempt works', () async {
      await swallow(api.post('${stub.base}/unknown', body: {}));
      expect(stub.csrfFetches, 1); // token cached by an unauthenticated write
      stub.sessions.updateAll((k, v) => 'server-rotated'); // token now stale
      await expectLater(
        () => api.post('${stub.base}/auth/login', body: {}),
        throwsA(predicate((e) => e.toString().contains('403'))),
      );
      expect(stub.count('POST', '/api/auth/login'), 1); // NOT replayed
      // Next user-initiated attempt re-bootstraps and succeeds.
      final r = await api.post('${stub.base}/auth/login', body: {});
      expect(r['token'], isNotNull);
      expect(stub.csrfFetches, 2);
      expect(stub.count('POST', '/api/auth/login'), 2);
    });

    test('business 403 on login surfaces once and is not replayed', () async {
      stub.lockedLogin = true;
      await expectLater(
        () => api.post('${stub.base}/auth/login', body: {}),
        throwsA(predicate((e) => e.toString().contains('ACCOUNT_LOCKED'))),
      );
      expect(stub.count('POST', '/api/auth/login'), 1);
    });

    test(
      'Bearer financial mutation 403 is not replayed or bootstrapped',
      () async {
        final r = await register();
        api.setAuthToken(r['token'] as String);
        final fetches = stub.csrfFetches;
        await expectLater(
          () => api.post('${stub.base}/transactions', body: {'amount': 1}),
          throwsA(predicate((e) => e.toString().contains('403'))),
        );
        expect(stub.count('POST', '/api/transactions'), 1);
        expect(stub.csrfFetches, fetches);
        // credentials untouched by a Bearer 403
        expect((await api.get('${stub.base}/auth/me'))['id'], 1);
      },
    );

    test('unauthenticated non-auth write 403 is not replayed', () async {
      await swallow(api.post('${stub.base}/transactions', body: {}));
      expect(stub.count('POST', '/api/transactions'), 1);
    });
  });

  group('authentication generations', () {
    test('delayed CSRF response from an old generation is discarded', () async {
      stub.holdCsrf = Completer<void>();
      final settled = expectLater(
        api.post('${stub.base}/auth/login', body: {}),
        throwsA(isA<StateError>()),
      );
      await Future<void>.delayed(const Duration(milliseconds: 100));
      api.setAuthToken('account-b'); // generation changes mid-flight
      stub.holdCsrf!.complete();
      await settled;
      stub.holdCsrf = null;
      // Nothing from the old response leaked into the new generation.
      await swallow(api.get('${stub.base}/auth/me'));
      expect(stub.log.last.cookie, isNull);
      expect(stub.count('POST', '/api/auth/login'), 0);
    });

    test('delayed Bearer response after account change is dropped', () async {
      final r = await register();
      api.setAuthToken(r['token'] as String);
      var unauthorized = 0;
      api.onUnauthorized = () => unauthorized++;
      final inFlight = api.get('${stub.base}/auth/me');
      final settled = expectLater(inFlight, throwsA(isA<StateError>()));
      api.setAuthToken(null); // logout while the request is in flight
      await settled;
      expect(unauthorized, 0);
    });

    test('concurrent bootstraps share one CSRF fetch and one token', () async {
      stub.holdCsrf = Completer<void>();
      final both = Future.wait([
        api.post('${stub.base}/auth/login', body: {}),
        api.post('${stub.base}/auth/register', body: {}),
      ]);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      stub.holdCsrf!.complete();
      final results = await both;
      expect(results.every((r) => r['token'] != null), isTrue);
      expect(stub.csrfFetches, 1);
      final a = stub.log.where(
        (r) => r.path.startsWith('/api/auth/') && r.method == 'POST',
      );
      expect(a.map((r) => r.xsrf).toSet().length, 1); // same token on both
    });

    test('logout drops the cookie jar', () async {
      final r = await register();
      api.setAuthToken(r['token'] as String);
      api.setAuthToken(null);
      await swallow(api.get('${stub.base}/auth/me'));
      expect(stub.log.last.cookie, isNull);
    });

    test('cookies are never sent to another origin', () async {
      await register(); // jar now holds SESSION for the API origin
      final other = _Stub();
      await other.start();
      addTearDown(other.stop);
      await swallow(api.get('${other.base}/auth/me'));
      // Stronger than before: the request is rejected, nothing reaches it.
      expect(other.log, isEmpty);
      // ...but the cookie is still sent to the API origin.
      await swallow(api.get('${stub.base}/auth/me'));
      expect(stub.log.last.cookie, contains('SESSION='));
    });
  });

  group('origin confinement (FE-SEC-03 / R-01)', () {
    test(
      'off-origin POST: no API cookie, no CSRF header, no bootstrap',
      () async {
        final other = _Stub();
        await other.start();
        addTearDown(other.stop);
        // Fresh client: an unauthenticated write would normally bootstrap CSRF.
        await expectLater(
          api.post('${other.base}/receive', body: {'x': 1}),
          throwsA(predicate((e) => e.toString().contains('[origin]'))),
        );
        expect(other.log, isEmpty); // nothing sent to the foreign origin
        expect(stub.log, isEmpty); // and no CSRF fetch against the API origin
        expect(stub.csrfFetches, 0);
      },
    );

    test('off-origin POST with an established session leaks nothing', () async {
      await register(); // jar + (after rotation) token state exist
      final other = _Stub();
      await other.start();
      addTearDown(other.stop);
      final apiRequests = stub.log.length;
      for (final m in <Future<dynamic> Function()>[
        () => api.post('${other.base}/receive', body: {}),
        () => api.put('${other.base}/receive', body: {}),
        () => api.patch('${other.base}/receive', body: {}),
        () => api.delete('${other.base}/receive'),
      ]) {
        await expectLater(
          m(),
          throwsA(predicate((e) => e.toString().contains('[origin]'))),
        );
      }
      expect(other.log, isEmpty);
      expect(stub.log.length, apiRequests); // no new CSRF fetch either
    });

    test('Bearer-authenticated off-origin request is also not sent', () async {
      final r = await register();
      api.setAuthToken(r['token'] as String);
      final other = _Stub();
      await other.start();
      addTearDown(other.stop);
      await swallow(api.post('${other.base}/receive', body: {}));
      await swallow(api.get('${other.base}/receive'));
      expect(other.log, isEmpty);
    });

    test(
      'same-origin register/login still pair the session cookie and token',
      () async {
        await register();
        final reg = stub.log.lastWhere((r) => r.path == '/api/auth/register');
        expect(reg.cookie, contains('SESSION='));
        expect(reg.xsrf, isNotNull);
        api.setAuthToken(null);
        await api.post('${stub.base}/auth/login', body: {});
        final login = stub.log.lastWhere((r) => r.path == '/api/auth/login');
        expect(login.cookie, contains('SESSION='));
        expect(login.xsrf, isNotNull);
        expect(login.xsrf, isNot(reg.xsrf)); // fresh pair for the new session
      },
    );

    // Redirect boundary (real http.Client, two local servers): a response from
    // the API origin that redirects elsewhere must not carry the API cookie or
    // CSRF header to the other origin.
    for (final code in [301, 302, 303, 307, 308]) {
      for (final method in ['GET', 'POST']) {
        test(
          'redirect $code on $method does not forward API credentials',
          () async {
            final other = _Stub();
            await other.start();
            addTearDown(other.stop);
            stub.redirectTo = '${other.base}/landing';
            stub.redirectCode = code;
            await register(); // session cookie in the jar
            final apiReq = method == 'GET'
                ? api.get('${stub.base}/redir')
                : api.post('${stub.base}/redir', body: {});
            await swallow(apiReq);
            for (final r in other.log) {
              expect(
                r.cookie,
                isNull,
                reason: 'cookie leaked on $code/$method',
              );
              expect(r.xsrf, isNull, reason: 'csrf leaked on $code/$method');
            }
          },
        );
      }
    }

    for (final code in [301, 302, 303, 307, 308]) {
      test(
        'CSRF bootstrap redirect $code is rejected; nothing imported',
        () async {
          final other = _Stub();
          await other.start();
          addTearDown(other.stop);
          await register(); // API session cookie in the jar, token not cached
          final fetchesBefore = stub.csrfFetches;
          stub.csrfRedirectTo = '${other.base}/auth/csrf';
          stub.csrfRedirectCode = code;
          // Unauthenticated write needs a bootstrap, which is redirected.
          await expectLater(
            api.post('${stub.base}/auth/login', body: {}),
            throwsA(predicate((e) => e.toString().contains('[$code]'))),
          );
          expect(stub.csrfFetches, fetchesBefore + 1); // exactly one bootstrap
          expect(other.log, isEmpty); // foreign server never contacted
          expect(other.csrfFetches, 0);
          expect(stub.count('POST', '/api/auth/login'), 0); // write not sent
          // The redirect response's cookie ("redirect-resp") was not imported:
          stub.csrfRedirectTo = null;
          final r = await api.post('${stub.base}/auth/login', body: {});
          expect(r['token'], isNotNull); // explicit same-origin attempt works
          final login = stub.log.lastWhere((q) => q.path == '/api/auth/login');
          expect(login.cookie, isNot(contains('redirect-resp')));
          expect(login.cookie, contains('SESSION='));
          expect(login.xsrf, startsWith('csrf-')); // API-issued token
          expect(stub.count('POST', '/api/auth/login'), 1);
        },
      );
    }

    for (final mode in ['empty', 'fail']) {
      test(
        'CSRF bootstrap "$mode" response imports no cookie or token',
        () async {
          await register();
          stub.csrfMode = mode;
          final fetches = stub.csrfFetches;
          await expectLater(
            api.post('${stub.base}/auth/login', body: {}),
            throwsException,
          );
          expect(stub.csrfFetches, fetches + 1); // bootstrap not replayed
          expect(stub.count('POST', '/api/auth/login'), 0); // write not sent
          stub.csrfMode = 'ok';
          await api.post('${stub.base}/auth/login', body: {});
          final login = stub.log.lastWhere((q) => q.path == '/api/auth/login');
          expect(login.cookie, isNot(contains('rejected-resp')));
        },
      );
    }

    test(
      'health check on a session-managed client refuses another origin',
      () async {
        final other = _Stub();
        await other.start();
        addTearDown(other.stop);
        // Health targets ApiConstants.baseUrl, a different origin from this
        // test's stub CSRF origin: refused without any request.
        expect(await api.isBackendAvailable(), isFalse);
        expect(other.log, isEmpty);
        expect(stub.log, isEmpty);
      },
    );

    test(
      'redirect is one send, surfaced as an error, never followed',
      () async {
        final other = _Stub();
        await other.start();
        addTearDown(other.stop);
        stub.redirectTo = '${other.base}/landing';
        stub.redirectCode = 303;
        await register();
        await expectLater(
          api.post('${stub.base}/redir', body: {}),
          throwsA(predicate((e) => e.toString().contains('[303]'))),
        );
        expect(stub.count('POST', '/api/redir'), 1);
        expect(other.log, isEmpty); // the redirect target was never contacted
      },
    );

    // Origin comparison: scheme, host and effective port (MockClient, no network).
    Future<List<Uri>> sent(String csrfUrl, List<String> targets) async {
      final seen = <Uri>[];
      final mock = http_testing.MockClient((req) async {
        seen.add(req.url);
        if (req.url.path.endsWith('/auth/csrf')) {
          return http.Response(
            jsonEncode({'token': 't', 'headerName': 'X-XSRF-TOKEN'}),
            200,
          );
        }
        return http.Response('{}', 200);
      });
      final c = ApiClient(client: mock, manageSession: true, csrfUrl: csrfUrl);
      for (final t in targets) {
        await c.get(t).then((_) {}, onError: (_) {});
      }
      return seen;
    }

    test('origin match is exact on scheme, host and effective port', () async {
      final seen = await sent('http://api.example.invalid:80/api/auth/csrf', [
        'http://API.Example.invalid/api/x', // same: case + default port
        'https://api.example.invalid/api/x', // scheme differs
        'http://api.example.invalid:8080/api/x', // port differs
        'http://api.example.invalid.evil.invalid/api/x', // suffix host
        'http://api.example.invalid@evil.invalid/api/x', // userinfo trick
        'http://evil.invalid/api/x',
        '/api/x', // relative: no origin
        'ftp://api.example.invalid/api/x',
      ]);
      expect(seen.map((u) => u.toString()), [
        'http://api.example.invalid/api/x',
      ]);
    });

    test('https default port is normalised too', () async {
      final seen = await sent('https://api.example.invalid/api/auth/csrf', [
        'https://api.example.invalid:443/api/x',
        'https://api.example.invalid:444/api/x',
      ]);
      expect(seen.length, 1);
      expect(seen.single.port, 443);
    });
  });

  group('Set-Cookie parsing', () {
    test('multiple cookies, Expires comma, attributes not captured', () async {
      stub.setCookieOverride =
          'SESSION={sid}; Path=/; HttpOnly, XSRF-TOKEN=abc=; '
          'Expires=Wed, 21 Oct 2026 07:28:00 GMT; Path=/, '
          'THEME=dark; Max-Age=60';
      await swallow(api.post('${stub.base}/unknown', body: {}));
      await swallow(api.get('${stub.base}/auth/me'));
      final cookie = stub.log.last.cookie!;
      expect(cookie, contains('SESSION=s1'));
      expect(cookie, contains('XSRF-TOKEN=abc='));
      expect(cookie, contains('THEME=dark'));
      expect(cookie, isNot(contains('Path')));
      expect(cookie, isNot(contains('Expires')));
      expect(cookie, isNot(contains('HttpOnly')));
    });

    test('Max-Age=0 deletes a cookie set earlier in the same header', () async {
      stub.setCookieOverride =
          'SESSION={sid}; Path=/, GONE=1; Path=/, GONE=; Max-Age=0; Path=/';
      await swallow(api.post('${stub.base}/unknown', body: {}));
      await swallow(api.get('${stub.base}/auth/me'));
      final cookie = stub.log.last.cookie!;
      expect(cookie, contains('SESSION='));
      expect(cookie, isNot(contains('GONE')));
    });
  });

  test('bearer 401 still triggers onUnauthorized', () async {
    var hit = false;
    api.onUnauthorized = () => hit = true;
    api.setAuthToken('bogus');
    await expectLater(
      () => api.get('${stub.base}/auth/me'),
      throwsA(isA<Exception>()),
    );
    expect(hit, isTrue);
  });
}
