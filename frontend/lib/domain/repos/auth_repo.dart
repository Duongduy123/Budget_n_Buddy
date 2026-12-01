import '../entities/user.dart';

/// Result of the remote part of a logout. Never claims revocation on a
/// timeout or an ambiguous response.
enum LogoutRemoteOutcome {
  /// The server acknowledged the logout request (2xx).
  confirmed,

  /// No session was known, so no request was sent.
  notAttempted,

  /// A request was attempted but its result is unknown or negative
  /// (timeout, network error, 401/403/5xx): remote revocation is NOT verified.
  unverified,
}

/// Thrown by a repository when an authentication operation was superseded
/// (a newer login/register/restore started, or logout began) before it could
/// install its identity or credentials. The operation changed nothing.
class StaleAuthOperation implements Exception {
  const StaleAuthOperation();
  @override
  String toString() =>
      'StaleAuthOperation: superseded authentication operation';
}

abstract class AuthRepo {
  Future<User?> login(String email, String password);
  Future<User?> register(String name, String email, String password);
  Future<LogoutRemoteOutcome> logout({String? deviceToken});

  /// Called synchronously when a logout starts, before its pre-logout hooks:
  /// invalidates every pending authentication operation and refuses new
  /// authenticated profile writes, while the captured credentials stay usable
  /// for the remote cleanup performed by [logout].
  void invalidatePendingAuth();
  Future<User?> getCurrentUser();
  Future<User> updateProfile(User user);
}
