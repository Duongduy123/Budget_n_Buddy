import 'mock_data.dart';
import 'package:budget_buddy/domain/entities/user.dart';
import 'package:budget_buddy/domain/repos/auth_repo.dart';

/// Mock implementation of AuthRepo.
/// [MOCK] No real authentication. Not for production use.
class MockAuthRepo implements AuthRepo {
  int _nextUserId = 100;

  // In-memory registered users (extends seed data with runtime registrations)
  final Map<String, Map<String, dynamic>> _users = {
    ...MockData.registeredUsers,
  };

  User? _currentUser;

  @override
  Future<User?> getCurrentUser() async {
    return _currentUser;
  }

  @override
  Future<User?> login(String email, String password) async {
    await Future.delayed(const Duration(milliseconds: 800));
    final entry = _users[email.toLowerCase()];
    if (entry == null) return null;
    if (entry['password'] != password) return null;
    _currentUser = entry['user'] as User;
    return _currentUser;
  }

  @override
  Future<User?> register(String name, String email, String password) async {
    await Future.delayed(const Duration(milliseconds: 800));
    final emailLower = email.toLowerCase();
    if (_users.containsKey(emailLower)) return null; // Email already taken
    final user = User(
      id: _nextUserId++,
      name: name,
      email: email,
      createdAt: DateTime.now(),
    );
    _users[emailLower] = {'password': password, 'user': user};
    _currentUser = user;
    return user;
  }

  @override
  Future<LogoutRemoteOutcome> logout({String? deviceToken}) async {
    _currentUser = null;
    return LogoutRemoteOutcome.notAttempted;
  }

  @override
  void invalidatePendingAuth() {}

  @override
  Future<User> updateProfile(User user) async {
    await Future.delayed(const Duration(milliseconds: 400));
    _currentUser = user;
    // Update in users map if exists
    for (final entry in _users.entries) {
      if ((entry.value['user'] as User).id == user.id) {
        _users[entry.key] = {...entry.value, 'user': user};
        break;
      }
    }
    return user;
  }
}
