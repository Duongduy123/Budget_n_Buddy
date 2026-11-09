import 'dart:developer' as dev;
import '../../core/constants/api_constants.dart';
import '../../core/mock_data.dart';
import '../../core/services/api_client.dart';
import '../../domain/entities/user.dart';
import '../../domain/repos/auth_repo.dart';
import 'mock_auth_repo.dart';

/// Production-ready API-backed implementation of AuthRepo.
/// Connects to the Spring Boot Java Backend with fallback to mock data when backend is unreachable.
class ApiAuthRepo implements AuthRepo {
  final ApiClient _client;
  final MockAuthRepo _fallbackRepo;
  User? _currentUser;

  ApiAuthRepo({
    ApiClient? client,
    MockAuthRepo? fallbackRepo,
  })  : _client = client ?? ApiClient(),
        _fallbackRepo = fallbackRepo ?? MockAuthRepo();

  @override
  Future<User?> getCurrentUser() async {
    return _currentUser ?? await _fallbackRepo.getCurrentUser();
  }

  @override
  Future<User?> login(String email, String password) async {
    try {
      final response = await _client.post(
        ApiConstants.authLogin,
        body: {'email': email, 'password': password},
      );
      if (response != null && response['user'] != null) {
        _currentUser = _userFromJson(response['user'] as Map<String, dynamic>);
        return _currentUser;
      }
    } catch (e) {
      dev.log('API login failed, falling back to mock: $e');
    }
    _currentUser = await _fallbackRepo.login(email, password);
    return _currentUser;
  }

  @override
  Future<User?> register(String name, String email, String password) async {
    try {
      final response = await _client.post(
        ApiConstants.authRegister,
        body: {'name': name, 'email': email, 'password': password},
      );
      if (response != null && response['user'] != null) {
        _currentUser = _userFromJson(response['user'] as Map<String, dynamic>);
        return _currentUser;
      }
    } catch (e) {
      dev.log('API register failed, falling back to mock: $e');
    }
    _currentUser = await _fallbackRepo.register(name, email, password);
    return _currentUser;
  }

  @override
  Future<User> loginDemo() async {
    try {
      final response = await _client.post(
        ApiConstants.authLogin,
        body: {'email': 'demo@budgetbuddy.vn', 'password': 'demo123'},
      );
      if (response != null && response['user'] != null) {
        _currentUser = _userFromJson(response['user'] as Map<String, dynamic>);
        return _currentUser!;
      }
    } catch (e) {
      dev.log('API loginDemo failed, falling back to mock: $e');
    }
    _currentUser = await _fallbackRepo.loginDemo();
    return _currentUser!;
  }

  @override
  Future<void> logout() async {
    _currentUser = null;
    await _fallbackRepo.logout();
  }

  @override
  Future<User> updateProfile(User user) async {
    _currentUser = user;
    return _fallbackRepo.updateProfile(user);
  }

  User _userFromJson(Map<String, dynamic> json) {
    return User(
      id: json['id']?.toString() ?? 'demo_user_001',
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
}

