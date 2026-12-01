import 'package:budget_buddy/domain/entities/expense_allocation.dart';
import 'mock_data.dart';
import 'package:budget_buddy/domain/entities/budget.dart';
import 'package:budget_buddy/domain/entities/transaction.dart';
import 'package:budget_buddy/domain/entities/trip.dart';
import 'package:budget_buddy/domain/repos/trip_repo.dart';

/// Mock implementation of TripRepo.
/// [MOCK] Prototype only. No real backend or collaboration.
class MockTripRepo implements TripRepo {
  late final List<Trip> _trips;
  final Map<int, List<CategoryBudgetLimit>> _groupCategoryLimits = {};
  int _nextId = 10;

  MockTripRepo() {
    _trips = List.from(MockData.seedTrips);
  }

  @override
  Future<List<Trip>> getTrips(int userId) async {
    return _trips
        .where((t) => t.ownerId == userId || t.members.any((m) => m.userId == userId))
        .toList()
      ..sort((a, b) => b.startDate.compareTo(a.startDate));
  }

  @override
  Future<Trip?> getTripById(int id) async {
    try {
      return _trips.firstWhere((t) => t.id == id);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<Trip> addTrip(Trip trip) async {
    final t = (trip.id == null || trip.id! <= 0)
        ? trip.copyWith(id: _nextId++, createdAt: DateTime.now())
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
  Future<void> deleteTrip(int id) async {
    _trips.removeWhere((t) => t.id == id);
  }

  @override
  Future<void> addMember(int tripId, TripMember member) async {
    final idx = _trips.indexWhere((t) => t.id == tripId);
    if (idx == -1) throw Exception('Trip not found: $tripId');
    final trip = _trips[idx];
    if (trip.members.any((m) => m.userId == member.userId)) return;
    _trips[idx] = trip.copyWith(members: [...trip.members, member]);
  }

  @override
  Future<void> removeMember(int tripId, int userId) async {
    final idx = _trips.indexWhere((t) => t.id == tripId);
    if (idx == -1) throw Exception('Trip not found: $tripId');
    final trip = _trips[idx];
    _trips[idx] = trip.copyWith(
      members: trip.members.where((m) => m.userId != userId).toList(),
    );
  }

  @override
  Future<void> updateBudgetLimit(int tripId, int? totalLimit) async {
    final idx = _trips.indexWhere((t) => t.id == tripId);
    if (idx == -1) throw Exception('Trip not found: $tripId');
    _trips[idx] = _trips[idx].copyWith(budgetLimit: totalLimit);
  }

  @override
  Future<void> addMemberByEmail(int tripId, String email) async {
    throw UnsupportedError('test fake: no account directory');
  }

  @override
  Future<List<TripMember>> getMembers(int tripId) async {
    final idx = _trips.indexWhere((t) => t.id == tripId);
    if (idx == -1) throw Exception('Trip not found: $tripId');
    return _trips[idx].members;
  }

  @override
  Future<List<CategoryBudgetLimit>> getGroupCategoryLimits(int tripId) async {
    final idx = _trips.indexWhere((t) => t.id == tripId);
    if (idx == -1) throw Exception('Trip not found: $tripId');
    return _groupCategoryLimits[tripId] ?? const [];
  }

  @override
  Future<void> setGroupCategoryLimit(int tripId, int categoryId, int limit) async {
    final idx = _trips.indexWhere((t) => t.id == tripId);
    if (idx == -1) throw Exception('Trip not found: $tripId');
    final list = _groupCategoryLimits.putIfAbsent(tripId, () => []);
    list.removeWhere((l) => l.categoryId == categoryId);
    list.add(CategoryBudgetLimit(budgetId: tripId, categoryId: categoryId, limit: limit));
  }

  @override
  Future<void> deleteGroupCategoryLimit(int tripId, int categoryId) async {
    final idx = _trips.indexWhere((t) => t.id == tripId);
    if (idx == -1) throw Exception('Trip not found: $tripId');
    _groupCategoryLimits[tripId]?.removeWhere((l) => l.categoryId == categoryId);
  }

  @override
  Future<void> attachTransaction(int tripId, int transactionId) async {
    final idx = _trips.indexWhere((t) => t.id == tripId);
    if (idx == -1) throw Exception('Trip not found: $tripId');
  }

  @override
  Future<void> detachTransaction(int tripId, int transactionId) async {
    final idx = _trips.indexWhere((t) => t.id == tripId);
    if (idx == -1) throw Exception('Trip not found: $tripId');
  }

  @override
  Future<void> leaveTrip(int tripId) async {
    final idx = _trips.indexWhere((t) => t.id == tripId);
    if (idx == -1) throw Exception('Trip not found: $tripId');
  }

  /// Mock data has no server-side event ledger: expenses live in the
  /// session-local transaction repo, so event-wide data is not provided.
  @override
  Future<List<Transaction>?> getEventTransactions(int tripId) async => null;

  @override
  Future<List<EventMemberSummary>?> getMemberSummaries(int tripId) async =>
      null;

  @override
  Future<EventSummary?> getEventSummary(int groupBudgetId) async => null;

  @override
  Future<List<ExpenseSplitShare>?> getTransactionSplits(int g, int t) async =>
      null;
}
