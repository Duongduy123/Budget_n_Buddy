import 'package:uuid/uuid.dart';
import '../../core/mock_data.dart';
import '../../domain/entities/budget.dart';
import '../../domain/repos/budget_repo.dart';

/// Mock implementation of BudgetRepo.
/// [MOCK] Data is stored in-memory and reset on app restart.
class MockBudgetRepo implements BudgetRepo {
  static const _uuid = Uuid();

  late final List<Budget> _budgets;

  MockBudgetRepo() {
    _budgets = List.from(MockData.seedBudgets);
  }

  @override
  Future<List<Budget>> getBudgets(String userId) async {
    return _budgets
        .where((b) => b.userId == userId)
        .toList()
      ..sort((a, b) => b.monthDate.compareTo(a.monthDate));
  }

  @override
  Future<Budget?> getBudgetForMonth(
      String userId, int year, int month) async {
    try {
      return _budgets.firstWhere(
          (b) => b.userId == userId && b.year == year && b.month == month);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<Budget> addBudget(Budget budget) async {
    // Replace existing budget for the same month if exists
    final existing = _budgets.indexWhere(
        (b) => b.userId == budget.userId && b.year == budget.year && b.month == budget.month);
    if (existing != -1) {
      _budgets[existing] = budget;
      return budget;
    }
    final b = budget.id.isEmpty
        ? budget.copyWith(id: _uuid.v4(), createdAt: DateTime.now())
        : budget;
    _budgets.add(b);
    return b;
  }

  @override
  Future<Budget> updateBudget(Budget budget) async {
    final idx = _budgets.indexWhere((b) => b.id == budget.id);
    if (idx == -1) throw Exception('Budget not found: ${budget.id}');
    final updated = budget.copyWith(updatedAt: DateTime.now());
    _budgets[idx] = updated;
    return updated;
  }

  @override
  Future<void> deleteBudget(String id) async {
    _budgets.removeWhere((b) => b.id == id);
  }
}
