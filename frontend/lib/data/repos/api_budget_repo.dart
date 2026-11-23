import '../../core/constants/api_constants.dart';
import '../../core/services/api_client.dart';
import '../../domain/entities/budget.dart';
import '../../domain/repos/budget_repo.dart';

/// Production-ready API-backed implementation of BudgetRepo.
/// Connects to the Spring Boot Java Backend with real data (no silent mock fallback).
class ApiBudgetRepo implements BudgetRepo {
  final ApiClient _client;

  ApiBudgetRepo({ApiClient? client}) : _client = client ?? ApiClient();

  @override
  Future<List<Budget>> getBudgets(int userId) async {
    final data = await _client.get(
      ApiConstants.budgets,
      queryParams: {'userId': userId.toString()},
    );
    if (data is List) {
      return data.map((item) => _fromJson(item as Map<String, dynamic>)).toList()
        ..sort((a, b) => b.monthDate.compareTo(a.monthDate));
    }
    return [];
  }

  @override
  Future<Budget?> getBudgetForMonth(int userId, int year, int month) async {
    final data = await _client.get(
      '${ApiConstants.budgets}/month',
      queryParams: {
        'userId': userId.toString(),
        'year': year.toString(),
        'month': month.toString(),
      },
    );
    if (data != null && data is Map<String, dynamic>) {
      return _fromJson(data);
    }
    return null;
  }

  @override
  Future<Budget> addBudget(Budget budget) async {
    final body = _toJson(budget);
    final data = await _client.post(ApiConstants.budgets, body: body);
    if (data != null && data is Map<String, dynamic>) {
      return _fromJson(data);
    }
    throw Exception('Không nhận được phản hồi tạo ngân sách từ server.');
  }

  @override
  Future<Budget> updateBudget(Budget budget) async {
    final body = _toJson(budget);
    final data = await _client.put('${ApiConstants.budgets}/${budget.id}', body: body);
    if (data != null && data is Map<String, dynamic>) {
      return _fromJson(data);
    }
    throw Exception('Không thể cập nhật ngân sách trên server.');
  }

  @override
  Future<void> deleteBudget(int id) async {
    await _client.delete('${ApiConstants.budgets}/$id');
  }

  Budget _fromJson(Map<String, dynamic> json) {
    final budgetId = (json['id'] as num?)?.toInt();
    final rawLimits = json['categoryLimits'] as List? ?? [];
    final categoryLimits = rawLimits.map((lim) {
      final m = lim as Map<String, dynamic>;
      return CategoryBudgetLimit(
        budgetId: budgetId,
        categoryId: (m['categoryId'] as num).toInt(),
        limit: (m['limitAmount'] as num?)?.toInt() ?? (m['limit'] as num?)?.toInt() ?? 0,
      );
    }).toList();

    return Budget(
      id: budgetId,
      userId: (json['userId'] as num).toInt(),
      year: (json['year'] as num?)?.toInt() ?? DateTime.now().year,
      month: _parseMonth(json),
      totalLimit: (json['totalLimit'] as num?)?.toInt() ?? 0,
      categoryLimits: categoryLimits,
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'].toString())
          : DateTime.now(),
      updatedAt: json['updatedAt'] != null
          ? DateTime.parse(json['updatedAt'].toString())
          : null,
    );
  }

  /// Backend sends `month` as a date string ("2026-11-01") and also `monthValue` (1-12).
  /// Older/mock payloads may send `month` as a number. Accept all of them.
  int _parseMonth(Map<String, dynamic> json) {
    final mv = json['monthValue'];
    if (mv is num && mv >= 1 && mv <= 12) return mv.toInt();
    final m = json['month'];
    if (m is num) return m.toInt();
    if (m is String) {
      final parsed = DateTime.tryParse(m);
      if (parsed != null) return parsed.month;
      final asInt = int.tryParse(m);
      if (asInt != null) return asInt;
    }
    if (m is List && m.length >= 2 && m[1] is num) return (m[1] as num).toInt();
    return DateTime.now().month;
  }

  Map<String, dynamic> _toJson(Budget b) {
    final map = <String, dynamic>{
      'userId': b.userId,
      'year': b.year,
      'month': b.month,
      'totalLimit': b.totalLimit,
      'categoryLimits': b.categoryLimits
          .map((lim) => {
                'categoryId': lim.categoryId,
                'limitAmount': lim.limit,
              })
          .toList(),
      'createdAt': b.createdAt.toIso8601String(),
      'updatedAt': b.updatedAt?.toIso8601String(),
    };
    if (b.id != null) {
      map['id'] = b.id;
    }
    return map;
  }
}
