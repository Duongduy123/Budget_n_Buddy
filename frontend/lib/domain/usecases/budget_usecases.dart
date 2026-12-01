import '../entities/budget.dart';
import '../repos/budget_repo.dart';
import '../repos/transaction_repo.dart';

class CategoryBudgetProgress {
  final int categoryId;
  final int limit;
  final int spent;
  final int percentUsed;

  const CategoryBudgetProgress({
    required this.categoryId,
    required this.limit,
    required this.spent,
    required this.percentUsed,
  });

  int get remaining => limit - spent;
  bool get isExceeded => spent > limit;
  bool get isNearLimit => !isExceeded && percentUsed >= 80;
}

class BudgetProgress {
  final Budget budget;
  final int totalSpent;
  final int percentUsed;
  final List<CategoryBudgetProgress> categoryProgress;

  const BudgetProgress({
    required this.budget,
    required this.totalSpent,
    required this.percentUsed,
    required this.categoryProgress,
  });

  int get remaining => budget.totalLimit - totalSpent;
  bool get isExceeded => totalSpent > budget.totalLimit;
  bool get isNearLimit => !isExceeded && percentUsed >= 80;
}

class GetBudgetProgress {
  final BudgetRepo _budgetRepo;
  final TransactionRepo _transactionRepo;

  GetBudgetProgress(this._budgetRepo, this._transactionRepo);

  Future<BudgetProgress?> call(int userId, int year, int month) async {
    final budget = await _budgetRepo.getBudgetForMonth(userId, year, month);
    if (budget == null) return null;

    // One summary read supplies both the total and the per-category spending.
    final spending = await _transactionRepo.getMonthSpending(userId, year, month);
    final totalSpent = spending.total;
    final categorySpending = spending.byCategory;

    final totalPercent = budget.totalLimit > 0
        ? ((totalSpent / budget.totalLimit) * 100).round().clamp(0, 100)
        : 0;

    final categoryProgress = budget.categoryLimits.map((cl) {
      final spent = categorySpending[cl.categoryId] ?? 0;
      final percent = cl.limit > 0
          ? ((spent / cl.limit) * 100).round().clamp(0, 100)
          : 0;
      return CategoryBudgetProgress(
        categoryId: cl.categoryId,
        limit: cl.limit,
        spent: spent,
        percentUsed: percent,
      );
    }).toList();

    return BudgetProgress(
      budget: budget,
      totalSpent: totalSpent,
      percentUsed: totalPercent,
      categoryProgress: categoryProgress,
    );
  }
}
