import 'package:uuid/uuid.dart';
import '../../core/mock_data.dart';
import '../../domain/entities/user.dart';
import '../../domain/repos/auth_repo.dart';

/// Mock implementation of AuthRepo.
/// [MOCK] No real authentication. Not for production use.
class MockAuthRepo implements AuthRepo {
  static const _uuid = Uuid();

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
      id: _uuid.v4(),
      name: name,
      email: email,
      createdAt: DateTime.now(),
    );
    _users[emailLower] = {'password': password, 'user': user};
    _currentUser = user;
    return user;
  }

  @override
  Future<User> loginDemo() async {
    await Future.delayed(const Duration(milliseconds: 500));
    _currentUser = MockData.demoUser;
    return _currentUser!;
  }

  @override
  Future<void> logout() async {
    _currentUser = null;
  }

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
