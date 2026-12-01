import '../entities/budget.dart';
import '../entities/expense_allocation.dart';
import '../entities/transaction.dart';
import '../entities/trip.dart';

abstract class TripRepo {
  Future<List<Trip>> getTrips(int userId);
  Future<Trip?> getTripById(int id);
  Future<Trip> addTrip(Trip trip);
  Future<Trip> updateTrip(Trip trip);
  Future<void> deleteTrip(int id);
  /// Adds an existing account by its server-issued [TripMember.userId].
  Future<void> addMember(int tripId, TripMember member);

  /// Adds an existing account by the exact email entered by the user (contract:
  /// POST /{id}/members accepts userId and/or email). No identity is invented.
  Future<void> addMemberByEmail(int tripId, String email);
  Future<void> removeMember(int tripId, int userId);

  // Group budget, membership & transaction operations
  Future<void> updateBudgetLimit(int tripId, int? totalLimit);
  Future<List<TripMember>> getMembers(int tripId);
  Future<List<CategoryBudgetLimit>> getGroupCategoryLimits(int tripId);
  Future<void> setGroupCategoryLimit(int tripId, int categoryId, int limit);
  Future<void> deleteGroupCategoryLimit(int tripId, int categoryId);
  Future<void> attachTransaction(int tripId, int transactionId);
  Future<void> detachTransaction(int tripId, int transactionId);
  Future<void> leaveTrip(int tripId);

  /// All expenses of the event across every member (membership-authorized),
  /// from `GET /api/events/{id}/transactions`.
  ///
  /// Returns `null` when the data source cannot provide event-wide data
  /// (session-local or unavailable source). Callers must not substitute another user's
  /// personal list without disclosing it.
  Future<List<Transaction>?> getEventTransactions(int tripId);

  /// Authoritative per-member summaries, including historical members
  /// (`active == false`), from `GET /api/events/{id}/members/summary`.
  /// Returns `null` when unsupported by the data source.
  Future<List<EventMemberSummary>?> getMemberSummaries(int tripId);

  /// Authoritative spending summary of an Event, addressed by the Event's own
  /// `groupBudgetId` (never the Event id). Null when the source has none.
  Future<EventSummary?> getEventSummary(int groupBudgetId);

  /// Current (non-retired) shares of one Event expense, from the contracted
  /// group endpoint (the expense response itself carries no splits).
  Future<List<ExpenseSplitShare>?> getTransactionSplits(
    int groupBudgetId,
    int transactionId,
  );
}
