import 'package:flutter/foundation.dart';
import '../../../../domain/entities/trip.dart';
import '../../../../domain/repos/trip_repo.dart';

/// Controller for managing Trip and Group Budget state.
/// Supports user scoping, account switching guards, and stale response rejection.
class TripController extends ChangeNotifier {
  final TripRepo _repo;

  TripController(this._repo);

  List<Trip> _trips = [];
  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _errorMessage;
  int? _currentUserId;
  bool _isLoaded = false;

  /// Race-condition guard: increments on every new fetch or clear request.
  /// Asynchronous responses with an outdated requestId are discarded.
  int _activeRequestId = 0;

  List<Trip> get trips => List.unmodifiable(_trips);
  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;
  int? get currentUserId => _currentUserId;
  bool get isLoaded => _isLoaded;

  /// Loads trips for the specified [userId].
  /// On account switch, immediately wipes the previous user's trips.
  Future<void> load(int userId, {bool force = false}) async {
    if (!force && _currentUserId == userId && _isLoaded && !_isLoading) {
      return;
    }

    // Account switch or initial load: wipe immediately
    if (_currentUserId != userId) {
      _trips = [];
      _isLoaded = false;
    }

    _currentUserId = userId;
    _isLoading = true;
    _errorMessage = null;
    final int requestId = ++_activeRequestId;
    notifyListeners();

    try {
      final fetched = await _repo.getTrips(userId);
      if (_activeRequestId != requestId) {
        // Discard stale response
        return;
      }
      _trips = fetched;
      _isLoaded = true;
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      if (_activeRequestId != requestId) {
        return;
      }
      _errorMessage = 'Không thể tải danh sách chuyến đi.';
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Refreshes trips for the currently authenticated user.
  Future<void> refresh() async {
    if (_currentUserId == null) return;
    await load(_currentUserId!, force: true);
  }

  /// Clears trips and resets user state upon logout.
  void clear() {
    ++_activeRequestId;
    _trips = [];
    _currentUserId = null;
    _isLoaded = false;
    _isLoading = false;
    _errorMessage = null;
    notifyListeners();
  }

  Future<bool> addTrip({
    required int ownerId,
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

    if (name.trim().isEmpty) {
      _errorMessage = 'Tên chuyến đi không được để trống.';
      _isSubmitting = false;
      notifyListeners();
      return false;
    }
    if (endDate == null) {
      _errorMessage = 'Ngày kết thúc không được để trống.';
      _isSubmitting = false;
      notifyListeners();
      return false;
    }
    if (endDate.isBefore(startDate)) {
      _errorMessage = 'Ngày kết thúc không thể trước ngày bắt đầu.';
      _isSubmitting = false;
      notifyListeners();
      return false;
    }

    try {
      final trip = Trip(
        id: null,
        name: name.trim(),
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
      _errorMessage = e is ArgumentError ? e.message?.toString() : 'Không thể tạo chuyến đi.';
      _isSubmitting = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateTrip(Trip trip) async {
    if (_isSubmitting) return false;
    _isSubmitting = true;
    notifyListeners();

    if (trip.name.trim().isEmpty) {
      _errorMessage = 'Tên chuyến đi không được để trống.';
      _isSubmitting = false;
      notifyListeners();
      return false;
    }
    if (trip.endDate == null) {
      _errorMessage = 'Ngày kết thúc không được để trống.';
      _isSubmitting = false;
      notifyListeners();
      return false;
    }
    if (trip.endDate!.isBefore(trip.startDate)) {
      _errorMessage = 'Ngày kết thúc không thể trước ngày bắt đầu.';
      _isSubmitting = false;
      notifyListeners();
      return false;
    }

    try {
      final updated = await _repo.updateTrip(trip);
      final idx = _trips.indexWhere((t) => t.id == trip.id);
      if (idx != -1) {
        _trips[idx] = updated;
      }
      _isSubmitting = false;
      notifyListeners();
      return true;
    } catch (e) {
      if (trip.id != null) {
        try {
          final refreshed = await _repo.getTripById(trip.id!);
          if (refreshed != null) {
            final idx = _trips.indexWhere((t) => t.id == trip.id);
            if (idx != -1) {
              _trips[idx] = refreshed;
            }
          }
        } catch (_) {}
      }
      _errorMessage = e.toString().contains('ngân sách thất bại')
          ? e.toString().replaceFirst('Exception: ', '')
          : 'Không thể cập nhật chuyến đi.';
      _isSubmitting = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteTrip(int tripId) async {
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

  Future<bool> addMember(int tripId, TripMember member) async {
    try {
      await _repo.addMember(tripId, member);
      // Reload from the server: the real userId is resolved server-side from the email.
      final refreshed = await _repo.getTripById(tripId);
      final idx = _trips.indexWhere((t) => t.id == tripId);
      if (idx != -1) {
        if (refreshed != null) {
          _trips[idx] = refreshed;
        } else {
          final current = _trips[idx];
          if (!current.members.any((m) => m.userId == member.userId)) {
            _trips[idx] = current.copyWith(members: [...current.members, member]);
          }
        }
      }
      notifyListeners();
      return true;
    } catch (e) {
      final text = e.toString().replaceFirst('Exception: ', '');
      _errorMessage = text.isEmpty ? 'Không thể thêm thành viên.' : 'Không thể thêm thành viên: $text';
      notifyListeners();
      return false;
    }
  }

  Future<bool> removeMember(int tripId, int memberUserId) async {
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

  Future<bool> updateBudgetLimit(int tripId, int? totalLimit) async {
    try {
      await _repo.updateBudgetLimit(tripId, totalLimit);
      final idx = _trips.indexWhere((t) => t.id == tripId);
      if (idx != -1) {
        _trips[idx] = _trips[idx].copyWith(budgetLimit: totalLimit);
      }
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = 'Không thể cập nhật hạn mức chuyến đi.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> attachTransaction(int tripId, int transactionId) async {
    try {
      await _repo.attachTransaction(tripId, transactionId);
      return true;
    } catch (e) {
      _errorMessage = 'Không thể gắn giao dịch vào chuyến đi.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> detachTransaction(int tripId, int transactionId) async {
    try {
      await _repo.detachTransaction(tripId, transactionId);
      return true;
    } catch (e) {
      _errorMessage = 'Không thể tách giao dịch khỏi chuyến đi.';
      notifyListeners();
      return false;
    }
  }

  Trip? findById(int id) {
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
