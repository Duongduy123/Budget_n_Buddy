import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;

import '../../core/constants/api_constants.dart';
import '../../core/services/api_client.dart';
import '../../core/utils/api_fields.dart';
import '../../domain/entities/user.dart';
import '../../domain/repos/auth_repo.dart';
import '../../domain/repos/avatar_repo.dart';
import '../local/auth_token_store.dart';

/// Production API-backed implementation of AuthRepo.
/// Connects to the Spring Boot Java Backend with real data (no silent mock fallback).
///
/// Native Bearer tokens are persisted only through [AuthTokenStore] (Android
/// Keystore / iOS Keychain). Web persists no token at all (HttpOnly cookie + CSRF).
/// A secure-storage failure never falls back to plaintext: the session simply
/// stays in memory and the user signs in again next time.
class ApiAuthRepo implements AuthRepo, AvatarRepo {
  final ApiClient _client;
  final AuthTokenStore _store;

  /// The legacy plaintext token copy has been removed (or never existed).
  bool _legacyPurged = false;

  /// True when the last secure-storage write failed: the current session is not
  /// persisted and will not survive an app restart. Diagnostic only.
  bool tokenPersistenceFailed = false;

  /// The secure store could not be read during the current restore attempt.
  bool _readFailed = false;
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

  ApiAuthRepo({ApiClient? client, AuthTokenStore? tokenStore})
    : _client = client ?? ApiClient(),
      _store = tokenStore ?? AuthTokenStore.platform();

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
    // Native restore from secure storage when the client holds no token. Web keeps no
    // token (its session cookie restores through /auth/me below).
    _readFailed = false;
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
    if (failure != null && _isUnauthorized(failure) && !_readFailed) {
      // (skipped when the store was unreadable: the 401 then only reflects that no
      // credential could be sent, so a possibly valid stored token must survive)
      // The server said the session is missing/expired/invalid -> clear the
      // stored token. A timeout, network loss or 5xx proves nothing about the
      // session, so the stored token is kept for the next restore attempt.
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
        // No `avatarUrl`: the avatar only changes through the dedicated upload /
        // remove endpoints (the server never accepts an avatar URL as text).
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

  static bool _isUnauthorized(Object e) =>
      e.toString().contains('API Error [401]');

  // ---- Avatar (dedicated current-user endpoints; never an arbitrary URL) ----

  @override
  Future<User> uploadAvatar({
    required Uint8List bytes,
    required String filename,
    required String contentType,
  }) async {
    if (_ending) throw const StaleAuthOperation(); // no writes during logout
    final rev = _rev;
    final me = _currentUser?.id;
    final dynamic response;
    try {
      response = await _client.postMultipart(
        ApiConstants.authMeAvatar,
        field: 'file',
        bytes: bytes,
        filename: filename,
        contentType: contentType,
      );
    } catch (e) {
      throw _avatarError(e);
    }
    _check(rev); // a superseded upload never replaces the cache
    return _installAvatarProfile(response, me);
  }

  @override
  Future<User> removeAvatar() async {
    if (_ending) throw const StaleAuthOperation();
    final rev = _rev;
    final me = _currentUser?.id;
    final dynamic response;
    try {
      response = await _client.delete(ApiConstants.authMeAvatar);
    } catch (e) {
      throw _avatarError(e);
    }
    _check(rev);
    if (response == null) {
      // 204/empty: learn the confirmed state from the server, never assume it.
      final reloaded = await reloadProfile();
      if (reloaded == null) {
        throw const AvatarException(
          AvatarFailure.outcomeUnknown,
          'Không xác nhận được kết quả xóa ảnh.',
        );
      }
      return reloaded;
    }
    return _installAvatarProfile(response, me);
  }

  @override
  Future<User?> reloadProfile() async {
    if (_ending) throw const StaleAuthOperation();
    final rev = _rev;
    final me = _currentUser?.id;
    final dynamic response;
    try {
      response = await _client.get(ApiConstants.authMe, financial: true);
    } catch (e) {
      if (_isUnauthorized(e)) return null;
      throw _avatarError(e);
    }
    _check(rev);
    return _installAvatarProfile(response, me);
  }

  User _installAvatarProfile(Object? response, int? expectedId) {
    final User confirmed;
    try {
      confirmed = ApiFields.decodeWrite(
        () => _userFromJson(
          ApiFields.map(response, 'profile', write: true),
          write: true,
        ),
      );
    } on ApiDataException {
      throw const AvatarException(
        AvatarFailure.outcomeUnknown,
        'Không đọc được phản hồi của máy chủ; ảnh có thể đã được cập nhật.',
      );
    }
    // The response must describe the signed-in account, never another one.
    if (expectedId != null && confirmed.id != expectedId) {
      throw const AvatarException(
        AvatarFailure.outcomeUnknown,
        'Phản hồi không khớp với tài khoản hiện tại.',
      );
    }
    _currentUser = confirmed;
    return confirmed;
  }

  /// Maps a transport/HTTP failure to an [AvatarException]. A failure without
  /// an HTTP status (timeout, connection loss, unreadable 2xx) is an unknown
  /// outcome: the upload may have been stored and is never replayed.
  Object _avatarError(Object e) {
    if (e is StateError) return const StaleAuthOperation();
    if (e is AvatarException || e is StaleAuthOperation) return e;
    final text = e.toString();
    final m = RegExp(r'API Error \[(\d{3})\]').firstMatch(text);
    if (m == null) {
      return const AvatarException(
        AvatarFailure.outcomeUnknown,
        'Không xác nhận được kết quả; hãy kiểm tra lại ảnh đại diện.',
      );
    }
    final status = int.parse(m.group(1)!);
    final code = RegExp(r'"code"\s*:\s*"([A-Z_]+)"').firstMatch(text)?.group(1);
    if (status == 503 && code == 'AVATAR_STORAGE_NOT_CONFIGURED') {
      return const AvatarException(
        AvatarFailure.notConfigured,
        'Máy chủ chưa cấu hình lưu trữ ảnh.',
      );
    }
    if (status == 502 && code == 'AVATAR_UPLOAD_FAILED') {
      return const AvatarException(
        AvatarFailure.uploadFailed,
        'Không tải được ảnh lên kho lưu trữ. Ảnh cũ được giữ nguyên.',
      );
    }
    if (status == 502 || status == 504) {
      return const AvatarException(
        AvatarFailure.outcomeUnknown,
        'Không xác nhận được kết quả; hãy kiểm tra lại ảnh đại diện.',
      );
    }
    if (status == 413) {
      return const AvatarException(
        AvatarFailure.tooLarge,
        'Ảnh quá lớn (tối đa 5 MB).',
      );
    }
    if (status == 400) {
      return const AvatarException(
        AvatarFailure.invalidImage,
        'Ảnh không hợp lệ. Hãy chọn ảnh JPEG, PNG hoặc WebP.',
      );
    }
    if (status == 401 || status == 403) {
      return const AvatarException(
        AvatarFailure.unauthorized,
        'Phiên đăng nhập không hợp lệ hoặc đã hết hạn.',
      );
    }
    return AvatarException(
      AvatarFailure.other,
      'Máy chủ từ chối yêu cầu (mã $status).',
    );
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

  /// Removes the legacy plaintext copy once per repository instance. A failure is
  /// retried on the next call; the old value is never read or migrated.
  Future<void> _ensureLegacyPurged() async {
    if (_legacyPurged) return;
    try {
      await _store.purgeLegacy();
      _legacyPurged = true;
    } on AuthTokenStoreException catch (e) {
      debugPrint('Legacy token purge failed; will retry: $e');
    }
  }

  Future<void> _writeToken(String token) async {
    await _ensureLegacyPurged();
    try {
      await _store.write(token);
      tokenPersistenceFailed = false;
    } on AuthTokenStoreException catch (e) {
      // Never fall back to plaintext: the session stays in memory only.
      tokenPersistenceFailed = true;
      debugPrint('Auth token not persisted (secure storage): $e');
    }
  }

  Future<String?> _loadSavedToken() async {
    await _ensureLegacyPurged();
    try {
      return await _store.read();
    } on AuthTokenStoreException catch (e) {
      // Unreadable store => behave as signed out; nothing is cleared or guessed.
      _readFailed = true;
      debugPrint('Auth token not readable (secure storage): $e');
      return null;
    }
  }

  Future<void> _removeToken() async {
    await _ensureLegacyPurged();
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        await _store.delete();
        return;
      } on AuthTokenStoreException catch (e) {
        debugPrint('Auth token removal failed (attempt ${attempt + 1}): $e');
      }
    }
  }
}
