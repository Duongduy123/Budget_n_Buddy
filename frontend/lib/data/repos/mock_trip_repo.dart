import 'package:uuid/uuid.dart';
import '../../core/mock_data.dart';
import '../../domain/entities/trip.dart';
import '../../domain/entities/trip_split.dart';
import '../../domain/repos/trip_repo.dart';

/// Mock implementation of TripRepo.
class MockTripRepo implements TripRepo {
  static const _uuid = Uuid();

  late final List<Trip> _trips;
  final List<TripExpense> _expenses = [
    TripExpense(
      id: 'te-001',
      tripId: 'trip-dalat-2026',
      title: 'Homestay Đà Lạt Villa (3 đêm)',
      amount: 3600000,
      payerUserId: 'demo_user_001',
      payerName: 'Demo User',
      splitMembers: ['demo_user_001', 'test_user_002', 'user_003', 'user_004'],
      date: DateTime.now().subtract(const Duration(days: 4)),
    ),
    TripExpense(
      id: 'te-002',
      tripId: 'trip-dalat-2026',
      title: 'Lẩu gà lá é Tao Ngộ',
      amount: 800000,
      payerUserId: 'test_user_002',
      payerName: 'Nguyễn Văn An',
      splitMembers: ['demo_user_001', 'test_user_002', 'user_003', 'user_004'],
      date: DateTime.now().subtract(const Duration(days: 3)),
    ),
    TripExpense(
      id: 'te-003',
      tripId: 'trip-dalat-2026',
      title: 'Thuê xe máy 4 chiếc (3 ngày)',
      amount: 1800000,
      payerUserId: 'user_003',
      payerName: 'Trần Thị Bình',
      splitMembers: ['demo_user_001', 'test_user_002', 'user_003', 'user_004'],
      date: DateTime.now().subtract(const Duration(days: 3)),
    ),
  ];

  MockTripRepo() {
    _trips = List.from(MockData.seedTrips);
  }

  @override
  Future<List<Trip>> getTrips(String userId) async {
    return _trips
        .where((t) => t.ownerId == userId || t.members.any((m) => m.userId == userId))
        .toList()
      ..sort((a, b) => b.startDate.compareTo(a.startDate));
  }

  @override
  Future<Trip?> getTripById(String id) async {
    try {
      return _trips.firstWhere((t) => t.id == id);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<Trip> addTrip(Trip trip) async {
    final t = trip.id.isEmpty
        ? trip.copyWith(id: _uuid.v4(), createdAt: DateTime.now())
        : trip;
    _trips.add(t);
    return t;
  }

  @override
  Future<Trip> updateTrip(Trip trip) async {
    final idx = _trips.indexWhere((t) => t.id == trip.id);
    if (idx == -1) throw Exception('Trip not found: ${trip.id}');
    _trips[idx] = trip;
    return trip;
  }

  @override
  Future<void> deleteTrip(String id) async {
    _trips.removeWhere((t) => t.id == id);
  }

  @override
  Future<void> addMember(String tripId, TripMember member) async {
    final idx = _trips.indexWhere((t) => t.id == tripId);
    if (idx == -1) throw Exception('Trip not found: $tripId');
    final trip = _trips[idx];
    if (trip.members.any((m) => m.userId == member.userId)) return;
    _trips[idx] = trip.copyWith(members: [...trip.members, member]);
  }

  @override
  Future<void> removeMember(String tripId, String userId) async {
    final idx = _trips.indexWhere((t) => t.id == tripId);
    if (idx == -1) throw Exception('Trip not found: $tripId');
    final trip = _trips[idx];
    _trips[idx] = trip.copyWith(
      members: trip.members.where((m) => m.userId != userId).toList(),
    );
  }

  @override
  Future<List<TripExpense>> getTripExpenses(String tripId) async {
    return _expenses.where((e) => e.tripId == tripId).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  @override
  Future<TripExpense> addTripExpense(String tripId, TripExpense expense) async {
    final exp = expense.id.isEmpty
        ? TripExpense(
            id: _uuid.v4(),
            tripId: tripId,
            title: expense.title,
            amount: expense.amount,
            category: expense.category,
            payerUserId: expense.payerUserId,
            payerName: expense.payerName,
            splitMembers: expense.splitMembers,
            receiptImageBase64: expense.receiptImageBase64,
            date: expense.date,
          )
        : expense;
    _expenses.add(exp);
    return exp;
  }

  @override
  Future<TripExpense> updateTripExpense(String tripId, TripExpense expense) async {
    final idx = _expenses.indexWhere((e) => e.id == expense.id);
    if (idx != -1) {
      _expenses[idx] = expense;
    } else {
      _expenses.add(expense);
    }
    return expense;
  }

  @override
  Future<void> deleteTripExpense(String tripId, String expenseId) async {
    _expenses.removeWhere((e) => e.id == expenseId);
  }

  @override
  Future<SplitSummary> getSplitSummary(String tripId) async {
    final trip = await getTripById(tripId);
    final expenses = await getTripExpenses(tripId);

    final userNames = <String, String>{};
    if (trip != null) {
      for (final m in trip.members) {
        userNames[m.userId] = m.name;
      }
    }

    int totalSpent = 0;
    final paidByUser = <String, int>{};
    final shareByUser = <String, int>{};

    for (final uId in userNames.keys) {
      paidByUser[uId] = 0;
      shareByUser[uId] = 0;
    }

    for (final exp in expenses) {
      totalSpent += exp.amount;
      paidByUser[exp.payerUserId] = (paidByUser[exp.payerUserId] ?? 0) + exp.amount;
      if (!userNames.containsKey(exp.payerUserId)) {
        userNames[exp.payerUserId] = exp.payerName;
      }

      var splits = exp.splitMembers;
      if (splits.isEmpty) {
        splits = userNames.keys.toList();
      }

      if (splits.isNotEmpty) {
        final perPerson = (exp.amount / splits.length).round();
        for (final uId in splits) {
          shareByUser[uId] = (shareByUser[uId] ?? 0) + perPerson;
        }
      }
    }

    final netBalance = <String, int>{};
    for (final uId in userNames.keys) {
      netBalance[uId] = (paidByUser[uId] ?? 0) - (shareByUser[uId] ?? 0);
    }

    // Debt simplification
    final debts = <SettlementDebt>[];
    final debtors = <MapEntry<String, int>>[];
    final creditors = <MapEntry<String, int>>[];

    netBalance.forEach((uId, bal) {
      if (bal < 0) debtors.add(MapEntry(uId, -bal));
      if (bal > 0) creditors.add(MapEntry(uId, bal));
    });

    int dIdx = 0;
    int cIdx = 0;
    while (dIdx < debtors.length && cIdx < creditors.length) {
      final debtor = debtors[dIdx];
      final creditor = creditors[cIdx];

      final settle = debtor.value < creditor.value ? debtor.value : creditor.value;
      if (settle > 0) {
        debts.add(SettlementDebt(
          fromUserId: debtor.key,
          fromUserName: userNames[debtor.key] ?? debtor.key,
          toUserId: creditor.key,
          toUserName: userNames[creditor.key] ?? creditor.key,
          amount: settle,
        ));
      }

      debtors[dIdx] = MapEntry(debtor.key, debtor.value - settle);
      creditors[cIdx] = MapEntry(creditor.key, creditor.value - settle);

      if (debtors[dIdx].value == 0) dIdx++;
      if (creditors[cIdx].value == 0) cIdx++;
    }

    return SplitSummary(
      totalSpent: totalSpent,
      paidByUser: paidByUser,
      shareByUser: shareByUser,
      netBalanceByUser: netBalance,
      settlementDebts: debts,
    );
  }
}
