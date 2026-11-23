import '../../domain/entities/savings_goal.dart';
import '../../domain/repos/savings_goal_repo.dart';

/// In-memory repository used in demo mode and widget tests.
class MockSavingsGoalRepo implements SavingsGoalRepo {
  int _nextId = 4;

  final List<SavingsGoal> _goals = [
    SavingsGoal(
      id: 1,
      userId: 1,
      name: 'Quỹ khẩn cấp',
      targetAmount: 30000000,
      currentAmount: 12000000,
      category: 'Khẩn cấp',
      icon: 'savings',
      color: '#10B981',
      createdAt: DateTime(2026, 1, 1),
    ),
    SavingsGoal(
      id: 2,
      userId: 1,
      name: 'Du lịch Đà Lạt',
      targetAmount: 8000000,
      currentAmount: 3500000,
      category: 'Du lịch',
      icon: 'flight',
      color: '#3B82F6',
      createdAt: DateTime(2026, 2, 1),
    ),
    SavingsGoal(
      id: 3,
      userId: 1,
      name: 'Laptop mới',
      targetAmount: 25000000,
      currentAmount: 5000000,
      category: 'Thiết bị',
      icon: 'laptop',
      color: '#8B5CF6',
      createdAt: DateTime(2026, 3, 1),
    ),
  ];

  @override
  Future<List<SavingsGoal>> getGoals(int userId) async => List.of(_goals);

  @override
  Future<SavingsGoal?> getGoalById(int id) async {
    final idx = _goals.indexWhere((g) => g.id == id);
    return idx == -1 ? null : _goals[idx];
  }

  @override
  Future<SavingsGoal> addGoal(SavingsGoal goal) async {
    final saved = goal.copyWith(id: _nextId++, createdAt: DateTime.now());
    _goals.insert(0, saved);
    return saved;
  }

  @override
  Future<SavingsGoal> updateGoal(SavingsGoal goal) async {
    final idx = _goals.indexWhere((g) => g.id == goal.id);
    if (idx == -1) throw Exception('Goal not found: ${goal.id}');
    _goals[idx] = goal;
    return goal;
  }

  @override
  Future<void> deleteGoal(int id) async {
    _goals.removeWhere((g) => g.id == id);
  }

  @override
  Future<SavingsGoal> deposit(int id, int amount) async {
    if (amount <= 0) throw Exception('Amount must be positive');
    final idx = _goals.indexWhere((g) => g.id == id);
    if (idx == -1) throw Exception('Goal not found: $id');
    final updated = _goals[idx].copyWith(currentAmount: _goals[idx].currentAmount + amount);
    _goals[idx] = updated;
    return updated;
  }

  @override
  Future<SavingsGoal> withdraw(int id, int amount) async {
    if (amount <= 0) throw Exception('Amount must be positive');
    final idx = _goals.indexWhere((g) => g.id == id);
    if (idx == -1) throw Exception('Goal not found: $id');
    if (amount > _goals[idx].currentAmount) {
      throw Exception('Cannot withdraw more than the current balance');
    }
    final updated = _goals[idx].copyWith(currentAmount: _goals[idx].currentAmount - amount);
    _goals[idx] = updated;
    return updated;
  }
}
