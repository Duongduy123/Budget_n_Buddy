import 'package:flutter/foundation.dart';
import '../../../../domain/entities/savings_goal.dart';
import '../../../../domain/repos/savings_goal_repo.dart';

class SavingsGoalController extends ChangeNotifier {
  final SavingsGoalRepo _repo;

  SavingsGoalController(this._repo);

  List<SavingsGoal> _goals = [];
  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  List<SavingsGoal> get goals => _goals;
  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;

  int get totalSaved => _goals.fold(0, (sum, g) => sum + g.currentAmount);
  int get totalTarget => _goals.fold(0, (sum, g) => sum + g.targetAmount);
  double get overallProgress => totalTarget > 0 ? (totalSaved / totalTarget).clamp(0.0, 1.0) : 0.0;

  Future<void> load(int userId) async {
    _isLoading = true;
    notifyListeners();
    try {
      _goals = await _repo.getGoals(userId);
    } catch (e) {
      _errorMessage = 'Không thể tải danh sách hũ tiết kiệm.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> addGoal(SavingsGoal goal) async {
    _isSubmitting = true;
    notifyListeners();
    try {
      final added = await _repo.addGoal(goal);
      _goals.insert(0, added);
      return true;
    } catch (e) {
      _errorMessage = 'Không thể tạo hũ tiết kiệm: $e';
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<bool> updateGoal(SavingsGoal goal) async {
    _isSubmitting = true;
    notifyListeners();
    try {
      final updated = await _repo.updateGoal(goal);
      final idx = _goals.indexWhere((g) => g.id == goal.id);
      if (idx != -1) {
        _goals[idx] = updated;
      }
      return true;
    } catch (e) {
      _errorMessage = 'Không thể cập nhật hũ tiết kiệm: $e';
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<bool> deleteGoal(int id) async {
    try {
      await _repo.deleteGoal(id);
      _goals.removeWhere((g) => g.id == id);
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = 'Không thể xóa hũ tiết kiệm: $e';
      notifyListeners();
      return false;
    }
  }

  Future<bool> deposit(int id, int amount) async {
    try {
      final updated = await _repo.deposit(id, amount);
      final idx = _goals.indexWhere((g) => g.id == id);
      if (idx != -1) {
        _goals[idx] = updated;
        notifyListeners();
      }
      return true;
    } catch (e) {
      _errorMessage = 'Không thể gửi tiết kiệm: $e';
      notifyListeners();
      return false;
    }
  }

  Future<bool> withdraw(int id, int amount) async {
    try {
      final updated = await _repo.withdraw(id, amount);
      final idx = _goals.indexWhere((g) => g.id == id);
      if (idx != -1) {
        _goals[idx] = updated;
        notifyListeners();
      }
      return true;
    } catch (e) {
      _errorMessage = 'Không thể rút tiết kiệm: $e';
      notifyListeners();
      return false;
    }
  }

  /// Wipes state on logout / account switch so the next user never sees stale goals.
  void clear() {
    _goals = [];
    _errorMessage = null;
    _isLoading = false;
    _isSubmitting = false;
    notifyListeners();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}
