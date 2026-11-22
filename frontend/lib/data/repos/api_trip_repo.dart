import '../../core/constants/api_constants.dart';
import '../../core/services/api_client.dart';
import '../../domain/entities/trip.dart';
import '../../domain/entities/trip_split.dart';
import '../../domain/repos/trip_repo.dart';

class ApiTripRepo implements TripRepo {
  final ApiClient _client;

  ApiTripRepo({ApiClient? client}) : _client = client ?? ApiClient();

  @override
  Future<List<Trip>> getTrips(String userId) async {
    final list = await _client.get('${ApiConstants.trips}?userId=$userId') as List<dynamic>;
    return list.map((json) => Trip.fromJson(json as Map<String, dynamic>)).toList();
  }

  @override
  Future<Trip?> getTripById(String id) async {
    try {
      final json = await _client.get('${ApiConstants.trips}/$id') as Map<String, dynamic>;
      return Trip.fromJson(json);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<Trip> addTrip(Trip trip) async {
    final json = await _client.post(ApiConstants.trips, body: trip.toJson()) as Map<String, dynamic>;
    return Trip.fromJson(json);
  }

  @override
  Future<Trip> updateTrip(Trip trip) async {
    final json = await _client.put('${ApiConstants.trips}/${trip.id}', body: trip.toJson()) as Map<String, dynamic>;
    return Trip.fromJson(json);
  }

  @override
  Future<void> deleteTrip(String id) async {
    await _client.delete('${ApiConstants.trips}/$id');
  }

  @override
  Future<void> addMember(String tripId, TripMember member) async {
    final trip = await getTripById(tripId);
    if (trip == null) throw Exception('Trip not found: $tripId');
    final updatedMembers = [...trip.members.where((m) => m.userId != member.userId), member];
    await updateTrip(trip.copyWith(members: updatedMembers));
  }

  @override
  Future<void> removeMember(String tripId, String userId) async {
    final trip = await getTripById(tripId);
    if (trip == null) throw Exception('Trip not found: $tripId');
    final updatedMembers = trip.members.where((m) => m.userId != userId).toList();
    await updateTrip(trip.copyWith(members: updatedMembers));
  }

  @override
  Future<List<TripExpense>> getTripExpenses(String tripId) async {
    final list = await _client.get('${ApiConstants.trips}/$tripId/expenses') as List<dynamic>;
    return list.map((json) => TripExpense.fromJson(json as Map<String, dynamic>)).toList();
  }

  @override
  Future<TripExpense> addTripExpense(String tripId, TripExpense expense) async {
    final json = await _client.post('${ApiConstants.trips}/$tripId/expenses', body: expense.toJson()) as Map<String, dynamic>;
    return TripExpense.fromJson(json);
  }

  @override
  Future<TripExpense> updateTripExpense(String tripId, TripExpense expense) async {
    final json = await _client.put('${ApiConstants.trips}/$tripId/expenses/${expense.id}', body: expense.toJson()) as Map<String, dynamic>;
    return TripExpense.fromJson(json);
  }

  @override
  Future<void> deleteTripExpense(String tripId, String expenseId) async {
    await _client.delete('${ApiConstants.trips}/$tripId/expenses/$expenseId');
  }

  @override
  Future<SplitSummary> getSplitSummary(String tripId) async {
    final json = await _client.get('${ApiConstants.trips}/$tripId/split-summary') as Map<String, dynamic>;
    return SplitSummary.fromJson(json);
  }
}
