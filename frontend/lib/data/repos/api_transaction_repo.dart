import '../../core/utils/vnd_amount.dart';
import '../../core/constants/api_constants.dart';
import '../../core/services/api_client.dart';
import '../../domain/entities/transaction.dart';
import '../../domain/repos/transaction_repo.dart';

/// Production-ready API-backed implementation of TransactionRepo.
/// Connects to the Spring Boot Java Backend with real data (no silent mock fallback).
class ApiTransactionRepo implements TransactionRepo {
  final ApiClient _client;

  ApiTransactionRepo({ApiClient? client}) : _client = client ?? ApiClient();

  @override
  Future<List<Transaction>> getTransactions(int userId) async {
    final data = await _client.get(
      ApiConstants.transactions,
      queryParams: {'userId': userId.toString()},
    );
    if (data is List) {
      return data
          .map((item) => _fromJson(item as Map<String, dynamic>))
          .toList()
        ..sort((a, b) => b.date.compareTo(a.date));
    }
    return [];
  }

  @override
  Future<Transaction?> getTransactionById(int id) async {
    final data = await _client.get('${ApiConstants.transactions}/$id');
    if (data != null && data is Map<String, dynamic>) {
      return _fromJson(data);
    }
    return null;
  }

  @override
  Future<Transaction> addTransaction(Transaction transaction) async {
    final body = _toJson(transaction);
    final data = await _client.post(ApiConstants.transactions, body: body);
    if (data != null && data is Map<String, dynamic>) {
      return _fromJson(data);
    }
    throw Exception('Không nhận được phản hồi tạo giao dịch từ server.');
  }

  @override
  Future<Transaction> updateTransaction(Transaction transaction) async {
    final body = _toJson(transaction);
    final data = await _client.put(
      '${ApiConstants.transactions}/${transaction.id}',
      body: body,
    );
    if (data != null && data is Map<String, dynamic>) {
      return _fromJson(data);
    }
    throw Exception('Không thể cập nhật giao dịch trên server.');
  }

  @override
  Future<void> deleteTransaction(int id) async {
    await _client.delete('${ApiConstants.transactions}/$id');
  }

  @override
  Future<List<Transaction>> getTransactionsByMonth(
    int userId,
    int year,
    int month,
  ) async {
    final data = await _client.get(
      ApiConstants.transactions,
      queryParams: {
        'userId': userId.toString(),
        'year': year.toString(),
        'month': month.toString(),
      },
    );
    if (data is List) {
      return data
          .map((item) => _fromJson(item as Map<String, dynamic>))
          .toList()
        ..sort((a, b) => b.date.compareTo(a.date));
    }
    return [];
  }

  @override
  Future<List<Transaction>> getTransactionsByDateRange(
    int userId,
    DateTime start,
    DateTime end,
  ) async {
    final data = await _client.get(
      ApiConstants.transactions,
      queryParams: {
        'userId': userId.toString(),
        'startDate': start.toIso8601String(),
        'endDate': end.toIso8601String(),
      },
    );
    if (data is List) {
      return data
          .map((item) => _fromJson(item as Map<String, dynamic>))
          .toList()
        ..sort((a, b) => b.date.compareTo(a.date));
    }
    return [];
  }

  @override
  Future<int> getTotalSpendingForMonth(int userId, int year, int month) async {
    final data = await _client.get(
      '${ApiConstants.transactions}/summary',
      queryParams: {
        'userId': userId.toString(),
        'year': year.toString(),
        'month': month.toString(),
      },
    );
    if (data != null && data['totalSpending'] != null) {
      return readVnd(data['totalSpending']);
    }
    return 0;
  }

  @override
  Future<Map<int, int>> getSpendingByCategory(
    int userId,
    int year,
    int month,
  ) async {
    final data = await _client.get(
      '${ApiConstants.transactions}/summary',
      queryParams: {
        'userId': userId.toString(),
        'year': year.toString(),
        'month': month.toString(),
      },
    );
    if (data != null && data['categorySpending'] != null) {
      final rawMap = data['categorySpending'] as Map<String, dynamic>;
      final result = <int, int>{};
      rawMap.forEach((k, v) {
        final catId = int.tryParse(k.toString());
        if (catId != null && v is num) {
          result[catId] = readVnd(v);
        }
      });
      return result;
    }
    return {};
  }

  Transaction _fromJson(Map<String, dynamic> json) {
    return Transaction(
      id: (json['id'] as num?)?.toInt(),
      userId: (json['userId'] as num).toInt(),
      categoryId: (json['categoryId'] as num).toInt(),
      amount: (json['amount'] == null ? null : readVnd(json['amount'])) ?? 0,
      date: json['date'] != null
          ? DateTime.parse(json['date'].toString())
          : DateTime.now(),
      title: json['title']?.toString() ?? '',
      note: json['note']?.toString(),
      paymentMethod: json['paymentMethod']?.toString(),
      walletId: (json['walletId'] as num?)?.toInt(),
      tripId: (json['tripId'] as num?)?.toInt(),
      paidByUserId: (json['paidByUserId'] as num?)?.toInt(),
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'].toString())
          : DateTime.now(),
      updatedAt: json['updatedAt'] != null
          ? DateTime.parse(json['updatedAt'].toString())
          : null,
    );
  }

  Map<String, dynamic> _toJson(Transaction tx) {
    final map = <String, dynamic>{
      'userId': tx.userId,
      if (tx.participantUserIds != null)
        'participantUserIds': tx.participantUserIds,
      if (tx.participantUserIds != null)
        'splitMode': tx.splitAmounts == null ? 'EQUAL' : 'MANUAL',
      if (tx.splitAmounts != null)
        'splitAmounts': tx.splitAmounts!.map(
          (id, value) => MapEntry(id.toString(), value),
        ),
      'categoryId': tx.categoryId,
      'amount': tx.amount,
      'date': tx.date.toIso8601String(),
      'title': tx.title,
      'note': tx.note,
      'paymentMethod': tx.paymentMethod,
      'walletId': tx.walletId,
      'tripId': tx.tripId,
      if (tx.paidByUserId != null) 'paidByUserId': tx.paidByUserId,
      'createdAt': tx.createdAt.toIso8601String(),
      'updatedAt': tx.updatedAt?.toIso8601String(),
    };
    if (tx.id != null) {
      map['id'] = tx.id;
    }
    return map;
  }
}
