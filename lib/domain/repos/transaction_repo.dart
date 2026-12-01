import '../entities/transaction.dart';

/// One month of the analytics trend: expenses and the budget that was set for
/// THAT month (null when none was set). Expense-only: there is no income.
class MonthlyPoint {
  final int year;
  final int month;
  final int spending;
  final int? budgetLimit;
  const MonthlyPoint({
    required this.year,
    required this.month,
    required this.spending,
    this.budgetLimit,
  });
}

abstract class TransactionRepo {
  Future<List<Transaction>> getTransactions(int userId);
  Future<Transaction?> getTransactionById(int id);
  Future<Transaction> addTransaction(Transaction transaction);
  Future<Transaction> updateTransaction(Transaction transaction);
  Future<void> deleteTransaction(int id);
  Future<List<Transaction>> getTransactionsByMonth(int userId, int year, int month);
  Future<List<Transaction>> getTransactionsByDateRange(int userId, DateTime start, DateTime end);
  Future<int> getTotalSpendingForMonth(int userId, int year, int month);
  Future<Map<int, int>> getSpendingByCategory(int userId, int year, int month);

  /// One request for the last [months] months (oldest first).
  Future<List<MonthlyPoint>> getMonthlyTrend(int userId, {int months = 6});
}
