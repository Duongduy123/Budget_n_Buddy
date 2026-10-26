import '../entities/budget.dart';

abstract class BudgetRepo {
  Future<List<Budget>> getBudgets(String userId);
  Future<Budget?> getBudgetForMonth(String userId, int year, int month);
  Future<Budget> addBudget(Budget budget);
  Future<Budget> updateBudget(Budget budget);
  Future<void> deleteBudget(String id);
}
