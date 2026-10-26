import 'package:uuid/uuid.dart';
import '../../core/mock_data.dart';
import '../../domain/entities/transaction.dart';
import '../../domain/repos/transaction_repo.dart';

/// Mock implementation of TransactionRepo.
/// [MOCK] Data is stored in-memory and reset on app restart.
class MockTransactionRepo implements TransactionRepo {
  static const _uuid = Uuid();

  // Mutable in-memory store initialized from seed data
  late final List<Transaction> _transactions;

  MockTransactionRepo() {
    _transactions = List.from(MockData.seedTransactions);
  }

  @override
  Future<List<Transaction>> getTransactions(String userId) async {
    return _transactions
        .where((t) => t.userId == userId)
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  @override
  Future<Transaction?> getTransactionById(String id) async {
    try {
      return _transactions.firstWhere((t) => t.id == id);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<Transaction> addTransaction(Transaction transaction) async {
    final tx = transaction.id.isEmpty
        ? transaction.copyWith(id: _uuid.v4(), createdAt: DateTime.now())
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
  Future<void> deleteTransaction(String id) async {
    _transactions.removeWhere((t) => t.id == id);
  }

  @override
  Future<List<Transaction>> getTransactionsByMonth(
      String userId, int year, int month) async {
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
      String userId, DateTime start, DateTime end) async {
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
      String userId, int year, int month) async {
    return _transactions
        .where((t) =>
            t.userId == userId &&
            t.date.year == year &&
            t.date.month == month)
        .fold<int>(0, (sum, t) => sum + t.amount);
  }

  @override
  Future<Map<String, int>> getSpendingByCategory(
      String userId, int year, int month) async {
    final result = <String, int>{};
    for (final tx in _transactions.where((t) =>
        t.userId == userId &&
        t.date.year == year &&
        t.date.month == month)) {
      result[tx.categoryId] = (result[tx.categoryId] ?? 0) + tx.amount;
    }
    return result;
  }
}
