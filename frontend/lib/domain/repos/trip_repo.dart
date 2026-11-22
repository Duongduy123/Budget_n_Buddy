import '../entities/trip.dart';
import '../entities/trip_split.dart';

abstract class TripRepo {
  Future<List<Trip>> getTrips(String userId);
  Future<Trip?> getTripById(String id);
  Future<Trip> addTrip(Trip trip);
  Future<Trip> updateTrip(Trip trip);
  Future<void> deleteTrip(String id);
  Future<void> addMember(String tripId, TripMember member);
  Future<void> removeMember(String tripId, String userId);

  // Splitwise extension
  Future<List<TripExpense>> getTripExpenses(String tripId);
  Future<TripExpense> addTripExpense(String tripId, TripExpense expense);
  Future<TripExpense> updateTripExpense(String tripId, TripExpense expense);
  Future<void> deleteTripExpense(String tripId, String expenseId);
  Future<SplitSummary> getSplitSummary(String tripId);
}
