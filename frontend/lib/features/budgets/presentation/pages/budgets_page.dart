import '../../../../core/utils/vnd_amount.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/formatters.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/budget_progress_bar.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../domain/entities/budget.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../categories/presentation/controllers/category_controller.dart';
import '../../../dashboard/presentation/controllers/dashboard_controller.dart';
import '../controllers/budget_controller.dart';

class BudgetsPage extends StatefulWidget {
  const BudgetsPage({super.key});

  @override
  State<BudgetsPage> createState() => _BudgetsPageState();
}

class _BudgetsPageState extends State<BudgetsPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authCtrl = context.read<AuthController>();
      final user = authCtrl.user;
      if (user != null) {
        context.read<BudgetController>().load(user.id);
      }
    });
  }

  Future<void> _showSetBudgetDialog(
    BuildContext context,
    Budget? currentBudget,
  ) async {
    final limitCtrl = TextEditingController(
      text: currentBudget?.totalLimit.toString() ?? '',
    );
    final categories = context.read<CategoryController>().categories;
    final limitControllers = <int, TextEditingController>{};
    for (final category in categories) {
      final existing = currentBudget?.categoryLimits
          .where((limit) => limit.categoryId == category.id)
          .firstOrNull;
      limitControllers[category.id] = TextEditingController(
        text: existing?.limit.toString() ?? '',
      );
    }
    final formKey = GlobalKey<FormState>();
    bool saving = false;
    String? error;
    try {
      final route = DialogRoute<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            title: Text(
              currentBudget?.id != null
                  ? 'Chỉnh sửa ngân sách tháng'
                  : 'Thiết lập ngân sách tháng',
            ),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: limitCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Hạn mức tháng (₫)',
                        ),
                        validator: (value) =>
                            (tryParseVnd(value ?? '') ?? 0) > 0
                            ? null
                            : 'Nhập hạn mức lớn hơn 0',
                      ),
                      const SizedBox(height: 16),
                      const Text('Hạn mức danh mục. Để trống để bỏ hạn mức.'),
                      for (final category in categories)
                        TextFormField(
                          key: ValueKey('category-limit-${category.id}'),
                          controller: limitControllers[category.id],
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          decoration: InputDecoration(
                            labelText: '${category.name} (₫)',
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) return null;
                            return (tryParseVnd(value) ?? 0) > 0
                                ? null
                                : 'Nhập số tiền lớn hơn 0 hoặc để trống';
                          },
                        ),
                      if (error != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(
                            error!,
                            style: const TextStyle(color: AppColors.error),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.of(ctx).pop(),
                child: const Text('Hủy'),
              ),
              ElevatedButton(
                onPressed: saving
                    ? null
                    : () async {
                        if (!formKey.currentState!.validate()) return;
                        final user = context.read<AuthController>().user;
                        if (user == null) return;
                        final limits = limitControllers.entries
                            .where((entry) => entry.value.text.isNotEmpty)
                            .map(
                              (entry) => CategoryBudgetLimit(
                                categoryId: entry.key,
                                limit: readVnd(tryParseVnd(entry.value.text)),
                              ),
                            )
                            .toList();
                        // Keep existing categories that have not loaded into this editor.
                        for (final existing
                            in currentBudget?.categoryLimits ??
                                <CategoryBudgetLimit>[]) {
                          if (!limitControllers.containsKey(
                            existing.categoryId,
                          )) {
                            limits.add(existing);
                          }
                        }
                        setDialogState(() {
                          saving = true;
                          error = null;
                        });
                        final controller = context.read<BudgetController>();
                        final ok = await controller.saveBudget(
                          userId: user.id,
                          totalLimit: readVnd(tryParseVnd(limitCtrl.text)),
                          categoryLimits: limits,
                          existingId: currentBudget?.id,
                        );
                        if (!ctx.mounted) return;
                        if (ok) {
                          Navigator.of(ctx).pop();
                          if (context.mounted) {
                            context.read<DashboardController>().load(user.id);
                          }
                        } else {
                          setDialogState(() {
                            saving = false;
                            error =
                                controller.errorMessage ??
                                'Không lưu được ngân sách. Vui lòng thử lại.';
                          });
                        }
                      },
                child: Text(saving ? 'Đang lưu…' : 'Lưu'),
              ),
            ],
          ),
        ),
      );
      await Navigator.of(context, rootNavigator: true).push(route);
      await route.completed;
    } finally {
      limitCtrl.dispose();
      for (final controller in limitControllers.values) {
        controller.dispose();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final budgetCtrl = context.watch<BudgetController>();
    final authCtrl = context.watch<AuthController>();
    final user = authCtrl.user;
    if (user == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Quản lý ngân sách')),
        body: const Center(child: Text('Vui lòng đăng nhập để xem ngân sách')),
      );
    }
    final userId = user.id;
    final progress = budgetCtrl.currentProgress;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Quản lý ngân sách'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_calendar_outlined),
            tooltip: 'Đặt ngân sách',
            onPressed: () =>
                _showSetBudgetDialog(context, budgetCtrl.currentBudget),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => budgetCtrl.load(userId),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Month Info Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Ngân sách Tháng ${budgetCtrl.selectedMonth.month}/${budgetCtrl.selectedMonth.year}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () =>
                        _showSetBudgetDialog(context, budgetCtrl.currentBudget),
                    icon: const Icon(Icons.edit, size: 14),
                    label: const Text(
                      'Thay đổi',
                      style: TextStyle(fontSize: 12),
                    ),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Overall Progress Card
              if (progress != null) ...[
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Tổng quan chi tiêu',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: progress.isExceeded
                                  ? AppColors.error.withValues(alpha: 0.12)
                                  : (progress.isNearLimit
                                        ? AppColors.warning.withValues(
                                            alpha: 0.12,
                                          )
                                        : AppColors.primaryLight),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              progress.isExceeded
                                  ? 'Đã vượt ngân sách!'
                                  : (progress.isNearLimit
                                        ? 'Cảnh báo 80%'
                                        : 'Tiến độ an toàn'),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: progress.isExceeded
                                    ? AppColors.error
                                    : (progress.isNearLimit
                                          ? AppColors.warning
                                          : AppColors.primaryDark),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Đã chi',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                Formatters.formatVND(progress.totalSpent),
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              const Text(
                                'Hạn mức',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                Formatters.formatVND(
                                  progress.budget.totalLimit,
                                ),
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      BudgetProgressBar(
                        percent: progress.percentUsed / 100.0,
                        height: 10,
                        showLabel: true,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            progress.isExceeded
                                ? 'Vượt quá: ${Formatters.formatVND(progress.totalSpent - progress.budget.totalLimit)}'
                                : 'Còn lại: ${Formatters.formatVND(progress.remaining)}',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: progress.isExceeded
                                  ? AppColors.error
                                  : AppColors.primaryDark,
                            ),
                          ),
                          Text(
                            '${progress.percentUsed}% đã dùng',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Category Limits Section
                if (progress.categoryProgress.isNotEmpty) ...[
                  const Text(
                    'Hạn mức theo từng danh mục',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...progress.categoryProgress.map((cp) {
                    final cat = context.watch<CategoryController>().resolve(
                      cp.categoryId,
                    );
                    final catName = cat?.name ?? 'Danh mục không khả dụng';
                    final catIcon = cat?.icon ?? Icons.help_outline;
                    final catColor = cat?.color ?? Colors.grey;

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: AppCard(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: catColor.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    catIcon,
                                    color: catColor,
                                    size: 18,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        catName,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      Text(
                                        'Hạn mức: ${Formatters.formatVND(cp.limit)}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      Formatters.formatVND(cp.spent),
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: cp.isExceeded
                                            ? AppColors.error
                                            : AppColors.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      '${cp.percentUsed}%',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: cp.isExceeded
                                            ? AppColors.error
                                            : (cp.isNearLimit
                                                  ? AppColors.warning
                                                  : AppColors.textSecondary),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            BudgetProgressBar(
                              percent: cp.percentUsed / 100.0,
                              height: 6,
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              ] else ...[
                EmptyState(
                  icon: Icons.savings_outlined,
                  title: 'Chưa có ngân sách cho tháng này',
                  subtitle:
                      'Hãy thiết lập hạn mức để kiểm soát chi tiêu tốt hơn.',
                  actionLabel: 'Thiết lập ngay',
                  onAction: () => _showSetBudgetDialog(context, null),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
