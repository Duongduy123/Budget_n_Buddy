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
  int _generation = 0;

  ApiAuthRepo({ApiClient? client}) : _client = client ?? ApiClient();

  @override
  Future<User?> getCurrentUser() async {
    final generation = _generation;
    if (_currentUser != null) {
      return _currentUser;
    }
    // Restore token from SharedPreferences if client does not have it (e.g. after browser refresh F5)
    if (_client.authToken == null) {
      final savedToken = await _loadSavedToken();
      if (generation != _generation) return null;
      if (savedToken != null && savedToken.isNotEmpty) {
        _client.setAuthToken(savedToken);
      }
    }
    try {
      final response = await _client.get(ApiConstants.authMe);
      if (generation != _generation) return null;
      if (response != null && response is Map<String, dynamic> && response['id'] != null) {
        _currentUser = _userFromJson(response);
        return _currentUser;
      }
    } catch (_) {
      // Session missing or expired -> clear cached token
      if (generation != _generation) return null;
      _client.setAuthToken(null);
      await _clearToken(generation);
    }
    return null;
  }

  @override
  Future<User?> login(String email, String password) async {
    final generation = ++_generation;
    _currentUser = null;
    _client.setAuthToken(null);
    final response = await _client.post(
      ApiConstants.authLogin,
      body: {'email': email, 'password': password},
    );
    if (generation != _generation) return null;
    if (response != null && response['user'] != null) {
      if (response['token'] is String) {
        final token = response['token'] as String;
        _client.setAuthToken(token);
        await _saveToken(token, generation);
        if (generation != _generation) return null;
      }
      _currentUser = _userFromJson(response['user'] as Map<String, dynamic>);
      return _currentUser;
    }
    return null;
  }

  @override
  Future<User?> register(String name, String email, String password) async {
    final generation = ++_generation;
    _currentUser = null;
    _client.setAuthToken(null);
    final response = await _client.post(
      ApiConstants.authRegister,
      body: {'name': name, 'email': email, 'password': password},
    );
    if (generation != _generation) return null;
    if (response != null && response['user'] != null) {
      if (response['token'] is String) {
        final token = response['token'] as String;
        _client.setAuthToken(token);
        await _saveToken(token, generation);
        if (generation != _generation) return null;
      }
      _currentUser = _userFromJson(response['user'] as Map<String, dynamic>);
      return _currentUser;
    }
    return null;
  }

  @override
  Future<User> loginDemo() async {
    throw UnsupportedError('Demo login requires an explicitly injected demo repository');
  }

  @override
  Future<void> logout({String? deviceToken}) async {
    final generation = ++_generation;
    try {
      final uri = (deviceToken != null && deviceToken.trim().isNotEmpty)
          ? '${ApiConstants.authLogout}?deviceToken=${Uri.encodeQueryComponent(deviceToken.trim())}'
          : ApiConstants.authLogout;
      await _client.post(uri).timeout(const Duration(seconds: 3));
    } catch (_) {
      // Local sign-out remains available while the network is unavailable.
    }
    if (generation != _generation) return;
    _client.setAuthToken(null);
    _currentUser = null;
    await _clearToken(generation);
  }

  @override
  Future<User> updateProfile(User user) async {
    final generation = _generation;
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
    if (generation != _generation) throw StateError('Account changed');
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

  Future<void> _saveToken(String token, int generation) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (generation != _generation) return;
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

  Future<void> _clearToken(int generation) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (generation != _generation) return;
      await prefs.remove(_authTokenKey);
    } catch (_) {}
  }
}
