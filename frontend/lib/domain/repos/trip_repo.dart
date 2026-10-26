import '../entities/trip.dart';

abstract class TripRepo {
  Future<List<Trip>> getTrips(String userId);
  Future<Trip?> getTripById(String id);
  Future<Trip> addTrip(Trip trip);
  Future<Trip> updateTrip(Trip trip);
  Future<void> deleteTrip(String id);
  Future<void> addMember(String tripId, TripMember member);
  Future<void> removeMember(String tripId, String userId);
}
