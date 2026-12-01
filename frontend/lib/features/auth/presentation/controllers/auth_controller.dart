import 'package:flutter/foundation.dart';

import '../../../../core/services/push_notification_service.dart';
import '../../../../domain/entities/user.dart';
import '../../../../domain/repos/auth_repo.dart';

enum AuthState { initial, loading, authenticated, unauthenticated, error }

class AuthController extends ChangeNotifier {
  final AuthRepo _authRepo;
  final Future<dynamic> Function()? onPreLogout;
  final String? Function()? deviceTokenProvider;

  AuthController(this._authRepo, {this.onPreLogout, this.deviceTokenProvider});

  AuthState _state = AuthState.initial;
  User? _user; // internal; see [user] for the externally visible actor
  String? _errorMessage;

  /// True from the moment a logout starts until local cleanup completes.
  /// Remote credentials stay usable meanwhile, but the app treats the session
  /// as ended: [isAuthenticated] is false, new auth operations are refused and
  /// completions of operations started earlier are discarded.
  bool _loggingOut = false;
  Future<void>? _logoutFuture;
  LogoutRemoteOutcome? _lastLogoutOutcome;

  /// Sequence for authentication operations (restore/login/register/demo and
  /// logout). A completion whose sequence is no longer current is stale.
  int _opSeq = 0;
  int? _inFlightSeq;
  int _logoutCount = 0;

  AuthState get state => _state;

  /// The authenticated application actor. It is null from the instant a
  /// logout starts (existing `user != null` form guards therefore stop
  /// authorizing new actions); the captured session needed for the remote
  /// cleanup is kept internally and in the repository.
  User? get user => _loggingOut ? null : _user;
  String? get errorMessage => _errorMessage;
  bool get isLoggingOut => _loggingOut;

  /// Outcome of the remote step of the most recent logout (null before any).
  /// [LogoutRemoteOutcome.unverified] means revocation is NOT verified.
  LogoutRemoteOutcome? get lastLogoutOutcome => _lastLogoutOutcome;

  bool get isAuthenticated =>
      _state == AuthState.authenticated && _user != null && !_loggingOut;

  int _beginOp() {
    final seq = ++_opSeq;
    _inFlightSeq = seq;
    return seq;
  }

  void _endOp(int seq) {
    if (_inFlightSeq == seq) _inFlightSeq = null;
  }

  bool _isStale(int seq) => _opSeq != seq || _loggingOut;

  /// Restore active session on app startup / page reload without requiring re-login
  Future<bool> checkAuth() async {
    if (_loggingOut) return false;
    final seq = _beginOp();
    try {
      final user = await _authRepo.getCurrentUser();
      if (_isStale(seq)) return false; // the repository fenced it too
      if (user != null) {
        _user = user;
        _endOp(seq);
        _setState(AuthState.authenticated);
        return true;
      }
    } catch (_) {
      if (_isStale(seq)) return false;
      // Session missing or expired
    }
    _user = null; // a failed restore must not leave the previous user visible
    _endOp(seq);
    _setState(AuthState.unauthenticated);
    return false;
  }

  Future<bool> login(String email, String password) async {
    if (_loggingOut) return false;
    final seq = _beginOp();
    _setState(AuthState.loading);
    try {
      final user = await _authRepo.login(email, password);
      if (_isStale(seq)) return false; // the repository fenced it too
      _endOp(seq);
      if (user != null) {
        _user = user;
        _setState(AuthState.authenticated);
        return true;
      } else {
        _user = null;
        _errorMessage = 'Email hoặc mật khẩu không đúng';
        _setState(AuthState.unauthenticated);
        return false;
      }
    } catch (e) {
      if (_isStale(seq)) return false;
      _endOp(seq);
      _user = null;
      _errorMessage = e.toString();
      _setState(AuthState.error);
      return false;
    }
  }

  Future<bool> register(String name, String email, String password) async {
    if (_loggingOut) return false;
    final seq = _beginOp();
    _setState(AuthState.loading);
    try {
      final user = await _authRepo.register(name, email, password);
      if (_isStale(seq)) return false; // the repository fenced it too
      _endOp(seq);
      if (user != null) {
        _user = user;
        _setState(AuthState.authenticated);
        return true;
      } else {
        _user = null;
        _errorMessage = 'Email đã được sử dụng. Vui lòng chọn email khác.';
        _setState(AuthState.unauthenticated);
        return false;
      }
    } catch (e) {
      if (_isStale(seq)) return false;
      _endOp(seq);
      _user = null;
      _errorMessage = e.toString();
      _setState(AuthState.error);
      return false;
    }
  }

  /// Ends the session. Idempotent: a second call while one is running returns
  /// the same future and never starts another remote request.
  Future<void> logout({String? deviceToken}) {
    if (_loggingOut) return _logoutFuture ?? Future<void>.value();
    final f = _performLogout(deviceToken);
    if (_loggingOut) _logoutFuture = f;
    return f;
  }

  Future<void> _performLogout(String? deviceToken) async {
    // Mark logout in progress first: refuse new auth operations, make every
    // earlier operation stale and let the app clear account-scoped state now.
    _loggingOut = true;
    _logoutCount++;
    _opSeq++;
    _inFlightSeq = null;
    _lastLogoutOutcome = null;
    // Repository side: pending login/register/restore/profile work becomes
    // stale and new profile writes are refused; credentials stay usable for
    // the remote cleanup below.
    _authRepo.invalidatePendingAuth();
    notifyListeners();

    var outcome = LogoutRemoteOutcome.unverified;
    var repoLogoutCalled = false;
    try {
      // 1. Initial token check (from parameter or provider)
      String? tokenToRevoke = deviceToken ?? deviceTokenProvider?.call();

      // 2. Execute pre-logout hook (e.g. unregisterCurrentDevice with bounded timeout)
      if (onPreLogout != null) {
        try {
          final preLogoutResult = await Future.any<dynamic>([
            onPreLogout!(),
            Future<dynamic>.delayed(const Duration(seconds: 3), () {
              debugPrint(
                '[Auth] onPreLogout hook timed out after 3 seconds. Proceeding with logout.',
              );
              return null;
            }),
          ]);

          // If initial token was null, adopt the token resolved during unregisterCurrentDevice
          if (tokenToRevoke == null || tokenToRevoke.isEmpty) {
            if (preLogoutResult is UnregisterDeviceResult) {
              tokenToRevoke = preLogoutResult.token;
            } else if (preLogoutResult is String) {
              tokenToRevoke = preLogoutResult;
            }
          }
        } catch (e) {
          debugPrint(
            '[Auth] onPreLogout hook failed: $e. Proceeding with logout.',
          );
        }
      }

      // 3. Fallback: if tokenToRevoke is still null, query deviceTokenProvider once more
      // to capture any token resolved and cached during pre-logout
      tokenToRevoke ??= deviceTokenProvider?.call();

      // 4. Perform authenticated backend logout carrying the resolved device
      // token. Bounded by the repository; remote revocation is only claimed
      // when the server acknowledged it.
      repoLogoutCalled = true;
      outcome = await _authRepo.logout(deviceToken: tokenToRevoke);
    } catch (e) {
      debugPrint('[Auth] logout remote step failed: $e');
      outcome = LogoutRemoteOutcome.unverified;
    } finally {
      if (!repoLogoutCalled) {
        // The remote step was never reached (an earlier step threw): still
        // release the repository's logout state and local credentials.
        try {
          await _authRepo.logout();
        } catch (_) {}
      }
      // Local cleanup is guaranteed even when the remote step failed.
      _user = null;
      _lastLogoutOutcome = outcome;
      _loggingOut = false;
      _logoutFuture = null;
      _setState(AuthState.unauthenticated);
    }
  }

  Future<void> updateProfile(User user) async {
    // Entry barrier: no profile write unless an account is authenticated and
    // no logout is running (a disabled button is not relied on).
    if (!isAuthenticated) return;
    final logouts = _logoutCount;
    try {
      final updated = await _authRepo.updateProfile(user);
      // A profile response that completes after logout must not bring the old
      // account back into controller state.
      if (logouts != _logoutCount || _loggingOut || !isAuthenticated) return;
      _user = updated;
      notifyListeners();
    } catch (e) {
      if (logouts != _logoutCount || _loggingOut) return;
      _errorMessage = 'Cập nhật thất bại. Vui lòng thử lại.';
      notifyListeners();
    }
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  void _setState(AuthState state) {
    _state = state;
    notifyListeners();
  }
}
