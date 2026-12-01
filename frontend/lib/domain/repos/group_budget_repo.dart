import '../entities/budget.dart';
import '../entities/expense_allocation.dart';
import '../entities/group_budget.dart';
import '../entities/transaction.dart';
import '../entities/trip.dart';

/// Canonical GroupBudget access (`/api/group-budgets`). The group id is the
/// financial scope; an Event id is never accepted here.
abstract class GroupBudgetRepo {
  /// Active groups of the authenticated actor. [kind]: STANDALONE (default
  /// contract value), EVENT_LINKED or ALL.
  Future<List<GroupBudget>> list({String kind = 'STANDALONE'});
  Future<GroupBudget> create({
    required String name,
    required String tag,
    int? totalLimit,
  });
  Future<GroupBudget> patch(int id, {String? name, String? tag});

  /// `null` switches to tracking-only (never zero).
  Future<GroupBudget> setBudget(int id, int? totalLimit);

  Future<List<TripMember>> members(int id);
  Future<void> addMemberById(int id, int userId);
  Future<void> addMemberByEmail(int id, String email);
  Future<void> removeMember(int id, int userId);
  Future<void> leave(int id);
  Future<GroupBudget> transferOwnership(int id, int userId);
  Future<void> archive(int id);

  Future<List<CategoryBudgetLimit>> categoryLimits(int id);
  Future<void> setCategoryLimit(int id, int categoryId, int limit);
  Future<void> deleteCategoryLimit(int id, int categoryId);

  Future<List<Transaction>> transactions(int id);
  Future<EventSummary> summary(int id);
  Future<List<EventMemberSummary>> memberSummaries(int id);
  Future<List<ExpenseSplitShare>> splits(int id, int transactionId);
}
