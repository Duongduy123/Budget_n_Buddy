import '../entities/trip_split.dart';

/// Trip expenses, split bill and settlement. Kept separate from [TripRepo] so the existing
/// trip / group-budget contract is not changed.
abstract class TripExpenseRepo {
  Future<List<TripExpense>> getExpenses(int tripId);
  Future<TripExpense> addExpense(int tripId, TripExpense expense);
  Future<TripExpense> updateExpense(int tripId, TripExpense expense);
  Future<void> deleteExpense(int tripId, int expenseId);
  Future<SplitSummary> getSplitSummary(int tripId);
}
