import 'package:budget_buddy/domain/entities/budget.dart';
import 'package:budget_buddy/domain/entities/expense_allocation.dart';
import 'package:budget_buddy/domain/entities/group_budget.dart';
import 'package:budget_buddy/domain/entities/transaction.dart';
import 'package:budget_buddy/domain/entities/trip.dart';
import 'package:budget_buddy/domain/repos/group_budget_repo.dart';

/// Test-only in-memory [GroupBudgetRepo] with injectable failures. Errors use
/// the same text shape as the real client (`API Error [status]: {json}`).
class FakeGroupBudgetRepo implements GroupBudgetRepo {
  List<GroupBudget> groups;
  final Map<int, List<TripMember>> memberLists;
  List<Transaction> txs;
  EventSummary? summaryValue;
  List<EventMemberSummary> memberSummaryList;

  Object? listError;
  Object? txError;
  Object? summaryError;
  Object? archiveError;
  Object? createError;
  Object? membersError;

  /// userId -> error raised by addMemberById (per member outcome tests).
  final Map<int, Object> addErrors = {};
  final List<String> calls = [];
  final List<({int group, int user})> adds = [];
  List<GroupBudget> createdAfter = [];
  Duration listDelay = Duration.zero;

  FakeGroupBudgetRepo({
    this.groups = const [],
    Map<int, List<TripMember>>? members,
    this.txs = const [],
    this.summaryValue,
    this.memberSummaryList = const [],
  }) : memberLists = members ?? {};

  static Exception api(int status, String code, [String? message]) =>
      Exception(
        'API Error [$status]: {"status":$status,"code":"$code","message":"${message ?? code}"}',
      );

  @override
  Future<List<GroupBudget>> list({String kind = 'STANDALONE'}) async {
    calls.add('list:$kind');
    if (listDelay > Duration.zero) await Future.delayed(listDelay);
    if (listError != null) throw listError!;
    return [
      for (final g in groups)
        if (kind == 'ALL' ||
            (kind == 'STANDALONE' && g.isStandalone) ||
            (kind == 'EVENT_LINKED' && g.isEventLinked))
          g,
    ];
  }

  @override
  Future<GroupBudget> create({
    required String name,
    required String tag,
    int? totalLimit,
  }) async {
    calls.add('create:$name:$tag:$totalLimit');
    if (createError != null) throw createError!;
    final g = GroupBudget(
      id: 900 + groups.length,
      name: name,
      tag: tag,
      ownerId: 1,
      totalLimit: totalLimit,
      actorRole: 'OWNER',
    );
    groups = [...groups, g];
    return g;
  }

  @override
  Future<GroupBudget> patch(int id, {String? name, String? tag}) async {
    calls.add('patch:$id');
    final g = groups.firstWhere((x) => x.id == id);
    final u = g.copyWith(name: name, tag: tag);
    groups = [for (final x in groups) x.id == id ? u : x];
    return u;
  }

  @override
  Future<GroupBudget> setBudget(int id, int? totalLimit) async {
    calls.add('budget:$id:$totalLimit');
    final g = groups.firstWhere((x) => x.id == id);
    final u = totalLimit == null
        ? g.copyWith(clearLimit: true)
        : g.copyWith(totalLimit: totalLimit);
    groups = [for (final x in groups) x.id == id ? u : x];
    return u;
  }

  @override
  Future<List<TripMember>> members(int id) async {
    calls.add('members:$id');
    if (membersError != null) throw membersError!;
    return memberLists[id] ?? const [];
  }

  @override
  Future<void> addMemberById(int id, int userId) async {
    calls.add('add:$id:$userId');
    final err = addErrors[userId];
    if (err != null) throw err;
    adds.add((group: id, user: userId));
    memberLists[id] = [
      ...(memberLists[id] ?? const []),
      TripMember(userId: userId, name: 'U$userId', role: 'MEMBER'),
    ];
  }

  @override
  Future<void> addMemberByEmail(int id, String email) async {
    calls.add('addEmail:$id:$email');
  }

  @override
  Future<void> removeMember(int id, int userId) async {
    calls.add('remove:$id:$userId');
  }

  @override
  Future<void> leave(int id) async {
    calls.add('leave:$id');
  }

  @override
  Future<GroupBudget> transferOwnership(int id, int userId) async {
    calls.add('transfer:$id:$userId');
    return groups.firstWhere((x) => x.id == id);
  }

  @override
  Future<void> archive(int id) async {
    calls.add('archive:$id');
    if (archiveError != null) throw archiveError!;
    groups = [for (final g in groups) if (g.id != id) g];
  }

  @override
  Future<List<CategoryBudgetLimit>> categoryLimits(int id) async => const [];

  @override
  Future<void> setCategoryLimit(int id, int categoryId, int limit) async {
    calls.add('catlimit:$id:$categoryId:$limit');
  }

  @override
  Future<void> deleteCategoryLimit(int id, int categoryId) async {
    calls.add('catdel:$id:$categoryId');
  }

  @override
  Future<List<Transaction>> transactions(int id) async {
    calls.add('tx:$id');
    if (txError != null) throw txError!;
    return txs;
  }

  @override
  Future<EventSummary> summary(int id) async {
    calls.add('summary:$id');
    if (summaryError != null) throw summaryError!;
    final spent = txs.fold<int>(0, (a, t) => a + t.amount);
    final limit = groups.where((g) => g.id == id).firstOrNull?.totalLimit;
    return summaryValue ??
        EventSummary(
          groupBudgetId: id,
          totalLimit: limit,
          totalSpent: spent,
          remainingBudget: limit == null ? null : limit - spent,
          activeMemberCount: (memberLists[id] ?? const []).length,
          totalOutstandingDebt: 0,
          unallocatedAmount: 0,
        );
  }

  @override
  Future<List<EventMemberSummary>> memberSummaries(int id) async =>
      memberSummaryList;

  @override
  Future<List<ExpenseSplitShare>> splits(int id, int transactionId) async =>
      const [];
}
