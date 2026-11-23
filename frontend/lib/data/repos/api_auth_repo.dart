import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/api_constants.dart';
import '../../core/services/api_client.dart';
import '../../domain/entities/user.dart';
import '../../domain/repos/auth_repo.dart';

/// Production API-backed implementation of AuthRepo.
/// Connects to the Spring Boot Java Backend with real data (no silent mock fallback).
class ApiAuthRepo implements AuthRepo {
  static const String _authTokenKey = 'budgetbuddy_auth_token';

  final ApiClient _client;
  User? _currentUser;

  ApiAuthRepo({ApiClient? client}) : _client = client ?? ApiClient();

  @override
  Future<User?> getCurrentUser() async {
    if (_currentUser != null) {
      return _currentUser;
    }
    // Restore token from SharedPreferences if client does not have it (e.g. after browser refresh F5)
    if (_client.authToken == null) {
      final savedToken = await _loadSavedToken();
      if (savedToken != null && savedToken.isNotEmpty) {
        _client.setAuthToken(savedToken);
      }
    }
    try {
      final response = await _client.get(ApiConstants.authMe);
      if (response != null && response is Map<String, dynamic> && response['id'] != null) {
        _currentUser = _userFromJson(response);
        return _currentUser;
      }
    } catch (_) {
      // Session missing or expired -> clear cached token
      await _clearToken();
    }
    return null;
  }

  @override
  Future<User?> login(String email, String password) async {
    final response = await _client.post(
      ApiConstants.authLogin,
      body: {'email': email, 'password': password},
    );
    if (response != null && response['user'] != null) {
      if (response['token'] is String) {
        final token = response['token'] as String;
        _client.setAuthToken(token);
        await _saveToken(token);
      }
      _currentUser = _userFromJson(response['user'] as Map<String, dynamic>);
      return _currentUser;
    }
    return null;
  }

  @override
  Future<User?> register(String name, String email, String password) async {
    final response = await _client.post(
      ApiConstants.authRegister,
      body: {'name': name, 'email': email, 'password': password},
    );
    if (response != null && response['user'] != null) {
      if (response['token'] is String) {
        final token = response['token'] as String;
        _client.setAuthToken(token);
        await _saveToken(token);
      }
      _currentUser = _userFromJson(response['user'] as Map<String, dynamic>);
      return _currentUser;
    }
    return null;
  }

  @override
  Future<User> loginDemo() async {
    final response = await _client.post(
      ApiConstants.authLogin,
      body: {'email': 'demo@budgetbuddy.vn', 'password': 'demo123'},
    );
    if (response != null && response['user'] != null) {
      if (response['token'] is String) {
        final token = response['token'] as String;
        _client.setAuthToken(token);
        await _saveToken(token);
      }
      _currentUser = _userFromJson(response['user'] as Map<String, dynamic>);
      return _currentUser!;
    }
    throw Exception('Không thể đăng nhập tài khoản demo từ server.');
  }

  @override
  Future<void> logout({String? deviceToken}) async {
    if (_client.authToken != null) {
      try {
        final uri = (deviceToken != null && deviceToken.trim().isNotEmpty)
            ? '${ApiConstants.authLogout}?deviceToken=${Uri.encodeQueryComponent(deviceToken.trim())}'
            : ApiConstants.authLogout;
        await _client.post(uri).timeout(const Duration(seconds: 3));
      } catch (_) {
        // Safe against network unreachability
      }
    }
    _client.setAuthToken(null);
    _currentUser = null;
    await _clearToken();
  }

  @override
  Future<User> updateProfile(User user) async {
    final response = await _client.put(
      '${ApiConstants.baseUrl}/auth/users/${user.id}',
      body: {
        'name': user.name,
        'avatarUrl': user.avatarUrl,
        'currency': user.currency,
        'notificationsEnabled': user.notificationsEnabled,
        'budgetAlertsEnabled': user.budgetAlertsEnabled,
      },
    );
    if (response != null && response is Map<String, dynamic>) {
      _currentUser = _userFromJson(response);
      return _currentUser!;
    }
    _currentUser = user;
    return user;
  }

  User _userFromJson(Map<String, dynamic> json) {
    return User(
      id: (json['id'] as num).toInt(),
      name: json['name']?.toString() ?? 'User',
      email: json['email']?.toString() ?? '',
      avatarUrl: json['avatarUrl']?.toString(),
      currency: json['currency']?.toString() ?? 'VND',
      notificationsEnabled: json['notificationsEnabled'] as bool? ?? true,
      budgetAlertsEnabled: json['budgetAlertsEnabled'] as bool? ?? true,
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'].toString())
          : DateTime.now(),
    );
  }

  Future<void> _saveToken(String token) async {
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

  Future<void> _clearToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_authTokenKey);
    } catch (_) {}
  }
}
