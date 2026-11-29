import 'package:flutter/foundation.dart';

import '../../../../core/services/push_notification_service.dart';
import '../../../../domain/entities/user.dart';
import '../../../../domain/repos/auth_repo.dart';

enum AuthState { initial, loading, authenticated, unauthenticated, error }

class AuthController extends ChangeNotifier {
  final AuthRepo _authRepo;
  final Future<dynamic> Function()? onPreLogout;
  final String? Function()? deviceTokenProvider;

  AuthController(this._authRepo, {this.onPreLogout, this.deviceTokenProvider, this.allowDemo = false});
  final bool allowDemo;
  int _generation = 0;

  AuthState _state = AuthState.initial;
  User? _user;
  String? _errorMessage;

  AuthState get state => _state;
  User? get user => _user;
  String? get errorMessage => _errorMessage;
  bool get isAuthenticated =>
      _state == AuthState.authenticated && _user != null;

  /// Restore active session on app startup / page reload without requiring re-login
  Future<bool> checkAuth() async {
    final generation = ++_generation;
    try {
      final user = await _authRepo.getCurrentUser();
      if (generation != _generation) return false;
      if (user != null) {
        _user = user;
        _setState(AuthState.authenticated);
        return true;
      }
    } catch (_) {
      // Session missing or expired
    }
    if (generation != _generation) return false;
    _setState(AuthState.unauthenticated);
    return false;
  }

  Future<bool> login(String email, String password) async {
    final generation = ++_generation;
    _setState(AuthState.loading);
    try {
      final user = await _authRepo.login(email, password);
      if (generation != _generation) return false;
      if (user != null) {
        _user = user;
        _setState(AuthState.authenticated);
        return true;
      } else {
        _errorMessage = 'Email hoặc mật khẩu không đúng';
        _setState(AuthState.unauthenticated);
        return false;
      }
    } catch (e) {
      if (generation != _generation) return false;
      _errorMessage = e.toString();
      _setState(AuthState.error);
      return false;
    }
  }

  Future<bool> register(String name, String email, String password) async {
    final generation = ++_generation;
    _setState(AuthState.loading);
    try {
      final user = await _authRepo.register(name, email, password);
      if (generation != _generation) return false;
      if (user != null) {
        _user = user;
        _setState(AuthState.authenticated);
        return true;
      } else {
        _errorMessage = 'Email đã được sử dụng. Vui lòng chọn email khác.';
        _setState(AuthState.unauthenticated);
        return false;
      }
    } catch (e) {
      if (generation != _generation) return false;
      _errorMessage = e.toString();
      _setState(AuthState.error);
      return false;
    }
  }

  Future<void> loginDemo() async {
    if (!allowDemo) return;
    final generation = ++_generation;
    _setState(AuthState.loading);
    try {
      final user = await _authRepo.loginDemo();
      if (generation != _generation) return;
      _user = user;
      _setState(AuthState.authenticated);
    } catch (e) {
      if (generation != _generation) return;
      _errorMessage = 'Không thể bắt đầu phiên demo.';
      _setState(AuthState.error);
    }
  }

  Future<void> logout({String? deviceToken}) async {
    final generation = ++_generation;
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

    // 4. Perform authenticated backend logout carrying the resolved device token
    if (generation != _generation) return;
    await _authRepo.logout(deviceToken: tokenToRevoke);
    if (generation != _generation) return;
    _user = null;
    _setState(AuthState.unauthenticated);
  }

  Future<void> updateProfile(User user) async {
    final generation = _generation;
    try {
      final updated = await _authRepo.updateProfile(user);
      if (generation != _generation) return;
      _user = updated;
      notifyListeners();
    } catch (e) {
      if (generation != _generation) return;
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

  @override
  void dispose() {
    ++_generation;
    super.dispose();
  }
}
