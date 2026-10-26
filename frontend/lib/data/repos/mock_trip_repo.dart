import 'package:uuid/uuid.dart';
import '../../core/mock_data.dart';
import '../../domain/entities/trip.dart';
import '../../domain/repos/trip_repo.dart';

/// Mock implementation of TripRepo.
/// [MOCK] Prototype only. No real backend or collaboration.
class MockTripRepo implements TripRepo {
  static const _uuid = Uuid();

  late final List<Trip> _trips;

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
}
