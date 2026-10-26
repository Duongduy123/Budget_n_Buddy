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

  Future<void> load(String userId) async {
    _state = LoadState.loading;
    notifyListeners();
    try {
      final summary = await _getDashboardSummary(
          userId, _selectedMonth.year, _selectedMonth.month);
      final trend = await _getMonthlyTrend(userId, months: 6);
      _summary = summary;
      _monthlyTrend = trend;
      _state = LoadState.loaded;
    } catch (e) {
      _errorMessage = 'Không thể tải dữ liệu. Vui lòng thử lại.';
      _state = LoadState.error;
    }
    notifyListeners();
  }

  void selectMonth(DateTime month, String userId) {
    _selectedMonth = month;
    load(userId);
  }

  void previousMonth(String userId) {
    _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month - 1);
    load(userId);
  }

  void nextMonth(String userId) {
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
