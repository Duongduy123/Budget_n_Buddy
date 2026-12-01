import '../../core/constants/api_constants.dart';
import '../../core/services/api_client.dart';
import '../../core/services/financial_api.dart';
import '../../core/utils/api_fields.dart';
import '../../core/utils/vnd_amount.dart';
import '../../domain/entities/budget.dart';
import '../../domain/entities/expense_allocation.dart';
import '../../domain/entities/group_budget.dart';
import '../../domain/entities/transaction.dart';
import '../../domain/entities/trip.dart';
import '../../domain/repos/group_budget_repo.dart';

/// API-backed [GroupBudgetRepo]. Every read goes through the strict financial
/// response boundary; every write validates exact whole-VND input before any
/// request and decodes the answer as an UNKNOWN write outcome when unusable.
class ApiGroupBudgetRepo implements GroupBudgetRepo {
  final FinancialApi _api;

  ApiGroupBudgetRepo({ApiClient? client})
    : _api = FinancialApi(client ?? ApiClient());

  static void _positive(int v, String name) {
    if (v <= 0) throw ArgumentError('$name must be a positive integer');
  }

  @override
  Future<List<GroupBudget>> list({String kind = 'STANDALONE'}) async {
    if (!const {'STANDALONE', 'EVENT_LINKED', 'ALL'}.contains(kind)) {
      throw ArgumentError.value(kind, 'kind');
    }
    final data = await _api.get(
      ApiConstants.groupBudgets,
      queryParams: {'kind': kind},
    );
    return ApiFields.mapList(data, 'groups').map(GroupBudget.fromJson).toList();
  }

  @override
  Future<GroupBudget> create({
    required String name,
    required String tag,
    int? totalLimit,
  }) async {
    final clean = name.trim();
    if (clean.isEmpty) throw ArgumentError('Tên nhóm không được để trống.');
    if (!GroupTag.values.any((t) => t.code == tag)) {
      throw ArgumentError('Nhãn nhóm không hợp lệ.');
    }
    if (totalLimit != null) {
      VndAmount.requireValid(totalLimit, name: 'totalLimit');
    }
    final data = await _api.post(
      ApiConstants.groupBudgets,
      body: {
        'name': clean,
        'tag': tag,
        'totalLimit': ?totalLimit,
      },
    );
    return ApiFields.decodeWrite(
      () => GroupBudget.fromJson(
        ApiFields.map(data, 'group', write: true),
        write: true,
      ),
    );
  }

  @override
  Future<GroupBudget> patch(int id, {String? name, String? tag}) async {
    _positive(id, 'id');
    if (name == null && tag == null) {
      throw ArgumentError('Cần ít nhất tên hoặc nhãn.');
    }
    if (name != null && name.trim().isEmpty) {
      throw ArgumentError('Tên nhóm không được để trống.');
    }
    if (tag != null && !GroupTag.values.any((t) => t.code == tag)) {
      throw ArgumentError('Nhãn nhóm không hợp lệ.');
    }
    final data = await _api.patch(
      ApiConstants.groupBudget(id),
      body: {'name': ?name?.trim(), 'tag': ?tag},
    );
    return _group(data, id);
  }

  @override
  Future<GroupBudget> setBudget(int id, int? totalLimit) async {
    _positive(id, 'id');
    if (totalLimit != null) {
      VndAmount.requireValid(totalLimit, name: 'totalLimit');
    }
    final data = await _api.put(
      ApiConstants.groupBudgetLimit(id),
      body: {'totalLimit': totalLimit},
    );
    return _group(data, id);
  }

  GroupBudget _group(Object? data, int expectedId) => ApiFields.decodeWrite(() {
    final g = GroupBudget.fromJson(
      ApiFields.map(data, 'group', write: true),
      write: true,
    );
    if (g.id != expectedId) {
      throw const ApiDataException(
        'group id in the response does not match the request',
        writeOutcomeUnknown: true,
      );
    }
    return g;
  });

  @override
  Future<List<TripMember>> members(int id) async {
    _positive(id, 'id');
    final data = await _api.get(ApiConstants.groupBudgetMembers(id));
    return ApiFields.mapList(data, 'members').map(TripMember.fromJson).toList();
  }

  @override
  Future<void> addMemberById(int id, int userId) async {
    _positive(id, 'id');
    _positive(userId, 'userId');
    await _api.post(
      ApiConstants.groupBudgetMembers(id),
      body: {'userId': userId},
    );
  }

  @override
  Future<void> addMemberByEmail(int id, String email) async {
    _positive(id, 'id');
    final clean = email.trim();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(clean)) {
      throw ArgumentError.value(email, 'email', 'must be a valid email address');
    }
    await _api.post(
      ApiConstants.groupBudgetMembers(id),
      body: {'email': clean},
    );
  }

  @override
  Future<void> removeMember(int id, int userId) async {
    _positive(id, 'id');
    _positive(userId, 'userId');
    await _api.delete(ApiConstants.groupBudgetMember(id, userId));
  }

  @override
  Future<void> leave(int id) async {
    _positive(id, 'id');
    await _api.post(ApiConstants.groupBudgetLeave(id));
  }

  @override
  Future<GroupBudget> transferOwnership(int id, int userId) async {
    _positive(id, 'id');
    _positive(userId, 'userId');
    final data = await _api.post(
      ApiConstants.groupBudgetTransfer(id),
      body: {'userId': userId},
    );
    return _group(data, id);
  }

  @override
  Future<void> archive(int id) async {
    _positive(id, 'id');
    await _api.delete(ApiConstants.groupBudget(id));
  }

  @override
  Future<List<CategoryBudgetLimit>> categoryLimits(int id) async {
    _positive(id, 'id');
    final data = await _api.get(ApiConstants.groupBudgetCategories(id));
    return [
      for (final m in ApiFields.mapList(data, 'category limits'))
        CategoryBudgetLimit(
          budgetId: ApiFields.optionalId(m, 'groupBudgetId'),
          categoryId: ApiFields.id(m, 'categoryId'),
          limit: ApiFields.money(m, 'limit'),
        ),
    ];
  }

  @override
  Future<void> setCategoryLimit(int id, int categoryId, int limit) async {
    _positive(id, 'id');
    _positive(categoryId, 'categoryId');
    VndAmount.requireValid(limit, name: 'limit');
    await _api.put(
      '${ApiConstants.groupBudgetCategories(id)}/$categoryId',
      body: {'limit': limit},
    );
  }

  @override
  Future<void> deleteCategoryLimit(int id, int categoryId) async {
    _positive(id, 'id');
    _positive(categoryId, 'categoryId');
    await _api.delete('${ApiConstants.groupBudgetCategories(id)}/$categoryId');
  }

  @override
  Future<List<Transaction>> transactions(int id) async {
    _positive(id, 'id');
    final data = await _api.get(ApiConstants.groupBudgetTransactions(id));
    return ApiFields.mapList(
      data,
      'group transactions',
    ).map(Transaction.fromJson).toList();
  }

  @override
  Future<EventSummary> summary(int id) async {
    _positive(id, 'id');
    final data = await _api.get(ApiConstants.groupBudgetSummary(id));
    final s = EventSummary.fromJson(ApiFields.map(data, 'group summary'));
    if (s.groupBudgetId != id) {
      throw const ApiDataException(
        'group id in the summary does not match the request',
      );
    }
    return s;
  }

  @override
  Future<List<EventMemberSummary>> memberSummaries(int id) async {
    _positive(id, 'id');
    final data = await _api.get(ApiConstants.groupBudgetMemberSummary(id));
    return ApiFields.mapList(
      data,
      'member summaries',
    ).map(EventMemberSummary.fromJson).toList();
  }

  @override
  Future<List<ExpenseSplitShare>> splits(int id, int transactionId) async {
    _positive(id, 'id');
    _positive(transactionId, 'transactionId');
    final data = await _api.get(
      ApiConstants.groupTransactionSplits(id, transactionId),
    );
    return [
      for (final j in ApiFields.mapList(data, 'splits'))
        ExpenseSplitShare(
          userId: ApiFields.id(j, 'userId'),
          shareAmount: ApiFields.money(j, 'shareAmount'),
          settled: j['settled'] == true,
        ),
    ];
  }
}
