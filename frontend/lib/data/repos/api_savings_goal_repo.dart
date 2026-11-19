import '../../core/constants/api_constants.dart';
import '../../core/services/api_client.dart';
import '../../domain/entities/savings_goal.dart';
import '../../domain/repos/savings_goal_repo.dart';

class ApiSavingsGoalRepo implements SavingsGoalRepo {
  final ApiClient _client;

  ApiSavingsGoalRepo({ApiClient? client}) : _client = client ?? ApiClient();

  @override
  Future<List<SavingsGoal>> getGoals(String userId) async {
    final list = await _client.get('${ApiConstants.savingsGoals}?userId=$userId') as List<dynamic>;
    return list.map((json) => SavingsGoal.fromJson(json as Map<String, dynamic>)).toList();
  }

  @override
  Future<SavingsGoal?> getGoalById(String id) async {
    try {
      final json = await _client.get('${ApiConstants.savingsGoals}/$id') as Map<String, dynamic>;
      return SavingsGoal.fromJson(json);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<SavingsGoal> addGoal(SavingsGoal goal) async {
    final json = await _client.post(ApiConstants.savingsGoals, body: goal.toJson()) as Map<String, dynamic>;
    return SavingsGoal.fromJson(json);
  }

  @override
  Future<SavingsGoal> updateGoal(SavingsGoal goal) async {
    final json = await _client.put('${ApiConstants.savingsGoals}/${goal.id}', body: goal.toJson()) as Map<String, dynamic>;
    return SavingsGoal.fromJson(json);
  }

  @override
  Future<void> deleteGoal(String id) async {
    await _client.delete('${ApiConstants.savingsGoals}/$id');
  }

  @override
  Future<SavingsGoal> deposit(String id, int amount) async {
    final json = await _client.post('${ApiConstants.savingsGoals}/$id/deposit', body: {'amount': amount}) as Map<String, dynamic>;
    return SavingsGoal.fromJson(json);
  }

  @override
  Future<SavingsGoal> withdraw(String id, int amount) async {
    final json = await _client.post('${ApiConstants.savingsGoals}/$id/withdraw', body: {'amount': amount}) as Map<String, dynamic>;
    return SavingsGoal.fromJson(json);
  }
}
