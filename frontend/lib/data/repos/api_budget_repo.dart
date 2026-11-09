import 'dart:developer' as dev;
import '../../core/constants/api_constants.dart';
import '../../core/services/api_client.dart';
import '../../domain/entities/budget.dart';
import '../../domain/repos/budget_repo.dart';
import 'mock_budget_repo.dart';

/// Production-ready API-backed implementation of BudgetRepo.
/// Connects to the Spring Boot Java Backend with fallback to mock data when backend is unreachable.
class ApiBudgetRepo implements BudgetRepo {
  final ApiClient _client;
  final MockBudgetRepo _fallbackRepo;

  ApiBudgetRepo({
    ApiClient? client,
    MockBudgetRepo? fallbackRepo,
  })  : _client = client ?? ApiClient(),
        _fallbackRepo = fallbackRepo ?? MockBudgetRepo();

  @override
  Future<List<Budget>> getBudgets(String userId) async {
    try {
      final data = await _client.get(
        ApiConstants.budgets,
        queryParams: {'userId': userId},
      );
      if (data is List) {
        return data.map((item) => _fromJson(item as Map<String, dynamic>)).toList()
          ..sort((a, b) => b.monthDate.compareTo(a.monthDate));
      }
    } catch (e) {
      dev.log('API getBudgets failed, falling back to mock: $e');
    }
    return _fallbackRepo.getBudgets(userId);
  }

  @override
  Future<Budget?> getBudgetForMonth(String userId, int year, int month) async {
    try {
      final data = await _client.get(
        '${ApiConstants.budgets}/month',
        queryParams: {
          'userId': userId,
          'year': year.toString(),
          'month': month.toString(),
        },
      );
      if (data != null && data is Map<String, dynamic>) {
        return _fromJson(data);
      }
    } catch (e) {
      dev.log('API getBudgetForMonth failed, falling back to mock: $e');
    }
    return _fallbackRepo.getBudgetForMonth(userId, year, month);
  }

  @override
  Future<Budget> addBudget(Budget budget) async {
    try {
      final body = _toJson(budget);
      final data = await _client.post(ApiConstants.budgets, body: body);
      if (data != null) {
        final saved = _fromJson(data as Map<String, dynamic>);
        _fallbackRepo.addBudget(saved);
        return saved;
      }
    } catch (e) {
      dev.log('API addBudget failed, falling back to mock: $e');
    }
    return _fallbackRepo.addBudget(budget);
  }

  @override
  Future<Budget> updateBudget(Budget budget) async {
    try {
      final body = _toJson(budget);
      final data = await _client.put('${ApiConstants.budgets}/${budget.id}', body: body);
      if (data != null) {
        final updated = _fromJson(data as Map<String, dynamic>);
        _fallbackRepo.updateBudget(updated);
        return updated;
      }
    } catch (e) {
      dev.log('API updateBudget failed, falling back to mock: $e');
    }
    return _fallbackRepo.updateBudget(budget);
  }

  @override
  Future<void> deleteBudget(String id) async {
    try {
      await _client.delete('${ApiConstants.budgets}/$id');
      _fallbackRepo.deleteBudget(id);
      return;
    } catch (e) {
      dev.log('API deleteBudget failed, falling back to mock: $e');
    }
    return _fallbackRepo.deleteBudget(id);
  }

  Budget _fromJson(Map<String, dynamic> json) {
    final rawLimits = json['categoryLimits'] as List? ?? [];
    final categoryLimits = rawLimits.map((lim) {
      final m = lim as Map<String, dynamic>;
      return CategoryBudgetLimit(
        budgetId: json['id']?.toString() ?? '',
        categoryId: m['categoryId']?.toString() ?? '',
        limit: (m['limitAmount'] as num?)?.toInt() ?? (m['limit'] as num?)?.toInt() ?? 0,
      );
    }).toList();

    return Budget(
      id: json['id']?.toString() ?? '',
      userId: json['userId']?.toString() ?? '',
      year: (json['year'] as num?)?.toInt() ?? DateTime.now().year,
      month: (json['month'] as num?)?.toInt() ?? DateTime.now().month,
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

  Map<String, dynamic> _toJson(Budget b) {
    return {
      'id': b.id,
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
  }
}
