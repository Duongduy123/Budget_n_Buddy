import 'package:flutter/foundation.dart';

import '../../../../domain/entities/budget.dart';
import '../../../../domain/repos/budget_repo.dart';
import '../../../../domain/usecases/budget_usecases.dart';

enum BudgetLoadState { initial, loading, loaded, error }

class BudgetController extends ChangeNotifier {
  final BudgetRepo _budgetRepo;
  final GetBudgetProgress _getBudgetProgress;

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
  Budget? get currentBudget {
    for (final budget in _budgets) {
      if (budget.year == _selectedMonth.year &&
          budget.month == _selectedMonth.month) {
        return budget;
      }
    }
    return null;
  }

  bool get hasCurrentBudget => _budgets.any(
    (b) =>
        b.year == _selectedMonth.year &&
        b.month == _selectedMonth.month &&
        b.id != null &&
        b.id! > 0,
  );

  int _generation = 0;
  int? _currentUserId;
  void clear() {
    ++_generation;
    _currentUserId = null;
    _isSubmitting = false;
    _budgets = [];
    _currentProgress = null;
    _state = BudgetLoadState.initial;
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> load(int userId) async {
    if (_currentUserId != userId) clear();
    _currentUserId = userId;
    final generation = ++_generation;
    _state = BudgetLoadState.loading;
    notifyListeners();
    try {
      final budgets = await _budgetRepo.getBudgets(userId);
      if (generation != _generation) return;
      _budgets = budgets;
      final progress = await _getBudgetProgress(
        userId,
        _selectedMonth.year,
        _selectedMonth.month,
      );
      if (generation != _generation) return;
      _currentProgress = progress;
      _state = BudgetLoadState.loaded;
    } catch (e) {
      if (generation != _generation) return;
      _errorMessage = 'Không thể tải ngân sách. Vui lòng thử lại.';
      _state = BudgetLoadState.error;
    }
    notifyListeners();
  }

  Future<void> refreshProgress(int userId) async {
    final generation = _generation;
    try {
      _currentProgress = await _getBudgetProgress(
        userId,
        _selectedMonth.year,
        _selectedMonth.month,
      );
      if (generation != _generation) return;
      notifyListeners();
    } catch (_) {}
  }

  Future<bool> saveBudget({
    required int userId,
    required int totalLimit,
    required List<CategoryBudgetLimit> categoryLimits,
    int? existingId,
  }) async {
    final generation = _generation;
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
        id: existingId,
        userId: userId,
        year: _selectedMonth.year,
        month: _selectedMonth.month,
        totalLimit: totalLimit,
        categoryLimits: categoryLimits,
        createdAt: DateTime.now(),
      );

      Budget saved;
      if (existingId != null && existingId > 0) {
        saved = await _budgetRepo.updateBudget(budget);
        if (generation != _generation) return false;
        final idx = _budgets.indexWhere((b) => b.id == saved.id);
        if (idx != -1) _budgets[idx] = saved;
      } else {
        saved = await _budgetRepo.addBudget(budget);
        if (generation != _generation) return false;
        _budgets.removeWhere(
          (b) => b.year == saved.year && b.month == saved.month,
        );
        _budgets.add(saved);
      }

      _currentProgress = await _getBudgetProgress(
        userId,
        _selectedMonth.year,
        _selectedMonth.month,
      );
      if (generation != _generation) return false;

      _isSubmitting = false;
      notifyListeners();
      return true;
    } catch (e) {
      if (generation != _generation) return false;
      _errorMessage = 'Không thể lưu ngân sách. Vui lòng thử lại.';
      _isSubmitting = false;
      notifyListeners();
      return false;
    }
  }

  void selectMonth(DateTime month, int userId) {
    _selectedMonth = month;
    load(userId);
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}
