import '../entities/budget.dart';

abstract class BudgetRepo {
  Future<List<Budget>> getBudgets(int userId);
  Future<Budget?> getBudgetForMonth(int userId, int year, int month);
  Future<Budget> addBudget(Budget budget);
  Future<Budget> updateBudget(Budget budget);
  Future<void> deleteBudget(int id);
}
