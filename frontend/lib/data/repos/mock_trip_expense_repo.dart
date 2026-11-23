import '../../domain/entities/trip_split.dart';
import '../../domain/repos/trip_expense_repo.dart';
import '../../domain/repos/trip_repo.dart';

/// Pure split-bill computation, identical to the backend's `SplitCalculator`:
/// - an expense is shared among its split members (empty = everyone);
/// - the remainder of a whole-VND division goes one VND at a time to the lowest user ids;
/// - net = paid - share, so all net balances sum to 0;
/// - debts are simplified greedily (largest debtor pays largest creditor).
SplitSummary computeSplitSummary({
  required List<int> memberIds,
  required Map<int, String> names,
  required List<TripExpense> expenses,
}) {
  final paid = <int, int>{for (final id in memberIds) id: 0};
  final share = <int, int>{for (final id in memberIds) id: 0};
  var total = 0;

  for (final e in expenses) {
    total += e.amount;
    paid[e.payerUserId] = (paid[e.payerUserId] ?? 0) + e.amount;
    share.putIfAbsent(e.payerUserId, () => 0);

    final participants = <int>{...e.splitMembers};
    if (participants.isEmpty) participants.addAll(memberIds);
    if (participants.isEmpty) participants.add(e.payerUserId);
    final sorted = participants.toList()..sort();

    final base = e.amount ~/ sorted.length;
    final remainder = e.amount % sorted.length;
    for (var i = 0; i < sorted.length; i++) {
      final part = base + (i < remainder ? 1 : 0);
      share[sorted[i]] = (share[sorted[i]] ?? 0) + part;
      paid.putIfAbsent(sorted[i], () => 0);
    }
  }

  final net = <int, int>{
    for (final id in paid.keys) id: (paid[id] ?? 0) - (share[id] ?? 0),
  };

  final debtors = <MapEntry<int, int>>[];
  final creditors = <MapEntry<int, int>>[];
  net.forEach((id, value) {
    if (value < 0) debtors.add(MapEntry(id, -value));
    if (value > 0) creditors.add(MapEntry(id, value));
  });
  int byAmountDescThenId(MapEntry<int, int> a, MapEntry<int, int> b) =>
      a.value != b.value ? b.value.compareTo(a.value) : a.key.compareTo(b.key);
  debtors.sort(byAmountDescThenId);
  creditors.sort(byAmountDescThenId);

  final debts = <SettlementDebt>[];
  final owed = debtors.map((e) => e.value).toList();
  final due = creditors.map((e) => e.value).toList();
  var d = 0;
  var c = 0;
  while (d < debtors.length && c < creditors.length) {
    final settle = owed[d] < due[c] ? owed[d] : due[c];
    if (settle > 0) {
      final from = debtors[d].key;
      final to = creditors[c].key;
      debts.add(SettlementDebt(
        fromUserId: from,
        fromUserName: names[from] ?? '$from',
        toUserId: to,
        toUserName: names[to] ?? '$to',
        amount: settle,
      ));
    }
    owed[d] -= settle;
    due[c] -= settle;
    if (owed[d] == 0) d++;
    if (due[c] == 0) c++;
  }

  return SplitSummary(
    totalSpent: total,
    paidByUser: paid,
    shareByUser: share,
    netBalanceByUser: net,
    settlementDebts: debts,
  );
}

/// In-memory repository used in demo mode and widget/unit tests.
class MockTripExpenseRepo implements TripExpenseRepo {
  final TripRepo _tripRepo;
  final Map<int, List<TripExpense>> _byTrip = {};
  int _nextId = 1;

  MockTripExpenseRepo({required TripRepo tripRepo}) : _tripRepo = tripRepo;

  @override
  Future<List<TripExpense>> getExpenses(int tripId) async {
    final list = List<TripExpense>.of(_byTrip[tripId] ?? const []);
    list.sort((a, b) => b.date.compareTo(a.date));
    return list;
  }

  @override
  Future<TripExpense> addExpense(int tripId, TripExpense expense) async {
    final saved = expense.copyWith(id: _nextId++, tripId: tripId);
    _byTrip.putIfAbsent(tripId, () => []).add(saved);
    return saved;
  }

  @override
  Future<TripExpense> updateExpense(int tripId, TripExpense expense) async {
    final list = _byTrip[tripId] ?? [];
    final idx = list.indexWhere((e) => e.id == expense.id);
    if (idx == -1) throw Exception('Expense not found: ${expense.id}');
    list[idx] = expense.copyWith(tripId: tripId);
    return list[idx];
  }

  @override
  Future<void> deleteExpense(int tripId, int expenseId) async {
    _byTrip[tripId]?.removeWhere((e) => e.id == expenseId);
  }

  @override
  Future<SplitSummary> getSplitSummary(int tripId) async {
    final trip = await _tripRepo.getTripById(tripId);
    final members = trip?.members ?? const [];
    return computeSplitSummary(
      memberIds: members.map((m) => m.userId).toList(),
      names: {for (final m in members) m.userId: m.name},
      expenses: _byTrip[tripId] ?? const [],
    );
  }
}
