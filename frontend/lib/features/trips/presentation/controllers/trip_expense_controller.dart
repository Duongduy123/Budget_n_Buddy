import 'package:flutter/foundation.dart';
import '../../../../domain/entities/trip_split.dart';
import '../../../../domain/repos/trip_expense_repo.dart';

/// State for the expenses / split bill of one trip at a time.
/// Switching trips wipes the previous trip's data and late responses are discarded.
class TripExpenseController extends ChangeNotifier {
  final TripExpenseRepo _repo;

  TripExpenseController(this._repo);

  int? _tripId;
  List<TripExpense> _expenses = [];
  SplitSummary _summary = SplitSummary.empty;
  bool _isLoading = false;
  String? _errorMessage;
  int _activeRequestId = 0;

  int? get tripId => _tripId;
  List<TripExpense> get expenses => List.unmodifiable(_expenses);
  SplitSummary get summary => _summary;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<void> load(int tripId) async {
    if (_tripId != tripId) {
      _expenses = [];
      _summary = SplitSummary.empty;
    }
    _tripId = tripId;
    _isLoading = true;
    _errorMessage = null;
    final requestId = ++_activeRequestId;
    notifyListeners();

    try {
      final expenses = await _repo.getExpenses(tripId);
      final summary = await _repo.getSplitSummary(tripId);
      if (requestId != _activeRequestId) return;
      _expenses = expenses;
      _summary = summary;
    } catch (e) {
      if (requestId != _activeRequestId) return;
      _errorMessage = 'Không thể tải chi tiêu của chuyến đi.';
    } finally {
      if (requestId == _activeRequestId) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<bool> addExpense(int tripId, TripExpense expense) =>
      _mutate(tripId, () => _repo.addExpense(tripId, expense), 'Không thể thêm khoản chi');

  Future<bool> updateExpense(int tripId, TripExpense expense) =>
      _mutate(tripId, () => _repo.updateExpense(tripId, expense), 'Không thể cập nhật khoản chi');

  Future<bool> deleteExpense(int tripId, int expenseId) =>
      _mutate(tripId, () => _repo.deleteExpense(tripId, expenseId), 'Không thể xóa khoản chi');

  Future<bool> _mutate(int tripId, Future<void> Function() action, String failureMessage) async {
    try {
      await action();
    } catch (e) {
      _errorMessage = '$failureMessage: $e';
      notifyListeners();
      return false;
    }
    await load(tripId);
    return true;
  }

  /// Wipes state on logout / account switch.
  void clear() {
    ++_activeRequestId;
    _tripId = null;
    _expenses = [];
    _summary = SplitSummary.empty;
    _isLoading = false;
    _errorMessage = null;
    notifyListeners();
  }
}
