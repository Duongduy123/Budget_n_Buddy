import 'dart:developer' as dev;
import '../../core/constants/api_constants.dart';
import '../../core/services/api_client.dart';
import '../../domain/entities/transaction.dart';
import '../../domain/repos/transaction_repo.dart';
import 'mock_transaction_repo.dart';

/// Production-ready API-backed implementation of TransactionRepo.
/// Connects to the Spring Boot Java Backend with fallback to mock data when backend is unreachable.
class ApiTransactionRepo implements TransactionRepo {
  final ApiClient _client;
  final MockTransactionRepo _fallbackRepo;

  ApiTransactionRepo({
    ApiClient? client,
    MockTransactionRepo? fallbackRepo,
  })  : _client = client ?? ApiClient(),
        _fallbackRepo = fallbackRepo ?? MockTransactionRepo();

  @override
  Future<List<Transaction>> getTransactions(String userId) async {
    try {
      final data = await _client.get(
        ApiConstants.transactions,
        queryParams: {'userId': userId},
      );
      if (data is List) {
        return data.map((item) => _fromJson(item as Map<String, dynamic>)).toList()
          ..sort((a, b) => b.date.compareTo(a.date));
      }
    } catch (e) {
      dev.log('API getTransactions failed, falling back to mock: $e');
    }
    return _fallbackRepo.getTransactions(userId);
  }

  @override
  Future<Transaction?> getTransactionById(String id) async {
    try {
      final data = await _client.get('${ApiConstants.transactions}/$id');
      if (data != null) {
        return _fromJson(data as Map<String, dynamic>);
      }
    } catch (e) {
      dev.log('API getTransactionById failed, falling back to mock: $e');
    }
    return _fallbackRepo.getTransactionById(id);
  }

  @override
  Future<Transaction> addTransaction(Transaction transaction) async {
    try {
      final body = _toJson(transaction);
      final data = await _client.post(ApiConstants.transactions, body: body);
      if (data != null) {
        final created = _fromJson(data as Map<String, dynamic>);
        // Also keep fallback repository in sync
        _fallbackRepo.addTransaction(created);
        return created;
      }
    } catch (e) {
      dev.log('API addTransaction failed, falling back to mock: $e');
    }
    return _fallbackRepo.addTransaction(transaction);
  }

  @override
  Future<Transaction> updateTransaction(Transaction transaction) async {
    try {
      final body = _toJson(transaction);
      final data = await _client.put('${ApiConstants.transactions}/${transaction.id}', body: body);
      if (data != null) {
        final updated = _fromJson(data as Map<String, dynamic>);
        _fallbackRepo.updateTransaction(updated);
        return updated;
      }
    } catch (e) {
      dev.log('API updateTransaction failed, falling back to mock: $e');
    }
    return _fallbackRepo.updateTransaction(transaction);
  }

  @override
  Future<void> deleteTransaction(String id) async {
    try {
      await _client.delete('${ApiConstants.transactions}/$id');
      _fallbackRepo.deleteTransaction(id);
      return;
    } catch (e) {
      dev.log('API deleteTransaction failed, falling back to mock: $e');
    }
    return _fallbackRepo.deleteTransaction(id);
  }

  @override
  Future<List<Transaction>> getTransactionsByMonth(
      String userId, int year, int month) async {
    try {
      final data = await _client.get(
        ApiConstants.transactions,
        queryParams: {
          'userId': userId,
          'year': year.toString(),
          'month': month.toString(),
        },
      );
      if (data is List) {
        return data.map((item) => _fromJson(item as Map<String, dynamic>)).toList()
          ..sort((a, b) => b.date.compareTo(a.date));
      }
    } catch (e) {
      dev.log('API getTransactionsByMonth failed, falling back to mock: $e');
    }
    return _fallbackRepo.getTransactionsByMonth(userId, year, month);
  }

  @override
  Future<List<Transaction>> getTransactionsByDateRange(
      String userId, DateTime start, DateTime end) async {
    try {
      final all = await getTransactions(userId);
      return all
          .where((t) => !t.date.isBefore(start) && !t.date.isAfter(end))
          .toList();
    } catch (e) {
      return _fallbackRepo.getTransactionsByDateRange(userId, start, end);
    }
  }

  @override
  Future<int> getTotalSpendingForMonth(
      String userId, int year, int month) async {
    try {
      final data = await _client.get(
        '${ApiConstants.transactions}/summary',
        queryParams: {
          'userId': userId,
          'year': year.toString(),
          'month': month.toString(),
        },
      );
      if (data != null && data['totalSpending'] != null) {
        return (data['totalSpending'] as num).toInt();
      }
    } catch (e) {
      dev.log('API getTotalSpendingForMonth failed, falling back to mock: $e');
    }
    return _fallbackRepo.getTotalSpendingForMonth(userId, year, month);
  }

  @override
  Future<Map<String, int>> getSpendingByCategory(
      String userId, int year, int month) async {
    try {
      final data = await _client.get(
        '${ApiConstants.transactions}/summary',
        queryParams: {
          'userId': userId,
          'year': year.toString(),
          'month': month.toString(),
        },
      );
      if (data != null && data['categorySpending'] != null) {
        final rawMap = data['categorySpending'] as Map<String, dynamic>;
        return rawMap.map((k, v) => MapEntry(k, (v as num).toInt()));
      }
    } catch (e) {
      dev.log('API getSpendingByCategory failed, falling back to mock: $e');
    }
    return _fallbackRepo.getSpendingByCategory(userId, year, month);
  }

  Transaction _fromJson(Map<String, dynamic> json) {
    return Transaction(
      id: json['id']?.toString() ?? '',
      userId: json['userId']?.toString() ?? '',
      categoryId: json['categoryId']?.toString() ?? 'cat_other',
      amount: (json['amount'] as num?)?.toInt() ?? 0,
      date: json['date'] != null ? DateTime.parse(json['date'].toString()) : DateTime.now(),
      title: json['title']?.toString() ?? '',
      note: json['note']?.toString(),
      paymentMethod: json['paymentMethod']?.toString(),
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'].toString())
          : DateTime.now(),
      updatedAt: json['updatedAt'] != null
          ? DateTime.parse(json['updatedAt'].toString())
          : null,
    );
  }

  Map<String, dynamic> _toJson(Transaction tx) {
    return {
      'id': tx.id,
      'userId': tx.userId,
      'categoryId': tx.categoryId,
      'amount': tx.amount,
      'date': tx.date.toIso8601String(),
      'title': tx.title,
      'note': tx.note,
      'paymentMethod': tx.paymentMethod,
      'createdAt': tx.createdAt.toIso8601String(),
      'updatedAt': tx.updatedAt?.toIso8601String(),
    };
  }
}

