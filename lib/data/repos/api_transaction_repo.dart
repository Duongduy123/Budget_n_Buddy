import '../../core/constants/api_constants.dart';
import '../../core/services/api_client.dart';
import '../../core/services/financial_api.dart';
import '../../core/utils/api_fields.dart';
import '../../core/utils/vnd_amount.dart';
import '../../domain/entities/transaction.dart';
import '../../domain/repos/transaction_repo.dart';

/// Production-ready API-backed implementation of TransactionRepo.
/// Connects to the Spring Boot Java Backend with real data (no silent mock fallback).
class ApiTransactionRepo implements TransactionRepo {
  final FinancialApi _client;

  ApiTransactionRepo({ApiClient? client}) : _client = FinancialApi(client ?? ApiClient());

  @override
  Future<List<Transaction>> getTransactions(int userId) async {
    final data = await _client.get(
      ApiConstants.transactions,
      queryParams: {'userId': userId.toString()},
    );
    return ApiFields.mapList(data, 'transactions').map(Transaction.fromJson).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  @override
  Future<Transaction?> getTransactionById(int id) async {
    final data = await _client.get('${ApiConstants.transactions}/$id');
    if (data == null) return null;
    return Transaction.fromJson(ApiFields.map(data, 'transaction'));
  }

  @override
  Future<Transaction> addTransaction(Transaction transaction) async {
    final body = _toJson(transaction); // validates the amount before any request
    final data = await _client.post(ApiConstants.transactions, body: body);
    return ApiFields.decodeWrite(
      () => Transaction.fromJson(ApiFields.map(data, 'transaction', write: true), write: true),
    );
  }

  @override
  Future<Transaction> updateTransaction(Transaction transaction) async {
    final body = _toJson(transaction);
    final data = await _client.put('${ApiConstants.transactions}/${transaction.id}', body: body);
    return ApiFields.decodeWrite(
      () => Transaction.fromJson(ApiFields.map(data, 'transaction', write: true), write: true),
    );
  }

  @override
  Future<void> deleteTransaction(int id) async {
    await _client.delete('${ApiConstants.transactions}/$id');
  }

  @override
  Future<List<Transaction>> getTransactionsByMonth(
      int userId, int year, int month) async {
    final data = await _client.get(
      ApiConstants.transactions,
      queryParams: {
        'userId': userId.toString(),
        'year': year.toString(),
        'month': month.toString(),
      },
    );
    return ApiFields.mapList(data, 'transactions').map(Transaction.fromJson).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  @override
  Future<List<Transaction>> getTransactionsByDateRange(
      int userId, DateTime start, DateTime end) async {
    final data = await _client.get(
      ApiConstants.transactions,
      queryParams: {
        'userId': userId.toString(),
        'startDate': start.toIso8601String(),
        'endDate': end.toIso8601String(),
      },
    );
    return ApiFields.mapList(data, 'transactions').map(Transaction.fromJson).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  Future<Map<String, dynamic>> _summary(int userId, int year, int month) async {
    final data = await _client.get(
      '${ApiConstants.transactions}/summary',
      queryParams: {
        'userId': userId.toString(),
        'year': year.toString(),
        'month': month.toString(),
      },
    );
    return ApiFields.map(data, 'transaction summary');
  }

  @override
  Future<int> getTotalSpendingForMonth(int userId, int year, int month) async {
    // A missing/malformed total is a data error, never a "real" zero.
    return ApiFields.money(await _summary(userId, year, month), 'totalSpending');
  }

  @override
  Future<Map<int, int>> getSpendingByCategory(
      int userId, int year, int month) async {
    final json = await _summary(userId, year, month);
    final raw = json['categorySpending'];
    if (raw == null) return {}; // documented empty: no spending in the month
    final rawMap = ApiFields.map(raw, 'categorySpending');
    final result = <int, int>{};
    rawMap.forEach((k, v) {
      final catId = int.tryParse(k);
      if (catId == null || catId <= 0) {
        throw ApiDataException('categorySpending key "$k": not a category id');
      }
      result[catId] = ApiFields.money({'v': v}, 'v');
    });
    return result;
  }

  Map<String, dynamic> _toJson(Transaction tx) {
    VndAmount.requireValid(tx.amount, name: 'amount');
    final map = <String, dynamic>{
      'userId': tx.userId,
      'categoryId': tx.categoryId,
      'amount': tx.amount,
      'date': tx.date.toIso8601String(),
      'title': tx.title,
      'note': tx.note,
      'paymentMethod': tx.paymentMethod,
      if (tx.walletId != null) 'walletId': tx.walletId,
      if (tx.tripId != null) 'tripId': tx.tripId,
      if (tx.paidByUserId != null) 'paidByUserId': tx.paidByUserId,
    };
    if (tx.id != null) {
      map['id'] = tx.id;
    }
    return map;
  }
}
