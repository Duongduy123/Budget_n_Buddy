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
    final transactions = await _transactionRepo.getTransactionsByMonth(
      userId,
      year,
      month,
    );
    final budget = await _budgetRepo.getBudgetForMonth(userId, year, month);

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
    List<Transaction> transactions,
    int year,
    int month,
  ) {
    final firstDay = DateTime(year, month, 1);
    final nextMonth = DateTime(year, month + 1, 1);

    final weeks = <WeeklySpending>[];
    DateTime weekStart = firstDay;

    while (weekStart.isBefore(nextMonth)) {
      final weekEnd = weekStart.add(const Duration(days: 7));
      final effectiveEnd = weekEnd.isAfter(nextMonth) ? nextMonth : weekEnd;

      final weekTxs = transactions.where(
        (t) => !t.date.isBefore(weekStart) && t.date.isBefore(effectiveEnd),
      );

      final total = weekTxs.fold<int>(0, (sum, t) => sum + t.amount);
      final byCategory = <int, int>{};
      for (final tx in weekTxs) {
        byCategory[tx.categoryId] =
            (byCategory[tx.categoryId] ?? 0) + tx.amount;
      }

      weeks.add(
        WeeklySpending(
          weekStart: weekStart,
          total: total,
          byCategory: byCategory,
        ),
      );

      weekStart = weekStart.add(const Duration(days: 7));
    }

    return weeks;
  }
}

class GetMonthlyTrend {
  final TransactionRepo _transactionRepo;

  GetMonthlyTrend(this._transactionRepo);

  /// Returns spending totals for the last [months] months (oldest first).
  Future<List<Map<String, dynamic>>> call(int userId, {int months = 6}) async {
    final now = DateTime.now();
    final result = <Map<String, dynamic>>[];

    for (int i = months - 1; i >= 0; i--) {
      final date = DateTime(now.year, now.month - i, 1);
      final total = await _transactionRepo.getTotalSpendingForMonth(
        userId,
        date.year,
        date.month,
      );
      result.add({'year': date.year, 'month': date.month, 'total': total});
    }

    return result;
  }
}
