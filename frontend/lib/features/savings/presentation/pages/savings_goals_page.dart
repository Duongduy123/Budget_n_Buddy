import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/formatters.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/budget_progress_bar.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../domain/entities/savings_goal.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../controllers/savings_goal_controller.dart';
import '../widgets/add_goal_sheet.dart';
import '../widgets/deposit_withdraw_dialog.dart';

class SavingsGoalsPage extends StatefulWidget {
  const SavingsGoalsPage({super.key});

  @override
  State<SavingsGoalsPage> createState() => _SavingsGoalsPageState();
}

class _SavingsGoalsPageState extends State<SavingsGoalsPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final user = context.read<AuthController>().user;
      if (user != null) {
        context.read<SavingsGoalController>().load(user.id);
      }
    });
  }

  IconData _getIconData(String icon) {
    switch (icon) {
      case 'shield':
        return Icons.shield_outlined;
      case 'laptop':
        return Icons.laptop_mac_outlined;
      case 'flight':
        return Icons.flight_takeoff_outlined;
      case 'directions_car':
        return Icons.directions_car_outlined;
      case 'shopping_bag':
        return Icons.shopping_bag_outlined;
      default:
        return Icons.savings_outlined;
    }
  }

  Color _parseColor(String hex) {
    try {
      final clean = hex.replaceAll('#', '');
      return Color(int.parse('0xFF$clean'));
    } catch (_) {
      return AppColors.primary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final goalCtrl = context.watch<SavingsGoalController>();
    final authCtrl = context.watch<AuthController>();
    final userId = authCtrl.user?.id ?? 'demo_user_001';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Hũ mục tiêu tiết kiệm'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => goalCtrl.load(userId),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () {
          AddGoalSheet.show(
            context,
            userId: userId,
            onSave: (goal) async {
              final ok = await goalCtrl.addGoal(goal);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(ok ? 'Đã tạo hũ tiết kiệm mới' : 'Lỗi khi tạo hũ'),
                    backgroundColor: ok ? AppColors.primary : AppColors.error,
                  ),
                );
              }
            },
          );
        },
        backgroundColor: AppColors.primary,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('Tạo mục tiêu mới', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      body: goalCtrl.isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Overview Summary Card
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.savings_outlined, color: AppColors.primary, size: 22),
                            SizedBox(width: 8),
                            Text(
                              'Tổng tích lũy hiện có',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              Formatters.formatVND(goalCtrl.totalSaved),
                              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.primary),
                            ),
                            Text(
                              'Mục tiêu: ${Formatters.formatVND(goalCtrl.totalTarget)}',
                              style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        BudgetProgressBar(
                          percent: goalCtrl.overallProgress,
                          height: 10,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Đã hoàn thành ${(goalCtrl.overallProgress * 100).round()}% chặng đường tiết kiệm',
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Goals List
                  const Text(
                    'Danh sách mục tiêu',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                  ),
                  const SizedBox(height: 12),

                  if (goalCtrl.goals.isEmpty)
                    const EmptyState(
                      icon: Icons.savings_outlined,
                      title: 'Chưa có hũ tiết kiệm nào',
                      subtitle: 'Hãy bấm "Tạo mục tiêu mới" để bắt đầu tiết kiệm cho ước mơ của bạn!',
                    )
                  else
                    ...goalCtrl.goals.map((goal) {
                      final color = _parseColor(goal.color);
                      final icon = _getIconData(goal.icon);

                      return Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        child: AppCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: color.withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(icon, color: color, size: 24),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          goal.name,
                                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          goal.targetDate != null
                                              ? 'Hạn chót: ${Formatters.formatDate(goal.targetDate!)}'
                                              : 'Không giới hạn thời gian',
                                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline, size: 20, color: Colors.grey),
                                    onPressed: () => _confirmDeleteGoal(context, goal, goalCtrl),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    Formatters.formatVND(goal.currentAmount),
                                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color),
                                  ),
                                  Text(
                                    '/ ${Formatters.formatVND(goal.targetAmount)}',
                                    style: const TextStyle(fontSize: 14, color: AppColors.textSecondary),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              BudgetProgressBar(
                                percent: goal.progress,
                                height: 8,
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    '${goal.progressPercent}% đã đạt',
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color),
                                  ),
                                  Text(
                                    goal.remainingAmount > 0
                                        ? 'Còn thiếu ${Formatters.formatVND(goal.remainingAmount)}'
                                        : 'Đã hoàn thành mục tiêu! 🎉',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: goal.remainingAmount > 0 ? AppColors.textSecondary : AppColors.success,
                                      fontWeight: goal.remainingAmount > 0 ? FontWeight.normal : FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              const Divider(height: 1),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () {
                                        DepositWithdrawDialog.show(
                                          context,
                                          goal: goal,
                                          isDeposit: false,
                                          onConfirm: (amount) => goalCtrl.withdraw(goal.id, amount),
                                        );
                                      },
                                      icon: const Icon(Icons.remove, size: 16, color: AppColors.textSecondary),
                                      label: const Text('Rút tiền', style: TextStyle(color: AppColors.textSecondary)),
                                      style: OutlinedButton.styleFrom(
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: ElevatedButton.icon(
                                      onPressed: () {
                                        DepositWithdrawDialog.show(
                                          context,
                                          goal: goal,
                                          isDeposit: true,
                                          onConfirm: (amount) => goalCtrl.deposit(goal.id, amount),
                                        );
                                      },
                                      icon: const Icon(Icons.add, size: 16, color: Colors.white),
                                      label: const Text('Nạp tiền', style: TextStyle(color: Colors.white)),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: color,
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  const SizedBox(height: 80),
                ],
              ),
            ),
    );
  }

  Future<void> _confirmDeleteGoal(BuildContext context, SavingsGoal goal, SavingsGoalController goalCtrl) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xác nhận xóa hũ tiết kiệm'),
        content: Text('Bạn có chắc muốn xóa "${goal.name}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Hủy')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Xóa', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await goalCtrl.deleteGoal(goal.id);
    }
  }
}
