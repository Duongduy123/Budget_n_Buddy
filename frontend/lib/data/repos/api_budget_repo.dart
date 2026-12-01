import '../../core/constants/api_constants.dart';
import '../../core/services/api_client.dart';
import '../../core/services/financial_api.dart';
import '../../core/utils/api_fields.dart';
import '../../core/utils/vnd_amount.dart';
import '../../domain/entities/budget.dart';
import '../../domain/repos/budget_repo.dart';

/// Production-ready API-backed implementation of BudgetRepo.
/// Connects to the Spring Boot Java Backend with real data (no silent mock fallback).
class ApiBudgetRepo implements BudgetRepo {
  final FinancialApi _client;

  ApiBudgetRepo({ApiClient? client}) : _client = FinancialApi(client ?? ApiClient());

  @override
  Future<List<Budget>> getBudgets(int userId) async {
    final data = await _client.get(
      ApiConstants.budgets,
      queryParams: {'userId': userId.toString()},
    );
    return ApiFields.mapList(data, 'budgets').map(_fromJson).toList()
      ..sort((a, b) => b.monthDate.compareTo(a.monthDate));
  }

  // Identical concurrent reads of the same month share one request (the dashboard and the
  // budget-progress use case both ask on the same screen). Only an in-flight read is shared:
  // the entry is removed on completion and on any budget write, so nothing is cached.
  final Map<String, Future<Budget?>> _inFlightMonth = {};

  @override
  Future<Budget?> getBudgetForMonth(int userId, int year, int month) {
    final key = '$userId:$year:$month';
    final running = _inFlightMonth[key];
    if (running != null) return running;
    final request = _loadBudgetForMonth(userId, year, month);
    _inFlightMonth[key] = request;
    request.whenComplete(() {
      if (identical(_inFlightMonth[key], request)) _inFlightMonth.remove(key);
    }).ignore();
    return request;
  }

  Future<Budget?> _loadBudgetForMonth(int userId, int year, int month) async {
    final data = await _client.get(
      '${ApiConstants.budgets}/month',
      queryParams: {
        'userId': userId.toString(),
        'year': year.toString(),
        'month': month.toString(),
      },
    );
    // 204 (no budget for the month) is documented: null. Anything else must be an object.
    if (data == null) return null;
    return _fromJson(ApiFields.map(data, 'budget'));
  }

  @override
  Future<Budget> addBudget(Budget budget) async {
    final body = _toJson(budget);
    _inFlightMonth.clear();
    final data = await _client.post(ApiConstants.budgets, body: body);
    return ApiFields.decodeWrite(
      () => _fromJson(ApiFields.map(data, 'budget', write: true), write: true),
    );
  }

  @override
  Future<Budget> updateBudget(Budget budget) async {
    final body = _toJson(budget);
    _inFlightMonth.clear();
    final data = await _client.put('${ApiConstants.budgets}/${budget.id}', body: body);
    return ApiFields.decodeWrite(
      () => _fromJson(ApiFields.map(data, 'budget', write: true), write: true),
    );
  }

  @override
  Future<void> deleteBudget(int id) async {
    _inFlightMonth.clear();
    await _client.delete('${ApiConstants.budgets}/$id');
  }

  Budget _fromJson(Map<String, dynamic> json, {bool write = false}) {
    final budgetId = ApiFields.id(json, 'id', write: write);
    // categoryLimits is an optional list: absent/null means no category limits.
    final rawLimits = json['categoryLimits'];
    if (rawLimits != null && rawLimits is! List) {
      throw ApiDataException('categoryLimits: expected a list', writeOutcomeUnknown: write);
    }
    final categoryLimits = <CategoryBudgetLimit>[
      for (final lim in (rawLimits as List? ?? const []))
        () {
          final m = ApiFields.map(lim, 'categoryLimits[]', write: write);
          // Zero is a valid limit; the amount key is limitAmount (alias: limit).
          final key = m.containsKey('limitAmount') ? 'limitAmount' : 'limit';
          return CategoryBudgetLimit(
            budgetId: budgetId,
            categoryId: ApiFields.id(m, 'categoryId', write: write),
            limit: ApiFields.money(m, key, write: write),
          );
        }(),
    ];

    final month = json['month'];
    if (month is! int || month < 1 || month > 12) {
      throw ApiDataException('month: not an integer 1-12', writeOutcomeUnknown: write);
    }
    final year = json['year'];
    if (year is! int || year < 1) {
      throw ApiDataException('year: not a valid year', writeOutcomeUnknown: write);
    }

    return Budget(
      id: budgetId,
      userId: ApiFields.id(json, 'userId', write: write),
      year: year,
      month: month,
      totalLimit: ApiFields.money(json, 'totalLimit', write: write),
      categoryLimits: categoryLimits,
    );
  }

  Map<String, dynamic> _toJson(Budget b) {
    VndAmount.requireValid(b.totalLimit, name: 'totalLimit');
    for (final lim in b.categoryLimits) {
      // Personal category limits must be positive (contract section 3); legacy
      // zero values may still be READ, but are never submitted.
      VndAmount.requireValid(lim.limit, name: 'categoryLimit');
    }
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
    };
    if (b.id != null) {
      map['id'] = b.id;
    }
    return map;
  }
}
