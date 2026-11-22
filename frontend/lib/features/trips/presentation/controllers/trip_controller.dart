import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../../../../domain/entities/trip.dart';
import '../../../../domain/entities/trip_split.dart';
import '../../../../domain/repos/trip_repo.dart';

class TripController extends ChangeNotifier {
  final TripRepo _repo;
  static const _uuid = Uuid();

  TripController(this._repo);

  List<Trip> _trips = [];
  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  // Splitwise & group expense states
  List<TripExpense> _tripExpenses = [];
  SplitSummary? _splitSummary;
  bool _isSplitLoading = false;

  List<Trip> get trips => _trips;
  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;
  List<TripExpense> get tripExpenses => _tripExpenses;
  SplitSummary? get splitSummary => _splitSummary;
  bool get isSplitLoading => _isSplitLoading;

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

  Future<bool> updateTrip(Trip trip) async {
    try {
      final updated = await _repo.updateTrip(trip);
      final idx = _trips.indexWhere((t) => t.id == trip.id);
      if (idx != -1) {
        _trips[idx] = updated;
        notifyListeners();
      }
      return true;
    } catch (e) {
      _errorMessage = 'Không thể cập nhật chuyến đi.';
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

  // --- Splitwise & Group Expenses ---

  Future<void> loadTripExpensesAndSplit(String tripId) async {
    _isSplitLoading = true;
    notifyListeners();
    try {
      _tripExpenses = await _repo.getTripExpenses(tripId);
      _splitSummary = await _repo.getSplitSummary(tripId);
    } catch (e) {
      _errorMessage = 'Không thể tính toán chi phí chia nhóm: $e';
    } finally {
      _isSplitLoading = false;
      notifyListeners();
    }
  }

  Future<bool> addTripExpense(String tripId, TripExpense expense) async {
    try {
      await _repo.addTripExpense(tripId, expense);
      await loadTripExpensesAndSplit(tripId);
      return true;
    } catch (e) {
      _errorMessage = 'Không thể thêm khoản chi tiêu nhóm.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateTripExpense(String tripId, TripExpense expense) async {
    try {
      await _repo.updateTripExpense(tripId, expense);
      await loadTripExpensesAndSplit(tripId);
      return true;
    } catch (e) {
      _errorMessage = 'Không thể cập nhật khoản chi tiêu nhóm.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteTripExpense(String tripId, String expenseId) async {
    try {
      await _repo.deleteTripExpense(tripId, expenseId);
      await loadTripExpensesAndSplit(tripId);
      return true;
    } catch (e) {
      _errorMessage = 'Không thể xóa khoản chi.';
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
