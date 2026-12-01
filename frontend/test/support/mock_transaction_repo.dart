import 'mock_data.dart';
import 'package:budget_buddy/domain/entities/transaction.dart';
import 'package:budget_buddy/domain/repos/transaction_repo.dart';

/// Mock implementation of TransactionRepo.
/// [MOCK] Data is stored in-memory and reset on app restart.
class MockTransactionRepo implements TransactionRepo {
  late final List<Transaction> _transactions;
  int _nextId = 1000;

  MockTransactionRepo() {
    _transactions = List.from(MockData.seedTransactions);
  }

  @override
  Future<List<Transaction>> getTransactions(int userId) async {
    return _transactions
        .where((t) => t.userId == userId)
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  @override
  Future<Transaction?> getTransactionById(int id) async {
    try {
      return _transactions.firstWhere((t) => t.id == id);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<Transaction> addTransaction(Transaction transaction) async {
    final tx = (transaction.id == null || transaction.id! <= 0)
        ? transaction.copyWith(id: _nextId++, createdAt: DateTime.now())
        : transaction;
    _transactions.add(tx);
    return tx;
  }

  @override
  Future<Transaction> updateTransaction(Transaction transaction) async {
    final idx = _transactions.indexWhere((t) => t.id == transaction.id);
    if (idx == -1) throw Exception('Transaction not found: ${transaction.id}');
    final updated = transaction.copyWith(updatedAt: DateTime.now());
    _transactions[idx] = updated;
    return updated;
  }

  @override
  Future<void> deleteTransaction(int id) async {
    _transactions.removeWhere((t) => t.id == id);
  }

  @override
  Future<List<Transaction>> getTransactionsByMonth(
      int userId, int year, int month) async {
    return _transactions
        .where((t) =>
            t.userId == userId &&
            t.date.year == year &&
            t.date.month == month)
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  @override
  Future<List<Transaction>> getTransactionsByDateRange(
      int userId, DateTime start, DateTime end) async {
    return _transactions
        .where((t) =>
            t.userId == userId &&
            !t.date.isBefore(start) &&
            !t.date.isAfter(end))
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  @override
  Future<int> getTotalSpendingForMonth(
      int userId, int year, int month) async {
    return _transactions
        .where((t) =>
            t.userId == userId &&
            t.date.year == year &&
            t.date.month == month)
        .fold<int>(0, (sum, t) => sum + t.amount);
  }

  @override
  Future<List<MonthlyPoint>> getMonthlyTrend(int userId, {int months = 6}) async {
    final now = DateTime.now();
    final out = <MonthlyPoint>[];
    for (var i = months - 1; i >= 0; i--) {
      final d = DateTime(now.year, now.month - i, 1);
      out.add(
        MonthlyPoint(
          year: d.year,
          month: d.month,
          spending: await getTotalSpendingForMonth(userId, d.year, d.month),
        ),
      );
    }
    return out;
  }

  @override
  Future<({int total, Map<int, int> byCategory})> getMonthSpending(
    int userId,
    int year,
    int month,
  ) async => (
    total: await getTotalSpendingForMonth(userId, year, month),
    byCategory: await getSpendingByCategory(userId, year, month),
  );

  @override
  Future<Map<int, int>> getSpendingByCategory(
      int userId, int year, int month) async {
    final result = <int, int>{};
    for (final tx in _transactions.where((t) =>
        t.userId == userId &&
        t.date.year == year &&
        t.date.month == month)) {
      result[tx.categoryId] = (result[tx.categoryId] ?? 0) + tx.amount;
    }
    return result;
  }
}
