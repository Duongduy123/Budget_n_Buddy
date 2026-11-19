import 'package:uuid/uuid.dart';
import '../../domain/entities/savings_goal.dart';
import '../../domain/repos/savings_goal_repo.dart';

class MockSavingsGoalRepo implements SavingsGoalRepo {
  static const _uuid = Uuid();
  final List<SavingsGoal> _goals = [
    SavingsGoal(
      id: 'goal-001',
      userId: 'demo_user_001',
      name: 'Quỹ khẩn cấp (3 tháng)',
      targetAmount: 30000000,
      currentAmount: 18500000,
      targetDate: DateTime.now().add(const Duration(days: 180)),
      category: 'Khẩn cấp',
      icon: 'shield',
      color: '#10B981',
      createdAt: DateTime.now().subtract(const Duration(days: 60)),
    ),
    SavingsGoal(
      id: 'goal-002',
      userId: 'demo_user_001',
      name: 'Mua Laptop Mới',
      targetAmount: 25000000,
      currentAmount: 15000000,
      targetDate: DateTime.now().add(const Duration(days: 90)),
      category: 'Thiết bị',
      icon: 'laptop',
      color: '#4F46E5',
      createdAt: DateTime.now().subtract(const Duration(days: 30)),
    ),
    SavingsGoal(
      id: 'goal-003',
      userId: 'demo_user_001',
      name: 'Du lịch Nhật Bản',
      targetAmount: 45000000,
      currentAmount: 8200000,
      targetDate: DateTime.now().add(const Duration(days: 300)),
      category: 'Du lịch',
      icon: 'flight',
      color: '#F59E0B',
      createdAt: DateTime.now().subtract(const Duration(days: 14)),
    ),
  ];

  @override
  Future<List<SavingsGoal>> getGoals(String userId) async {
    return _goals.where((g) => g.userId == userId).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  @override
  Future<SavingsGoal?> getGoalById(String id) async {
    try {
      return _goals.firstWhere((g) => g.id == id);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<SavingsGoal> addGoal(SavingsGoal goal) async {
    final g = goal.id.isEmpty
        ? goal.copyWith(id: _uuid.v4(), createdAt: DateTime.now())
        : goal;
    _goals.add(g);
    return g;
  }

  @override
  Future<SavingsGoal> updateGoal(SavingsGoal goal) async {
    final idx = _goals.indexWhere((g) => g.id == goal.id);
    if (idx == -1) throw Exception('Goal not found: ${goal.id}');
    _goals[idx] = goal;
    return goal;
  }

  @override
  Future<void> deleteGoal(String id) async {
    _goals.removeWhere((g) => g.id == id);
  }

  @override
  Future<SavingsGoal> deposit(String id, int amount) async {
    final idx = _goals.indexWhere((g) => g.id == id);
    if (idx == -1) throw Exception('Goal not found: $id');
    final updated = _goals[idx].copyWith(currentAmount: _goals[idx].currentAmount + amount);
    _goals[idx] = updated;
    return updated;
  }

  @override
  Future<SavingsGoal> withdraw(String id, int amount) async {
    final idx = _goals.indexWhere((g) => g.id == id);
    if (idx == -1) throw Exception('Goal not found: $id');
    final newAmount = (_goals[idx].currentAmount - amount).clamp(0, 100000000000);
    final updated = _goals[idx].copyWith(currentAmount: newAmount);
    _goals[idx] = updated;
    return updated;
  }
}
