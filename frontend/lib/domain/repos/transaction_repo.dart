import '../entities/transaction.dart';

abstract class TransactionRepo {
  Future<List<Transaction>> getTransactions(String userId);
  Future<Transaction?> getTransactionById(String id);
  Future<Transaction> addTransaction(Transaction transaction);
  Future<Transaction> updateTransaction(Transaction transaction);
  Future<void> deleteTransaction(String id);
  Future<List<Transaction>> getTransactionsByMonth(String userId, int year, int month);
  Future<List<Transaction>> getTransactionsByDateRange(String userId, DateTime start, DateTime end);
  Future<int> getTotalSpendingForMonth(String userId, int year, int month);
  Future<Map<String, int>> getSpendingByCategory(String userId, int year, int month);
}
