import 'package:flutter/foundation.dart';
import '../../../../domain/entities/user.dart';
import '../../../../domain/repos/auth_repo.dart';

enum AuthState { initial, loading, authenticated, unauthenticated, error }

class AuthController extends ChangeNotifier {
  final AuthRepo _authRepo;

  AuthController(this._authRepo);

  AuthState _state = AuthState.initial;
  User? _user;
  String? _errorMessage;

  AuthState get state => _state;
  User? get user => _user;
  String? get errorMessage => _errorMessage;
  bool get isAuthenticated => _state == AuthState.authenticated && _user != null;

  Future<bool> login(String email, String password) async {
    _setState(AuthState.loading);
    try {
      final user = await _authRepo.login(email, password);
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
      _errorMessage = 'Đã xảy ra lỗi. Vui lòng thử lại.';
      _setState(AuthState.error);
      return false;
    }
  }

  Future<bool> register(String name, String email, String password) async {
    _setState(AuthState.loading);
    try {
      final user = await _authRepo.register(name, email, password);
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
      _errorMessage = 'Đã xảy ra lỗi. Vui lòng thử lại.';
      _setState(AuthState.error);
      return false;
    }
  }

  Future<void> loginDemo() async {
    _setState(AuthState.loading);
    try {
      final user = await _authRepo.loginDemo();
      _user = user;
      _setState(AuthState.authenticated);
    } catch (e) {
      _errorMessage = 'Không thể bắt đầu phiên demo.';
      _setState(AuthState.error);
    }
  }

  Future<void> logout() async {
    await _authRepo.logout();
    _user = null;
    _setState(AuthState.unauthenticated);
  }

  Future<void> updateProfile(User user) async {
    try {
      final updated = await _authRepo.updateProfile(user);
      _user = updated;
      notifyListeners();
    } catch (e) {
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
