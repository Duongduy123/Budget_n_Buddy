import '../entities/user.dart';

abstract class AuthRepo {
  Future<User?> login(String email, String password);
  Future<User?> register(String name, String email, String password);
  Future<User> loginDemo();
  Future<void> logout({String? deviceToken});
  Future<User?> getCurrentUser();
  Future<User> updateProfile(User user);
}
