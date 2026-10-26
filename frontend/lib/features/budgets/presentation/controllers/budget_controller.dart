import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../../../../domain/entities/budget.dart';
import '../../../../domain/repos/budget_repo.dart';
import '../../../../domain/usecases/budget_usecases.dart';

enum BudgetLoadState { initial, loading, loaded, error }

class BudgetController extends ChangeNotifier {
  final BudgetRepo _budgetRepo;
  final GetBudgetProgress _getBudgetProgress;

  static const _uuid = Uuid();

  BudgetController(this._budgetRepo, this._getBudgetProgress);

  BudgetLoadState _state = BudgetLoadState.initial;
  List<Budget> _budgets = [];
  BudgetProgress? _currentProgress;
  String? _errorMessage;
  bool _isSubmitting = false;
  DateTime _selectedMonth = DateTime.now();

  BudgetLoadState get state => _state;
  List<Budget> get budgets => _budgets;
  BudgetProgress? get currentProgress => _currentProgress;
  String? get errorMessage => _errorMessage;
  bool get isSubmitting => _isSubmitting;
  DateTime get selectedMonth => _selectedMonth;
  Budget? get currentBudget => _budgets.firstWhere(
        (b) => b.year == _selectedMonth.year && b.month == _selectedMonth.month,
        orElse: () => Budget(
          id: '',
          userId: '',
          year: _selectedMonth.year,
          month: _selectedMonth.month,
          totalLimit: 0,
          createdAt: DateTime.now(),
        ),
      );

  bool get hasCurrentBudget => _budgets.any(
        (b) => b.year == _selectedMonth.year && b.month == _selectedMonth.month && b.id.isNotEmpty,
      );

  Future<void> load(String userId) async {
    _state = BudgetLoadState.loading;
    notifyListeners();
    try {
      _budgets = await _budgetRepo.getBudgets(userId);
      _currentProgress = await _getBudgetProgress(
          userId, _selectedMonth.year, _selectedMonth.month);
      _state = BudgetLoadState.loaded;
    } catch (e) {
      _errorMessage = 'Không thể tải ngân sách. Vui lòng thử lại.';
      _state = BudgetLoadState.error;
    }
    notifyListeners();
  }

  Future<void> refreshProgress(String userId) async {
    try {
      _currentProgress = await _getBudgetProgress(
          userId, _selectedMonth.year, _selectedMonth.month);
      notifyListeners();
    } catch (_) {}
  }

  Future<bool> saveBudget({
    required String userId,
    required int totalLimit,
    required List<CategoryBudgetLimit> categoryLimits,
    String? existingId,
  }) async {
    if (_isSubmitting) return false;
    if (totalLimit <= 0) {
      _errorMessage = 'Ngân sách phải lớn hơn 0';
      notifyListeners();
      return false;
    }
    _isSubmitting = true;
    notifyListeners();
    try {
      final budget = Budget(
        id: existingId ?? _uuid.v4(),
        userId: userId,
        year: _selectedMonth.year,
        month: _selectedMonth.month,
        totalLimit: totalLimit,
        categoryLimits: categoryLimits,
        createdAt: DateTime.now(),
      );

      Budget saved;
      if (existingId != null && existingId.isNotEmpty) {
        saved = await _budgetRepo.updateBudget(budget);
        final idx = _budgets.indexWhere((b) => b.id == saved.id);
        if (idx != -1) _budgets[idx] = saved;
      } else {
        saved = await _budgetRepo.addBudget(budget);
        _budgets.removeWhere((b) => b.year == saved.year && b.month == saved.month);
        _budgets.add(saved);
      }

      _currentProgress = await _getBudgetProgress(
          userId, _selectedMonth.year, _selectedMonth.month);

      _isSubmitting = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = 'Không thể lưu ngân sách. Vui lòng thử lại.';
      _isSubmitting = false;
      notifyListeners();
      return false;
    }
  }

  void selectMonth(DateTime month, String userId) {
    _selectedMonth = month;
    load(userId);
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}
