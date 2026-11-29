import '../entities/budget.dart';
import '../entities/trip.dart';

abstract class TripRepo {
  Future<List<Trip>> getTrips(int userId);
  Future<Trip?> getTripById(int id);
  Future<Trip> addTrip(Trip trip);
  Future<Trip> updateTrip(Trip trip);
  Future<void> deleteTrip(int id);
  Future<void> addMember(int tripId, TripMember member);

  Future<TripMember> addMemberByEmail(int tripId, String email) =>
      throw UnsupportedError('Email membership requires API');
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
}
