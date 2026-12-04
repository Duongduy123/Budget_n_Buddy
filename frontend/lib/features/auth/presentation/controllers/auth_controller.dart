import '../../../onboarding/onboarding_guide.dart';
import 'package:flutter/foundation.dart';

import '../../../../core/services/push_notification_service.dart';
import '../../../../domain/entities/user.dart';
import '../../../../domain/repos/auth_repo.dart';
import '../../../../domain/repos/avatar_repo.dart';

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
      _errorMessage = _authFailureText(e, register: false);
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
        // A brand-new account gets the welcome guide once (see OnboardingGuide).
        await OnboardingStore.markPending(user.id);
        if (_isStale(seq)) return false;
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
      _errorMessage = _authFailureText(e, register: true);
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

  /// User-facing text for a failed login/registration. Never shows the raw
  /// exception or response body (it can carry server internals); a rejected
  /// credential is told apart from a security/transport failure.
  static String _authFailureText(Object e, {required bool register}) {
    final t = e.toString();
    if (t.contains('API Error [401]')) {
      return register
          ? 'Không thể đăng ký. Vui lòng thử lại.'
          : 'Email hoặc mật khẩu không đúng';
    }
    if (t.contains('API Error [403]')) {
      return 'Yêu cầu bị từ chối vì lý do bảo mật. Hãy tải lại trang rồi thử lại.';
    }
    if (t.contains('API Error [400]') || t.contains('API Error [409]')) {
      return register
          ? 'Thông tin đăng ký không hợp lệ hoặc email đã được sử dụng.'
          : 'Thông tin đăng nhập không hợp lệ.';
    }
    if (t.contains('API Error [')) {
      return 'Máy chủ tạm thời không phản hồi đúng. Vui lòng thử lại sau.';
    }
    return 'Không kết nối được máy chủ. Kiểm tra kết nối mạng rồi thử lại.';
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

  // ---- Avatar -------------------------------------------------------------

  bool _avatarBusy = false;
  AvatarFailure? _avatarFailure;
  String? _avatarMessage;

  /// True while an avatar upload/removal request is in flight.
  bool get avatarBusy => _avatarBusy;

  /// Why the last avatar operation failed (null after a success / before any).
  AvatarFailure? get avatarFailure => _avatarFailure;
  String? get avatarMessage => _avatarMessage;

  /// Whether the active repository supports avatar upload.
  bool get canManageAvatar => _authRepo is AvatarRepo;

  void clearAvatarStatus() {
    _avatarFailure = null;
    _avatarMessage = null;
  }

  /// Uploads [bytes] as the avatar. Returns true only when the server
  /// confirmed a profile; on every failure the previous avatar stays in
  /// [user]. A completion that arrives after logout is discarded.
  Future<bool> uploadAvatar({
    required Uint8List bytes,
    required String filename,
    required String contentType,
  }) => _runAvatar(
    (repo) => repo.uploadAvatar(
      bytes: bytes,
      filename: filename,
      contentType: contentType,
    ),
  );

  Future<bool> removeAvatar() => _runAvatar((repo) => repo.removeAvatar());

  /// Re-reads the profile (resolves an unknown upload outcome). Returns true
  /// when the server answered.
  Future<bool> reloadProfile() async {
    final Object repo = _authRepo;
    if (repo is! AvatarRepo || !isAuthenticated || _avatarBusy) return false;
    final logouts = _logoutCount;
    _avatarBusy = true;
    notifyListeners();
    try {
      final fresh = await repo.reloadProfile();
      if (logouts != _logoutCount || _loggingOut) return false;
      if (fresh != null) {
        _user = fresh;
        clearAvatarStatus();
        return true;
      }
      return false;
    } catch (_) {
      return false;
    } finally {
      if (logouts == _logoutCount) {
        _avatarBusy = false;
        notifyListeners();
      }
    }
  }

  Future<bool> _runAvatar(Future<User> Function(AvatarRepo repo) op) async {
    final Object repo = _authRepo;
    if (repo is! AvatarRepo || !isAuthenticated || _avatarBusy) return false;
    final logouts = _logoutCount;
    final actor = _user?.id;
    _avatarBusy = true;
    clearAvatarStatus();
    notifyListeners();
    try {
      final updated = await op(repo);
      if (logouts != _logoutCount || _loggingOut || !isAuthenticated) {
        return false; // never bring a closed session back
      }
      if (actor != null && updated.id != actor) return false;
      _user = updated;
      return true;
    } on AvatarException catch (e) {
      if (logouts == _logoutCount && !_loggingOut) {
        _avatarFailure = e.failure;
        _avatarMessage = e.message;
      }
      return false;
    } on StaleAuthOperation {
      return false;
    } catch (_) {
      if (logouts == _logoutCount && !_loggingOut) {
        _avatarFailure = AvatarFailure.outcomeUnknown;
        _avatarMessage = 'Không xác nhận được kết quả; hãy kiểm tra lại.';
      }
      return false;
    } finally {
      if (logouts == _logoutCount) {
        _avatarBusy = false;
        notifyListeners();
      }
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
