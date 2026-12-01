// FDI-02 / T01 slice S1: logout and authentication lifecycle (FDI-024).
// Dummy data only; MockClient or in-memory fakes, no network.
import 'dart:async';
import 'dart:convert';

import 'package:budget_buddy/core/constants/api_constants.dart';
import 'package:budget_buddy/core/services/api_client.dart';
import 'package:budget_buddy/data/repos/api_auth_repo.dart';
import 'package:budget_buddy/domain/entities/user.dart';
import 'package:budget_buddy/domain/repos/auth_repo.dart';
import 'package:budget_buddy/features/auth/presentation/controllers/auth_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart' as http_testing;
import 'package:shared_preferences/shared_preferences.dart';

import 'support/controlled_prefs_store.dart';

User _user(int id) => User(
  id: id,
  name: 'User $id',
  email: 'u$id@example.invalid',
  createdAt: DateTime(2026, 1, 1),
);

Map<String, dynamic> _userJson(int id) => {
  'id': id,
  'name': 'User $id',
  'email': 'u$id@example.invalid',
  'createdAt': '2026-01-01T00:00:00',
};

class _Rec {
  final String method;
  final String path;
  final bool bearer;
  final String? xsrf;
  final String? auth;
  _Rec(this.method, this.path, this.bearer, this.xsrf, this.auth);
}

/// Mock API: /auth/csrf, /auth/me (cookie/Bearer agnostic), /auth/logout.
class _Api {
  final log = <_Rec>[];
  int logoutStatus = 204;
  Completer<http.Response>? holdLogout;

  /// Held login answers by email; complete with [loginOk].
  final Map<String, Completer<http.Response>> holdLogin = {};
  Completer<http.Response>? holdMe; // held /auth/me answer
  Completer<http.Response>? holdPut; // held PUT /auth/users/{id} answer

  /// Dummy accounts: a@x -> id 1, anything else -> id 2. Token = "token-" plus the email.
  http.Response loginOk(String email) => http.Response(
    jsonEncode({
      'token': 'token-$email',
      'user': _userJson(email == 'a@x' ? 1 : 2),
    }),
    200,
  );

  late final http.Client client = http_testing.MockClient((req) async {
    log.add(
      _Rec(
        req.method,
        req.url.path,
        req.headers.containsKey('Authorization'),
        req.headers['X-XSRF-TOKEN'],
        req.headers['Authorization'],
      ),
    );
    if (req.url.path.endsWith('/auth/csrf')) {
      return http.Response(
        jsonEncode({'token': 'csrf-1', 'headerName': 'X-XSRF-TOKEN'}),
        200,
      );
    }
    if (req.url.path.endsWith('/auth/login')) {
      final email = (jsonDecode(req.body) as Map)['email'] as String;
      final held = holdLogin[email];
      return held != null ? held.future : loginOk(email);
    }
    if (req.url.path.endsWith('/auth/me')) {
      if (holdMe != null) return holdMe!.future;
      return http.Response(jsonEncode(_userJson(1)), 200);
    }
    if (req.method == 'PUT' && req.url.path.contains('/auth/users/')) {
      if (holdPut != null) return holdPut!.future;
      final id = int.parse(req.url.pathSegments.last);
      return http.Response(jsonEncode(_userJson(id)), 200);
    }
    if (req.url.path.endsWith('/auth/logout')) {
      if (holdLogout != null) return holdLogout!.future;
      return http.Response('', logoutStatus);
    }
    return http.Response('{}', 404);
  });
  int count(String method, String suffix) =>
      log.where((r) => r.method == method && r.path.endsWith(suffix)).length;
}

ApiClient _session(_Api api) => ApiClient(
  client: api.client,
  manageSession: true,
  csrfUrl: '${ApiConstants.baseUrl}/auth/csrf',
);

/// In-memory AuthRepo with controllable futures.
class _FakeRepo implements AuthRepo {
  Completer<User?>? holdMe;
  Completer<User?>? holdLogin;
  int logoutCalls = 0;
  Object? logoutThrows;
  LogoutRemoteOutcome logoutOutcome = LogoutRemoteOutcome.confirmed;
  Completer<void>? holdLogout;
  User? current;

  @override
  Future<User?> getCurrentUser() async {
    if (holdMe != null) return holdMe!.future;
    return current;
  }

  @override
  Future<User?> login(String email, String password) async {
    if (holdLogin != null) return holdLogin!.future;
    current = _user(1);
    return current;
  }

  @override
  Future<User?> register(String name, String email, String password) async =>
      login(email, password);

  @override
  Future<LogoutRemoteOutcome> logout({String? deviceToken}) async {
    logoutCalls++;
    if (holdLogout != null) await holdLogout!.future;
    if (logoutThrows != null) throw logoutThrows!;
    current = null;
    return logoutOutcome;
  }

  int invalidations = 0;
  int updateCalls = 0;
  @override
  void invalidatePendingAuth() => invalidations++;

  @override
  Future<User> updateProfile(User user) async {
    updateCalls++;
    return user;
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('repo: remote logout outcome (FDI-024)', () {
    test(
      'cookie-only session: one Bearer-less POST with CSRF, confirmed',
      () async {
        final api = _Api();
        final client = _session(api); // no Bearer: session restored by cookie
        final repo = ApiAuthRepo(client: client);
        expect(await repo.getCurrentUser(), isNotNull);
        expect(client.authToken, isNull);

        final outcome = await repo.logout();

        expect(outcome, LogoutRemoteOutcome.confirmed);
        expect(api.count('POST', '/auth/logout'), 1);
        final post = api.log.lastWhere((r) => r.method == 'POST');
        expect(post.bearer, isFalse);
        expect(post.xsrf, 'csrf-1'); // accepted transport added the CSRF token
      },
    );

    test('Bearer session: one POST, no CSRF bootstrap, confirmed', () async {
      final api = _Api();
      final client = _session(api)..setAuthToken('dummy-bearer');
      final repo = ApiAuthRepo(client: client);

      final outcome = await repo.logout(deviceToken: 'dev token');

      expect(outcome, LogoutRemoteOutcome.confirmed);
      expect(api.count('POST', '/auth/logout'), 1);
      expect(api.count('GET', '/auth/csrf'), 0);
      expect(api.log.single.bearer, isTrue);
      expect(client.authToken, isNull); // cleared locally
    });

    test('no known session: nothing is sent, notAttempted', () async {
      final api = _Api();
      final repo = ApiAuthRepo(client: _session(api));
      expect(await repo.logout(), LogoutRemoteOutcome.notAttempted);
      expect(api.log, isEmpty);
    });

    test('server error is unverified, local state still cleared', () async {
      final api = _Api()..logoutStatus = 500;
      final client = _session(api)..setAuthToken('dummy-bearer');
      final repo = ApiAuthRepo(client: client);
      expect(await repo.logout(), LogoutRemoteOutcome.unverified);
      expect(client.authToken, isNull);
      expect(api.count('POST', '/auth/logout'), 1); // not replayed
    });

    test('timeout is unverified (3 s bound), credentials cleared', () async {
      final api = _Api()..holdLogout = Completer<http.Response>();
      final client = _session(api)..setAuthToken('dummy-bearer');
      final repo = ApiAuthRepo(client: client);
      final sw = Stopwatch()..start();
      expect(await repo.logout(), LogoutRemoteOutcome.unverified);
      expect(sw.elapsed, lessThan(const Duration(seconds: 6)));
      expect(client.authToken, isNull);
      expect(api.count('POST', '/auth/logout'), 1);
    });
  });

  group('controller: logout lifecycle', () {
    test(
      'marks logout in progress immediately; reentrant calls share one run',
      () async {
        final repo = _FakeRepo()..holdLogout = Completer<void>();
        final ctrl = AuthController(repo);
        expect(await ctrl.login('a', 'b'), isTrue);
        expect(ctrl.isAuthenticated, isTrue);
        var notifications = 0;
        ctrl.addListener(() => notifications++);

        final first = ctrl.logout();
        expect(ctrl.isLoggingOut, isTrue);
        expect(ctrl.isAuthenticated, isFalse); // actions blocked at once
        expect(notifications, greaterThan(0));
        final second = ctrl.logout();
        expect(identical(first, second) || second == first, isTrue);
        expect(await ctrl.login('a', 'b'), isFalse); // refused during logout
        expect(await ctrl.checkAuth(), isFalse);

        repo.holdLogout!.complete();
        await first;
        expect(repo.logoutCalls, 1); // one remote attempt only
        expect(ctrl.isLoggingOut, isFalse);
        expect(ctrl.user, isNull);
        expect(ctrl.state, AuthState.unauthenticated);
        expect(ctrl.lastLogoutOutcome, LogoutRemoteOutcome.confirmed);
      },
    );

    test(
      'remote step failing still completes local cleanup, outcome unverified',
      () async {
        final repo = _FakeRepo()..logoutThrows = Exception('boom');
        final ctrl = AuthController(repo);
        await ctrl.login('a', 'b');
        await ctrl.logout();
        expect(ctrl.user, isNull);
        expect(ctrl.state, AuthState.unauthenticated);
        expect(ctrl.lastLogoutOutcome, LogoutRemoteOutcome.unverified);
      },
    );

    test(
      'unverified outcome is exposed, never reported as confirmed',
      () async {
        final repo = _FakeRepo()
          ..logoutOutcome = LogoutRemoteOutcome.unverified;
        final ctrl = AuthController(repo);
        await ctrl.login('a', 'b');
        await ctrl.logout();
        expect(ctrl.lastLogoutOutcome, LogoutRemoteOutcome.unverified);
      },
    );

    test(
      '401 from the logout request does not start a second logout',
      () async {
        final api = _Api()..logoutStatus = 401;
        final client = _session(api)..setAuthToken('dummy-bearer');
        final repo = ApiAuthRepo(client: client);
        final ctrl = AuthController(repo);
        // Emulate the app's session-expiry hook: it calls logout on 401.
        var expiredCalls = 0;
        client.onUnauthorized = () {
          expiredCalls++;
          if (!ctrl.isAuthenticated) return; // same guard as app.dart
          ctrl.logout();
        };
        expect(await ctrl.checkAuth(), isTrue);
        await ctrl.logout();
        expect(expiredCalls, 1);
        expect(api.count('POST', '/auth/logout'), 1); // no recursion
        expect(ctrl.lastLogoutOutcome, LogoutRemoteOutcome.unverified);
        expect(ctrl.state, AuthState.unauthenticated);
      },
    );

    test('the controller itself refuses profile writes during logout (entry guard)', () async {
      final repo = _FakeRepo()..holdLogout = Completer<void>();
      final ctrl = AuthController(repo);
      await ctrl.login('a', 'b');
      final lo = ctrl.logout();
      await ctrl.updateProfile(_user(1));
      expect(repo.updateCalls, 0); // not even offered to the repository
      expect(repo.invalidations, 1); // repository was told at logout start
      repo.holdLogout!.complete();
      await lo;
      await ctrl.updateProfile(_user(1)); // unauthenticated: also refused
      expect(repo.updateCalls, 0);
    });

    test('push-unregister hook runs before the remote logout', () async {
      final order = <String>[];
      final repo = _FakeRepo();
      final ctrl = AuthController(
        _OrderRepo(repo, order),
        onPreLogout: () async {
          order.add('pre');
          return null;
        },
      );
      await ctrl.login('a', 'b');
      await ctrl.logout();
      expect(order, ['pre', 'remote']);
    });
  });

  group('controller: stale authentication completions', () {
    test(
      'checkAuth pending while logout runs cannot restore the old account',
      () async {
        final repo = _FakeRepo()..holdMe = Completer<User?>();
        final ctrl = AuthController(repo);
        final restore = ctrl.checkAuth();
        await ctrl.logout();
        repo.holdMe!.complete(_user(1)); // A's restore completes late
        expect(await restore, isFalse);
        await Future<void>.delayed(Duration.zero);
        expect(ctrl.isAuthenticated, isFalse);
        expect(ctrl.user, isNull);
        expect(ctrl.state, AuthState.unauthenticated);
        // The repository fences late completions itself (see the R1 group below); the controller never issues a
        // second logout to repair them.
        expect(repo.logoutCalls, 1);
      },
    );

    test(
      'login pending while logout runs cannot sign the account in',
      () async {
        final repo = _FakeRepo()..holdLogin = Completer<User?>();
        final ctrl = AuthController(repo);
        final login = ctrl.login('a', 'b');
        await ctrl.logout();
        repo.holdLogin!.complete(_user(1));
        expect(await login, isFalse);
        expect(ctrl.isAuthenticated, isFalse);
        expect(ctrl.user, isNull);
        expect(repo.logoutCalls, 1);
      },
    );

    test('a failed restore clears the previously restored user', () async {
      final repo = _FakeRepo()..current = _user(1);
      final ctrl = AuthController(repo);
      expect(await ctrl.checkAuth(), isTrue);
      expect(ctrl.user?.id, 1);
      repo.current = null; // session no longer valid
      expect(await ctrl.checkAuth(), isFalse);
      expect(ctrl.user, isNull);
      expect(ctrl.state, AuthState.unauthenticated);
    });

    test(
      'a profile update completing after logout does not revive the user',
      () async {
        final repo = _FakeRepo();
        final ctrl = AuthController(repo);
        await ctrl.login('a', 'b');
        final upd = ctrl.updateProfile(_user(1));
        await ctrl.logout();
        await upd;
        expect(ctrl.user, isNull);
        expect(ctrl.isAuthenticated, isFalse);
      },
    );

    test('a newer login is not affected by an older, slower restore', () async {
      final repo = _FakeRepo()..holdMe = Completer<User?>();
      final ctrl = AuthController(repo);
      final restore = ctrl.checkAuth();
      expect(await ctrl.login('a', 'b'), isTrue);
      repo.holdMe!.complete(_user(7));
      expect(await restore, isFalse); // stale, discarded
      expect(ctrl.user?.id, 1); // login result stands
      expect(ctrl.isAuthenticated, isTrue);
      expect(repo.logoutCalls, 0); // no cleanup of a live session
    });
  });

  // ---------------------------------------------------------------------------
  // FDI-02 / T01.1 regressions (R1, R2). Actual ApiAuthRepo + AuthController,
  // MockClient and a controllable preferences store. Dummy data only.
  // ---------------------------------------------------------------------------
  const tokenKey = 'budgetbuddy_auth_token';

  Future<void> until(bool Function() cond) async {
    for (var i = 0; i < 400 && !cond(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(cond(), isTrue, reason: 'condition not reached');
  }

  group('R1: repository and credential persistence fence', () {
    late ControlledPrefsStore store;
    late _Api api;
    late ApiClient client;
    late ApiAuthRepo repo;
    late AuthController ctrl;

    setUp(() {
      store = ControlledPrefsStore.install();
      api = _Api();
      client = _session(api);
      repo = ApiAuthRepo(client: client);
      ctrl = AuthController(repo);
    });

    test(
      'A\'s held token write cannot overtake or overwrite B (storage order)',
      () async {
        store.holdWhere = (k) => k == tokenKey;
        final aLogin = ctrl.login('a@x', 'pw');
        await until(() => store.callsFor(tokenKey).isNotEmpty);
        final aWrite = store.callsFor(tokenKey).first;
        store.holdWhere = null;

        final bLogin = ctrl.login(
          'b@x',
          'pw',
        ); // B signs in while A's write is held
        await Future<void>.delayed(const Duration(milliseconds: 60));
        // B's token write is queued behind A's: it has not reached the store.
        expect(store.callsFor(tokenKey).length, 1);

        aWrite.release();
        expect(await aLogin, isFalse); // A is stale for the controller
        expect(await bLogin, isTrue);
        expect(ctrl.user?.id, 2);
        expect((await repo.getCurrentUser())?.id, 2); // repository identity: B
        expect(client.authToken, 'token-b@x');
        expect(await store.stored(tokenKey), 'token-b@x'); // durable token: B
      },
    );

    test('A response arriving while B is pending installs nothing', () async {
      api.holdLogin['a@x'] = Completer<http.Response>();
      api.holdLogin['b@x'] = Completer<http.Response>();
      final aLogin = ctrl.login('a@x', 'pw');
      await until(() => api.count('POST', '/auth/login') == 1);
      final bLogin = ctrl.login('b@x', 'pw');
      await until(() => api.count('POST', '/auth/login') == 2);

      api.holdLogin['a@x']!.complete(api.loginOk('a@x')); // older answer first
      expect(await aLogin, isFalse);
      expect(client.authToken, isNull); // A's credential was never installed
      expect(await store.stored(tokenKey), isNull); // nor persisted

      api.holdLogin['b@x']!.complete(api.loginOk('b@x'));
      expect(await bLogin, isTrue);
      expect(client.authToken, 'token-b@x');
      expect(await store.stored(tokenKey), 'token-b@x');
      expect((await repo.getCurrentUser())?.id, 2);
    });

    test(
      'B completing first, then A\'s late answer: B state unchanged',
      () async {
        api.holdLogin['a@x'] = Completer<http.Response>();
        final aLogin = ctrl.login('a@x', 'pw');
        await until(() => api.count('POST', '/auth/login') == 1);
        expect(await ctrl.login('b@x', 'pw'), isTrue); // B completes first

        api.holdLogin['a@x']!.complete(api.loginOk('a@x'));
        expect(await aLogin, isFalse);
        expect(ctrl.user?.id, 2);
        expect((await repo.getCurrentUser())?.id, 2);
        expect(client.authToken, 'token-b@x');
        expect(await store.stored(tokenKey), 'token-b@x');
      },
    );

    test(
      'a stale restore failure never clears B\'s newer credentials',
      () async {
        store = ControlledPrefsStore.install({tokenKey: 'token-saved-a'});
        api = _Api();
        client = _session(api);
        repo = ApiAuthRepo(client: client);
        ctrl = AuthController(repo);

        api.holdMe = Completer<http.Response>();
        final restore = ctrl
            .checkAuth(); // A's restore: token loaded, /auth/me held
        await until(() => api.count('GET', '/auth/me') == 1);
        expect(await ctrl.login('b@x', 'pw'), isTrue); // newer account signs in
        expect(await store.stored(tokenKey), 'token-b@x');

        api.holdMe!.complete(http.Response('', 401)); // A's restore now fails
        expect(await restore, isFalse);
        // The failure cleanup of the OLD operation must not remove B's token.
        expect(await store.stored(tokenKey), 'token-b@x');
        expect(client.authToken, 'token-b@x');
        expect(ctrl.user?.id, 2);
      },
    );

    test('logout start invalidates pending login but keeps the captured credential', () async {
      expect(await ctrl.login('a@x', 'pw'), isTrue);
      final hook = Completer<void>();
      ctrl = AuthController(repo, onPreLogout: () => hook.future);
      // Re-adopt the signed-in controller state through restore (cached user).
      expect(await ctrl.checkAuth(), isTrue);

      api.holdLogin['b@x'] = Completer<http.Response>();
      final pendingB = repo.login('b@x', 'pw'); // started before logout
      await until(() => api.count('POST', '/auth/login') == 2);
      final lo = ctrl.logout(); // hook held: remote cleanup not yet done

      api.holdLogin['b@x']!.complete(api.loginOk('b@x'));
      await expectLater(pendingB, throwsA(isA<StaleAuthOperation>()));
      // Captured session still usable for the cleanup; B never installed.
      expect(client.authToken, 'token-a@x');
      expect(await store.stored(tokenKey), 'token-a@x');

      hook.complete();
      await lo;
      final logoutPost = api.log.lastWhere(
        (r) => r.path.endsWith('/auth/logout'),
      );
      expect(logoutPost.auth, 'Bearer token-a@x'); // A's credential was used
      expect(client.authToken, isNull);
      expect(await store.stored(tokenKey), isNull);
    });

    test(
      'a profile write answered after logout began never replaces the cache',
      () async {
        expect(await ctrl.login('a@x', 'pw'), isTrue);
        api.holdPut = Completer<http.Response>();
        final put = repo.updateProfile(_user(1));
        await until(() => api.count('PUT', '/auth/users/1') == 1);
        repo.invalidatePendingAuth(); // logout starts
        api.holdPut!.complete(http.Response(jsonEncode(_userJson(1)), 200));
        await expectLater(put, throwsA(isA<StaleAuthOperation>()));
      },
    );
  });

  group('R2: logout action-entry barrier', () {
    late ControlledPrefsStore store;
    late _Api api;
    late ApiAuthRepo repo;
    late AuthController ctrl;
    late Completer<void> hook;

    setUp(() async {
      store = ControlledPrefsStore.install();
      api = _Api();
      repo = ApiAuthRepo(client: _session(api));
      hook = Completer<void>();
      ctrl = AuthController(repo, onPreLogout: () => hook.future);
      expect(await ctrl.login('a@x', 'pw'), isTrue);
    });

    test(
      'held logout: zero new profile requests at controller and repository',
      () async {
        final lo = ctrl.logout();
        expect(ctrl.isLoggingOut, isTrue);
        expect(ctrl.user, isNull); // the actor is gone at once
        final before = api.log.length;

        await ctrl.updateProfile(
          _user(1),
        ); // existing form passes a retained user
        await expectLater(
          repo.updateProfile(_user(1)),
          throwsA(isA<StaleAuthOperation>()),
        );
        expect(api.count('PUT', '/auth/users/1'), 0);
        expect(api.log.length, before); // no request of any kind was dispatched
        expect(ctrl.user, isNull); // no repopulation

        hook.complete();
        await lo;
        expect(ctrl.user, isNull);
        expect(api.count('POST', '/auth/logout'), 1);
      },
    );

    test('a profile write already in flight cannot repopulate the user after logout', () async {
      api.holdPut = Completer<http.Response>();
      final upd = ctrl.updateProfile(_user(1)); // dispatched before logout
      await until(() => api.count('PUT', '/auth/users/1') == 1);
      final lo = ctrl.logout();
      api.holdPut!.complete(http.Response(jsonEncode(_userJson(1)), 200));
      await upd;
      expect(ctrl.user, isNull);
      hook.complete();
      await lo;
      expect(ctrl.user, isNull);
      expect(ctrl.state, AuthState.unauthenticated);
      expect(
        store.callsFor(tokenKey).last.kind,
        'remove',
      ); // credentials cleared last
    });
  });
}

/// Records the order of hook vs remote call.
class _OrderRepo implements AuthRepo {
  final _FakeRepo inner;
  final List<String> order;
  _OrderRepo(this.inner, this.order);
  @override
  Future<User?> getCurrentUser() => inner.getCurrentUser();
  @override
  Future<User?> login(String e, String p) => inner.login(e, p);
  @override
  Future<User?> register(String n, String e, String p) =>
      inner.register(n, e, p);
  @override
  Future<LogoutRemoteOutcome> logout({String? deviceToken}) {
    order.add('remote');
    return inner.logout(deviceToken: deviceToken);
  }

  @override
  void invalidatePendingAuth() => inner.invalidatePendingAuth();
  @override
  Future<User> updateProfile(User user) => inner.updateProfile(user);
}
