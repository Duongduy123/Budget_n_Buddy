import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A secure-storage operation failed. The caller must treat the credential as NOT
/// persisted (write), NOT readable (read) or NOT removed (delete); it must never
/// fall back to plaintext storage.
class AuthTokenStoreException implements Exception {
  final String operation;
  final Object cause;
  const AuthTokenStoreException(this.operation, this.cause);

  /// Deliberately omits the cause text: it must never carry credential material.
  @override
  String toString() => 'AuthTokenStoreException($operation failed)';
}

/// Persistence of the native Bearer token. Only the Bearer token is stored here;
/// non-sensitive preferences stay in SharedPreferences.
abstract class AuthTokenStore {
  /// Returns the stored token or null when none is stored.
  /// Throws [AuthTokenStoreException] when the store cannot be read.
  Future<String?> read();

  /// Persists [token]. Throws [AuthTokenStoreException] on failure.
  Future<void> write(String token);

  /// Removes the stored token. Throws [AuthTokenStoreException] on failure.
  Future<void> delete();

  /// Removes the legacy plaintext token (SharedPreferences key
  /// `budgetbuddy_auth_token`). The old value is never migrated: the user signs in
  /// again. Throws [AuthTokenStoreException] if the legacy copy could not be removed.
  Future<void> purgeLegacy();

  /// Platform default: Android Keystore / iOS Keychain (via flutter_secure_storage)
  /// on native targets; no persistence at all on Web (HttpOnly session cookie +
  /// CSRF carry the session there, a token is never written to localStorage).
  factory AuthTokenStore.platform() =>
      kIsWeb ? const WebAuthTokenStore() : SecureAuthTokenStore();
}

const String _legacyTokenKey = 'budgetbuddy_auth_token';

Future<void> _purgeLegacyPlaintext() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.containsKey(_legacyTokenKey)) {
      final removed = await prefs.remove(_legacyTokenKey);
      if (!removed) throw StateError('legacy token not removed');
    }
  } catch (e) {
    throw AuthTokenStoreException('purgeLegacy', e);
  }
}

/// Native implementation backed by the platform keystore.
class SecureAuthTokenStore implements AuthTokenStore {
  static const String _key = 'budgetbuddy.auth.token.v2';

  final FlutterSecureStorage _storage;

  SecureAuthTokenStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  @override
  Future<String?> read() async {
    try {
      final value = await _storage.read(key: _key);
      return (value == null || value.isEmpty) ? null : value;
    } catch (e) {
      throw AuthTokenStoreException('read', e);
    }
  }

  @override
  Future<void> write(String token) async {
    try {
      await _storage.write(key: _key, value: token);
    } catch (e) {
      throw AuthTokenStoreException('write', e);
    }
  }

  @override
  Future<void> delete() async {
    try {
      await _storage.delete(key: _key);
    } catch (e) {
      throw AuthTokenStoreException('delete', e);
    }
  }

  @override
  Future<void> purgeLegacy() => _purgeLegacyPlaintext();
}

/// Web: nothing is persisted. The session lives in the browser's HttpOnly cookie
/// (with CSRF); an old plaintext token left in localStorage by earlier builds is
/// removed.
class WebAuthTokenStore implements AuthTokenStore {
  const WebAuthTokenStore();

  @override
  Future<String?> read() async => null;

  @override
  Future<void> write(String token) async {}

  @override
  Future<void> delete() async {}

  @override
  Future<void> purgeLegacy() => _purgeLegacyPlaintext();
}
