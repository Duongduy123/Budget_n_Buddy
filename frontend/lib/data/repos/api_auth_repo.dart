import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/api_constants.dart';
import '../../core/services/api_client.dart';
import '../../core/utils/api_fields.dart';
import '../../domain/entities/user.dart';
import '../../domain/repos/auth_repo.dart';

/// Production API-backed implementation of AuthRepo.
/// Connects to the Spring Boot Java Backend with real data (no silent mock fallback).
class ApiAuthRepo implements AuthRepo {
  static const String _authTokenKey = 'budgetbuddy_auth_token';

  final ApiClient _client;
  User? _currentUser;

  /// Authentication-operation revision. Every restore/login/register/demo
  /// start and every logout start takes a new revision. An operation may only
  /// install identity, credentials or storage work while its revision is still
  /// current, so a slower, older operation can never replace newer state.
  int _rev = 0;

  /// True from [invalidatePendingAuth]/[logout] start until logout completes.
  bool _ending = false;

  /// Token-storage operations run strictly in issue order, so an old write or
  /// removal cannot complete after (and overwrite) a newer one.
  Future<void> _storageTail = Future<void>.value();

  ApiAuthRepo({ApiClient? client}) : _client = client ?? ApiClient();

  int _begin() {
    if (_ending) throw const StaleAuthOperation();
    return ++_rev;
  }

  void _check(int rev) {
    if (rev != _rev) throw const StaleAuthOperation();
  }

  @override
  void invalidatePendingAuth() {
    if (_ending) return;
    _ending = true;
    _rev++; // pending work becomes stale; credentials stay for the cleanup
  }

  @override
  Future<User?> getCurrentUser() async {
    if (_currentUser != null) {
      return _currentUser;
    }
    final rev = _begin();
    // Restore token from SharedPreferences if client does not have it (e.g. after browser refresh F5)
    if (_client.authToken == null) {
      final savedToken = await _queued(_loadSavedToken);
      _check(rev);
      if (savedToken != null && savedToken.isNotEmpty) {
        _client.setAuthToken(savedToken);
      }
    }
    dynamic response;
    Object? failure;
    try {
      response = await _client.get(ApiConstants.authMe);
    } catch (e) {
      failure = e;
    }
    _check(rev); // a superseded restore neither installs nor clears anything
    if (failure == null &&
        response != null &&
        response is Map<String, dynamic> &&
        response['id'] != null) {
      _currentUser = _userFromJson(response);
      return _currentUser;
    }
    if (failure != null) {
      // Session missing or expired -> clear cached token
      await _queued(_removeToken);
    }
    return null;
  }

  /// Installs a successful auth response. Revision-checked and synchronous up
  /// to the point where the identity, the client credential and the (ordered)
  /// token write are all committed together.
  Future<User> _accept(Map<String, dynamic> response, int rev) async {
    _check(rev);
    Future<void>? saved;
    if (response['token'] is String) {
      final token = response['token'] as String;
      _client.setAuthToken(token);
      saved = _queued(() => _writeToken(token));
    }
    final user = _userFromJson(response['user'] as Map<String, dynamic>);
    _currentUser = user;
    if (saved != null) await saved;
    return user;
  }

  @override
  Future<User?> login(String email, String password) async {
    final rev = _begin();
    final response = await _client.post(
      ApiConstants.authLogin,
      body: {'email': email, 'password': password},
    );
    if (response != null && response['user'] != null) {
      return _accept(response as Map<String, dynamic>, rev);
    }
    _check(rev);
    return null;
  }

  @override
  Future<User?> register(String name, String email, String password) async {
    final rev = _begin();
    final response = await _client.post(
      ApiConstants.authRegister,
      body: {'name': name, 'email': email, 'password': password},
    );
    if (response != null && response['user'] != null) {
      return _accept(response as Map<String, dynamic>, rev);
    }
    _check(rev);
    return null;
  }

  @override
  Future<LogoutRemoteOutcome> logout({String? deviceToken}) async {
    // Supersede any pending authentication work (idempotent when the
    // controller already called invalidatePendingAuth).
    invalidatePendingAuth();
    final rev = _rev;
    var outcome = LogoutRemoteOutcome.notAttempted;
    try {
      // A session is known when a Bearer is held OR a user was restored (for
      // example from a browser cookie without a Bearer). The accepted
      // ApiClient transport adds CSRF and the cookie for a Bearer-less POST.
      final hasSession = _client.authToken != null || _currentUser != null;
      if (hasSession) {
        outcome = LogoutRemoteOutcome.unverified;
        try {
          final uri = (deviceToken != null && deviceToken.trim().isNotEmpty)
              ? '${ApiConstants.authLogout}?deviceToken=${Uri.encodeQueryComponent(deviceToken.trim())}'
              : ApiConstants.authLogout;
          await _client.post(uri).timeout(const Duration(seconds: 3));
          outcome = LogoutRemoteOutcome.confirmed;
        } catch (_) {
          // Timeout / network / non-2xx: remote revocation is not verified.
        }
      }
      if (rev == _rev) {
        _client.setAuthToken(null);
        _currentUser = null;
        await _queued(_removeToken);
      }
    } finally {
      _ending = false;
    }
    return outcome;
  }

  @override
  Future<User> updateProfile(User user) async {
    if (_ending) throw const StaleAuthOperation(); // no writes during logout
    final rev = _rev;
    final response = await _client.put(
      '${ApiConstants.baseUrl}/auth/users/${user.id}',
      body: {
        'name': user.name,
        'avatarUrl': user.avatarUrl,
        'currency': user.currency,
        'notificationsEnabled': user.notificationsEnabled,
        'budgetAlertsEnabled': user.budgetAlertsEnabled,
      },
      financial: true,
    );
    _check(rev); // a superseded profile write never replaces the cache
    // A malformed 2xx must not return the SUBMITTED user as confirmed state; the
    // write may have committed, so its outcome is unknown (and never replayed).
    final confirmed = ApiFields.decodeWrite(
      () => _userFromJson(ApiFields.map(response, 'profile', write: true), write: true),
    );
    _currentUser = confirmed;
    return confirmed;
  }

  User _userFromJson(Map<String, dynamic> json, {bool write = false}) {
    return User(
      id: ApiFields.id(json, 'id', write: write),
      name: json['name']?.toString() ?? 'User',
      email: json['email']?.toString() ?? '',
      avatarUrl: json['avatarUrl']?.toString(),
      currency: json['currency']?.toString() ?? 'VND',
      notificationsEnabled: json['notificationsEnabled'] as bool? ?? true,
      budgetAlertsEnabled: json['budgetAlertsEnabled'] as bool? ?? true,
      createdAt: ApiFields.optionalUtc(json, 'createdAt', write: write),
    );
  }

  /// Runs a token-storage operation after every earlier one has finished.
  Future<T> _queued<T>(Future<T> Function() op) {
    final result = _storageTail.then((_) => op());
    _storageTail = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  Future<void> _writeToken(String token) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_authTokenKey, token);
    } catch (_) {}
  }

  Future<String?> _loadSavedToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_authTokenKey);
    } catch (_) {
      return null;
    }
  }

  Future<void> _removeToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_authTokenKey);
    } catch (_) {}
  }
}
