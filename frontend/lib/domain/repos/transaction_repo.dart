import '../entities/transaction.dart';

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
}
