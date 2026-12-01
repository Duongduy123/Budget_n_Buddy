import '../entities/transaction.dart';
import '../repos/transaction_repo.dart';

class AddTransaction {
  final TransactionRepo _repo;
  AddTransaction(this._repo);
  Future<Transaction> call(Transaction transaction) => _repo.addTransaction(transaction);
}

class UpdateTransaction {
  final TransactionRepo _repo;
  UpdateTransaction(this._repo);
  Future<Transaction> call(Transaction transaction) => _repo.updateTransaction(transaction);
}

class DeleteTransaction {
  final TransactionRepo _repo;
  DeleteTransaction(this._repo);
  Future<void> call(int id) => _repo.deleteTransaction(id);
}

class GetTransactionById {
  final TransactionRepo _repo;
  GetTransactionById(this._repo);
  Future<Transaction?> call(int id) => _repo.getTransactionById(id);
}

class GetTransactions {
  final TransactionRepo _repo;
  GetTransactions(this._repo);
  Future<List<Transaction>> call(int userId) => _repo.getTransactions(userId);
}

class SearchAndFilterTransactions {
  /// Filters transactions by query (title/note) and/or categoryId, applied client-side.
  List<Transaction> call({
    required List<Transaction> transactions,
    String? query,
    int? categoryId,
    DateTime? startDate,
    DateTime? endDate,
    String sortBy = 'date_desc',
  }) {
    var results = transactions.where((t) {
      final matchesQuery = query == null || query.isEmpty ||
          t.title.toLowerCase().contains(query.toLowerCase()) ||
          (t.note?.toLowerCase().contains(query.toLowerCase()) ?? false);
      final matchesCategory =
          categoryId == null || t.categoryId == categoryId;
      final matchesStart = startDate == null || !t.date.isBefore(startDate);
      final matchesEnd = endDate == null || !t.date.isAfter(endDate);
      return matchesQuery && matchesCategory && matchesStart && matchesEnd;
    }).toList();

    switch (sortBy) {
      case 'date_asc':
        results.sort((a, b) => a.date.compareTo(b.date));
        break;
      case 'amount_desc':
        results.sort((a, b) => b.amount.compareTo(a.amount));
        break;
      case 'amount_asc':
        results.sort((a, b) => a.amount.compareTo(b.amount));
        break;
      default: // date_desc
        results.sort((a, b) => b.date.compareTo(a.date));
    }

    return results;
  }
}
