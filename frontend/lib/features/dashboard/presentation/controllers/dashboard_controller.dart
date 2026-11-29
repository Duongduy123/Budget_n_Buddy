import 'package:flutter/foundation.dart';
import '../../../../domain/usecases/dashboard_usecases.dart';

enum LoadState { initial, loading, loaded, error }

class DashboardController extends ChangeNotifier {
  final GetDashboardSummary _getDashboardSummary;
  final GetMonthlyTrend _getMonthlyTrend;

  DashboardController(this._getDashboardSummary, this._getMonthlyTrend);

  LoadState _state = LoadState.initial;
  DashboardSummary? _summary;
  List<Map<String, dynamic>> _monthlyTrend = [];
  String? _errorMessage;
  DateTime _selectedMonth = DateTime.now();

  LoadState get state => _state;
  DashboardSummary? get summary => _summary;
  List<Map<String, dynamic>> get monthlyTrend => _monthlyTrend;
  String? get errorMessage => _errorMessage;
  DateTime get selectedMonth => _selectedMonth;

  int _generation = 0;
  int? _currentUserId;
  void clear() {
    ++_generation;
    _currentUserId = null;
    _summary = null; _monthlyTrend = []; _state = LoadState.initial;
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> load(int userId) async {
    if (_currentUserId != userId) clear();
    _currentUserId = userId;
    final generation = ++_generation;
    _state = LoadState.loading;
    notifyListeners();
    try {
      final summary = await _getDashboardSummary(
          userId, _selectedMonth.year, _selectedMonth.month);
      final trend = await _getMonthlyTrend(userId, months: 6);
      if (generation != _generation) return;
      _summary = summary;
      _monthlyTrend = trend;
      _state = LoadState.loaded;
    } catch (e) {
      if (generation != _generation) return;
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
