import '../entities/savings_goal.dart';

abstract class SavingsGoalRepo {
  Future<List<SavingsGoal>> getGoals(int userId);
  Future<SavingsGoal?> getGoalById(int id);
  Future<SavingsGoal> addGoal(SavingsGoal goal);
  Future<SavingsGoal> updateGoal(SavingsGoal goal);
  Future<void> deleteGoal(int id);
  Future<SavingsGoal> deposit(int id, int amount);
  Future<SavingsGoal> withdraw(int id, int amount);
}
