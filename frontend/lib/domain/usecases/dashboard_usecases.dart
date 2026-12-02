import '../entities/transaction.dart';
import '../repos/transaction_repo.dart';
import '../repos/budget_repo.dart';

class WeeklySpending {
  final DateTime weekStart;
  final int total;
  final Map<int, int> byCategory;

  const WeeklySpending({
    required this.weekStart,
    required this.total,
    required this.byCategory,
  });
}

class DashboardSummary {
  final int currentMonthTotal;
  final int? budgetLimit;
  final int budgetUsedPercent;
  final Map<int, int> categoryBreakdown;
  final List<Transaction> recentTransactions;
  final List<WeeklySpending> weeklyData;

  const DashboardSummary({
    required this.currentMonthTotal,
    this.budgetLimit,
    required this.budgetUsedPercent,
    required this.categoryBreakdown,
    required this.recentTransactions,
    required this.weeklyData,
  });

  int get budgetRemaining =>
      budgetLimit != null ? (budgetLimit! - currentMonthTotal) : 0;

  bool get isOverBudget =>
      budgetLimit != null && currentMonthTotal > budgetLimit!;
}

class GetDashboardSummary {
  final TransactionRepo _transactionRepo;
  final BudgetRepo _budgetRepo;

  GetDashboardSummary(this._transactionRepo, this._budgetRepo);

  Future<DashboardSummary> call(int userId, int year, int month) async {
    // Independent reads: sent together, not one after the other.
    final (transactions, budget) = await (
      _transactionRepo.getTransactionsByMonth(userId, year, month),
      _budgetRepo.getBudgetForMonth(userId, year, month),
    ).wait;

    final totalSpending = transactions.fold<int>(0, (sum, t) => sum + t.amount);
    final categoryBreakdown = <int, int>{};
    for (final tx in transactions) {
      categoryBreakdown[tx.categoryId] =
          (categoryBreakdown[tx.categoryId] ?? 0) + tx.amount;
    }

    final budgetLimit = budget?.totalLimit;
    final budgetUsedPercent = budgetLimit != null && budgetLimit > 0
        ? ((totalSpending / budgetLimit) * 100).round().clamp(0, 100)
        : 0;

    final recent = List<Transaction>.from(transactions)
      ..sort((a, b) => b.date.compareTo(a.date));
    final recentTransactions = recent.take(5).toList();

    // Build weekly spending for the current month (4 or 5 weeks)
    final weeklyData = _buildWeeklyData(transactions, year, month);

    return DashboardSummary(
      currentMonthTotal: totalSpending,
      budgetLimit: budgetLimit,
      budgetUsedPercent: budgetUsedPercent,
      categoryBreakdown: categoryBreakdown,
      recentTransactions: recentTransactions,
      weeklyData: weeklyData,
    );
  }

  List<WeeklySpending> _buildWeeklyData(
      List<Transaction> transactions, int year, int month) {
    // Half-open calendar buckets [start, nextStart): a transaction at any time
    // of the last day of a week or month belongs to that bucket.
    final firstDay = DateTime(year, month, 1);
    final monthEnd = DateTime(year, month + 1, 1);

    final weeks = <WeeklySpending>[];
    DateTime weekStart = firstDay;

    while (weekStart.isBefore(monthEnd)) {
      final nextWeek = DateTime(weekStart.year, weekStart.month, weekStart.day + 7);
      final bucketEnd = nextWeek.isAfter(monthEnd) ? monthEnd : nextWeek;

      final weekTxs = transactions.where((t) =>
          !t.date.isBefore(weekStart) && t.date.isBefore(bucketEnd));

      final total = weekTxs.fold<int>(0, (sum, t) => sum + t.amount);
      final byCategory = <int, int>{};
      for (final tx in weekTxs) {
        byCategory[tx.categoryId] = (byCategory[tx.categoryId] ?? 0) + tx.amount;
      }

      weeks.add(WeeklySpending(
        weekStart: weekStart,
        total: total,
        byCategory: byCategory,
      ));

      weekStart = nextWeek;
    }

    return weeks;
  }
}

class GetMonthlyTrend {
  final TransactionRepo _transactionRepo;

  GetMonthlyTrend(this._transactionRepo);

  /// Expense totals (and each month's own budget, when set) for the last
  /// [months] months, oldest first. One request; no income series exists.
  Future<List<MonthlyPoint>> call(int userId, {int months = 6}) =>
      _transactionRepo.getMonthlyTrend(userId, months: months);
}
