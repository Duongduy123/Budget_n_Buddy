import '../../core/constants/api_constants.dart';
import '../../core/services/api_client.dart';
import '../../domain/entities/savings_goal.dart';
import '../../domain/repos/savings_goal_repo.dart';

/// Talks to the Spring Boot `/api/savings-goals` endpoints.
/// The backend identifies the user from the session cookie / bearer token, so [userId] is not sent.
class ApiSavingsGoalRepo implements SavingsGoalRepo {
  final ApiClient _client;

  ApiSavingsGoalRepo({ApiClient? client}) : _client = client ?? ApiClient();

  static String get _base => '${ApiConstants.baseUrl}/savings-goals';

  @override
  Future<List<SavingsGoal>> getGoals(int userId) async {
    final list = await _client.get(_base) as List<dynamic>;
    return list.map((json) => SavingsGoal.fromJson(json as Map<String, dynamic>)).toList();
  }

  @override
  Future<SavingsGoal?> getGoalById(int id) async {
    try {
      final json = await _client.get('$_base/$id') as Map<String, dynamic>;
      return SavingsGoal.fromJson(json);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<SavingsGoal> addGoal(SavingsGoal goal) async {
    final json = await _client.post(_base, body: goal.toJson()) as Map<String, dynamic>;
    return SavingsGoal.fromJson(json);
  }

  @override
  Future<SavingsGoal> updateGoal(SavingsGoal goal) async {
    final json = await _client.put('$_base/${goal.id}', body: goal.toJson()) as Map<String, dynamic>;
    return SavingsGoal.fromJson(json);
  }

  @override
  Future<void> deleteGoal(int id) async {
    await _client.delete('$_base/$id');
  }

  @override
  Future<SavingsGoal> deposit(int id, int amount) async {
    final json = await _client.post('$_base/$id/deposit', body: {'amount': amount}) as Map<String, dynamic>;
    return SavingsGoal.fromJson(json);
  }

  @override
  Future<SavingsGoal> withdraw(int id, int amount) async {
    final json = await _client.post('$_base/$id/withdraw', body: {'amount': amount}) as Map<String, dynamic>;
    return SavingsGoal.fromJson(json);
  }
}
