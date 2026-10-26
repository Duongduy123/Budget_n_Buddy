import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../../../../domain/entities/trip.dart';
import '../../../../domain/repos/trip_repo.dart';

/// [FUTURE SCOPE] Trip controller - mock prototype only.
/// Real collaboration requires a backend.
class TripController extends ChangeNotifier {
  final TripRepo _repo;
  static const _uuid = Uuid();

  TripController(this._repo);

  List<Trip> _trips = [];
  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  List<Trip> get trips => _trips;
  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;

  Future<void> load(String userId) async {
    _isLoading = true;
    notifyListeners();
    try {
      _trips = await _repo.getTrips(userId);
    } catch (e) {
      _errorMessage = 'Không thể tải danh sách chuyến đi.';
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<bool> addTrip({
    required String ownerId,
    String ownerName = 'Bạn',
    required String name,
    required DateTime startDate,
    DateTime? endDate,
    int? budgetLimit,
    String? description,
  }) async {
    if (_isSubmitting) return false;
    _isSubmitting = true;
    notifyListeners();
    try {
      final trip = Trip(
        id: _uuid.v4(),
        name: name,
        ownerId: ownerId,
        startDate: startDate,
        endDate: endDate,
        budgetLimit: budgetLimit,
        description: description,
        members: [TripMember(userId: ownerId, name: ownerName.isNotEmpty ? ownerName : 'Bạn', isOwner: true)],
        createdAt: DateTime.now(),
      );
      final added = await _repo.addTrip(trip);
      _trips.insert(0, added);
      _isSubmitting = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = 'Không thể tạo chuyến đi.';
      _isSubmitting = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteTrip(String tripId) async {
    try {
      await _repo.deleteTrip(tripId);
      _trips.removeWhere((t) => t.id == tripId);
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = 'Không thể xóa chuyến đi.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> addMember(String tripId, TripMember member) async {
    try {
      await _repo.addMember(tripId, member);
      final idx = _trips.indexWhere((t) => t.id == tripId);
      if (idx != -1) {
        final current = _trips[idx];
        if (!current.members.any((m) => m.userId == member.userId)) {
          _trips[idx] = current.copyWith(members: [...current.members, member]);
        }
      }
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = 'Không thể thêm thành viên.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> removeMember(String tripId, String memberUserId) async {
    try {
      await _repo.removeMember(tripId, memberUserId);
      final idx = _trips.indexWhere((t) => t.id == tripId);
      if (idx != -1) {
        final current = _trips[idx];
        _trips[idx] = current.copyWith(
          members: current.members.where((m) => m.userId != memberUserId).toList(),
        );
      }
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = 'Không thể xóa thành viên.';
      notifyListeners();
      return false;
    }
  }

  Trip? findById(String id) {
    try {
      return _trips.firstWhere((t) => t.id == id);
    } catch (_) {
      return null;
    }
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}
