import 'package:flutter/foundation.dart';
import '../../../../domain/repos/transaction_repo.dart';
import '../../../../domain/usecases/dashboard_usecases.dart';

enum LoadState { initial, loading, loaded, error }

class DashboardController extends ChangeNotifier {
  final GetDashboardSummary _getDashboardSummary;
  final GetMonthlyTrend _getMonthlyTrend;

  DashboardController(this._getDashboardSummary, this._getMonthlyTrend);

  LoadState _state = LoadState.initial;
  DashboardSummary? _summary;
  List<MonthlyPoint> _monthlyTrend = [];
  String? _errorMessage;
  DateTime _selectedMonth = DateTime.now();

  LoadState get state => _state;
  DashboardSummary? get summary => _summary;
  List<MonthlyPoint> get monthlyTrend => _monthlyTrend;
  String? get errorMessage => _errorMessage;
  DateTime get selectedMonth => _selectedMonth;

  /// Account the current data belongs to.
  int? _currentUserId;

  /// Logout barrier. [clear] closes the controller: no load and no mutation
  /// is started until the app re-opens it with [activate] for a signed-in
  /// account. (Epoch checks only discard results; this refuses new work.)
  bool _closed = false;
  bool get isClosed => _closed;

  /// Re-opens the controller for an authenticated account (no notification).
  void activate() => _closed = false;

  /// Account generation (bumped by [clear]) and latest-read-wins sequence.
  int _epoch = 0;
  int _readSeq = 0;

  int? get currentUserId => _currentUserId;

  /// Wipes all account data (logout / account switch) and invalidates pending
  /// reads started for the previous account.
  void clear() {
    _closed = true;
    _epoch++;
    _readSeq++;
    _currentUserId = null;
    _state = LoadState.initial;
    _summary = null;
    _monthlyTrend = [];
    _errorMessage = null;
    _selectedMonth = DateTime.now();
    notifyListeners();
  }

  Future<void> load(int userId) async {
    if (_closed) return;
    if (_currentUserId != userId) {
      // Account switch: nothing of the previous account stays visible.
      _summary = null;
      _monthlyTrend = [];
    }
    _currentUserId = userId;
    final epoch = _epoch;
    final seq = ++_readSeq;
    _state = LoadState.loading;
    notifyListeners();
    try {
      // The month summary and the 6-month trend are independent reads: send
      // both at once (a failure of either is still a failed load).
      final (summary, trend) = await (
        _getDashboardSummary(userId, _selectedMonth.year, _selectedMonth.month),
        _getMonthlyTrend(userId, months: 6),
      ).wait;
      if (epoch != _epoch || seq != _readSeq) return; // stale
      _summary = summary;
      _monthlyTrend = trend;
      _state = LoadState.loaded;
    } catch (e) {
      if (epoch != _epoch || seq != _readSeq) return;
      _errorMessage = 'Không thể tải dữ liệu. Vui lòng thử lại.';
      _state = LoadState.error;
    }
    notifyListeners();
  }

  void selectMonth(DateTime month, int userId) {
    _selectedMonth = month;
    load(userId);
  }

  void previousMonth(int userId) {
    _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month - 1);
    load(userId);
  }

  void nextMonth(int userId) {
    final now = DateTime.now();
    final next = DateTime(_selectedMonth.year, _selectedMonth.month + 1);
    if (!next.isAfter(DateTime(now.year, now.month))) {
      _selectedMonth = next;
      load(userId);
    }
  }

  bool get canGoNext {
    final now = DateTime.now();
    return _selectedMonth.isBefore(DateTime(now.year, now.month));
  }
}
