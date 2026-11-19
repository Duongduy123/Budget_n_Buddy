import '../entities/savings_goal.dart';

abstract class SavingsGoalRepo {
  Future<List<SavingsGoal>> getGoals(String userId);
  Future<SavingsGoal?> getGoalById(String id);
  Future<SavingsGoal> addGoal(SavingsGoal goal);
  Future<SavingsGoal> updateGoal(SavingsGoal goal);
  Future<void> deleteGoal(String id);
  Future<SavingsGoal> deposit(String id, int amount);
  Future<SavingsGoal> withdraw(String id, int amount);
}
