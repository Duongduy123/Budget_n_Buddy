import '../widgets/category_limits_dialog.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/vnd_amount.dart';
import '../../../../core/constants/formatters.dart';
import '../../../../core/design/design_tokens.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/bb_page_width.dart';
import '../../../../core/widgets/budget_progress_bar.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/luminous_surfaces.dart';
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
        // Joins a load already running / skips one completed moments ago.
        context.read<BudgetController>().loadIfNeeded(user.id);
      }
    });
  }

  void _showSetBudgetDialog(BuildContext context, Budget? currentBudget) {
    final limitCtrl = TextEditingController(
      text: currentBudget != null && currentBudget.totalLimit > 0
          ? currentBudget.totalLimit.toString()
          : '', // no saved budget: never an implied default amount
    );

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          currentBudget != null && currentBudget.id != null
              ? 'Chỉnh sửa ngân sách tháng'
              : 'Thiết lập ngân sách tháng',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Nhập hạn mức chi tiêu tối đa cho tháng:',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: limitCtrl,
              keyboardType: TextInputType.number,
              // no digit filter: the original text is validated (VndAmount), never rewritten
              autofocus: true,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
              decoration: const InputDecoration(
                labelText: 'Hạn mức (₫)',
                hintText: 'Nhập số tiền, ví dụ 5000000',
                suffixText: '₫',
                prefixIcon: Icon(
                  Icons.savings_outlined,
                  color: AppColors.primary,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            onPressed: () async {
              final limitResult = VndAmount.parse(limitCtrl.text); // > 0, safe
              if (!limitResult.isValid) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(limitResult.message!),
                    backgroundColor: AppColors.error,
                  ),
                );
                return;
              }
              final limit = limitResult.value!;

              final authCtrl = context.read<AuthController>();
              final user = authCtrl.user;
              if (user == null) {
                if (ctx.mounted) {
                  Navigator.of(ctx).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Vui lòng đăng nhập để lưu ngân sách'),
                      backgroundColor: AppColors.error,
                    ),
                  );
                }
                return;
              }
              final userId = user.id;
              final budgetCtrl = context.read<BudgetController>();

              final ok = await budgetCtrl.saveBudget(
                userId: userId,
                totalLimit: limit,
                categoryLimits: currentBudget?.categoryLimits ?? [],
                existingId: currentBudget?.id,
              );

              if (ctx.mounted) {
                Navigator.of(ctx).pop();
                if (ok) {
                  context.read<DashboardController>().load(userId);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Đã cập nhật ngân sách thành công!'),
                      backgroundColor: AppColors.primary,
                    ),
                  );
                }
              }
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
  }

  /// Personal category limits REPLACE the whole list on save: the dialog shows
  /// the complete retained list and a removed category's amount is gone.
  Future<void> _editCategoryLimits(
    BuildContext context,
    BudgetController budgetCtrl,
    int userId,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final budget = budgetCtrl.currentBudget;
    if (!budgetCtrl.hasCurrentBudget || budget == null) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Hãy đặt ngân sách tháng này trước khi đặt giới hạn theo danh mục.'),
        ),
      );
      return;
    }
    final categories = context.read<CategoryController>().visibleCategories;
    final desired = await CategoryLimitsDialog.show(
      context,
      title: 'Giới hạn theo danh mục',
      categories: categories,
      initial: {for (final l in budget.categoryLimits) l.categoryId: l.limit},
    );
    if (desired == null || !context.mounted) return;
    final ok = await budgetCtrl.saveBudget(
      userId: userId,
      totalLimit: budget.totalLimit,
      categoryLimits: [
        for (final e in desired.entries)
          CategoryBudgetLimit(categoryId: e.key, limit: e.value),
      ],
      existingId: budget.id,
    );
    if (!context.mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? (budgetCtrl.errorMessage ?? 'Đã cập nhật giới hạn danh mục')
              : (budgetCtrl.errorMessage ?? 'Không thể lưu giới hạn danh mục'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final budgetCtrl = context.watch<BudgetController>();
    final authCtrl = context.watch<AuthController>();
    final user = authCtrl.user;
    if (user == null) {
      return BbCanvasShell(child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: Text('Quản lý ngân sách')),
        body: const Center(child: Text('Vui lòng đăng nhập để xem ngân sách')),
      ));
    }
    final userId = user.id;
    final progress = budgetCtrl.currentProgress;
    // Theme-aware text: the cards switch to the dark surface in dark mode.
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? BbColors.darkInk : AppColors.textPrimary;
    final muted = isDark ? BbColors.darkMuted : AppColors.textSecondary;
    final accent = isDark ? BbColors.incomeAccent : AppColors.primaryDark;

    // The whole page, app bar included, sits in the same centered 430 dp
    // column as Home, Wallets and Events on a desktop browser.
    return BbCanvasShell(child: Scaffold(
      backgroundColor: isDark ? BbColors.darkCanvas : AppColors.background,
      appBar: AppBar(
        title: Text('Quản lý ngân sách'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_calendar_outlined),
            tooltip: 'Đặt ngân sách',
            onPressed: () =>
                _showSetBudgetDialog(context, budgetCtrl.currentBudget),
          ),
        ],
      ),
      body: BbPageWidth(child: RefreshIndicator(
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
                  Expanded(
                    child: Text(
                      'Ngân sách Tháng ${budgetCtrl.selectedMonth.month}/${budgetCtrl.selectedMonth.year}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () =>
                        _showSetBudgetDialog(context, budgetCtrl.currentBudget),
                    icon: const Icon(Icons.edit, size: 14),
                    label: Text(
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
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  key: const ValueKey('edit_category_limits'),
                  onPressed: () => _editCategoryLimits(context, budgetCtrl, userId),
                  icon: const Icon(Icons.tune_rounded, size: 16),
                  label: Text('Giới hạn theo danh mục'),
                ),
              ),
              const SizedBox(height: 8),

              // Overall Progress Card
              if (progress != null) ...[
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              'Tổng quan chi tiêu',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: ink,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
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
                                          : accent),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Đã chi',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: muted,
                                ),
                              ),
                              const SizedBox(height: 4),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  Formatters.formatVND(progress.totalSpent),
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    color: ink,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          ),
                          const SizedBox(width: 12),
                          Flexible(
                            child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                'Hạn mức',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: muted,
                                ),
                              ),
                              const SizedBox(height: 4),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(
                                  Formatters.formatVND(
                                    progress.budget.totalLimit,
                                  ),
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: muted,
                                  ),
                                ),
                              ),
                            ],
                          ),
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
                          Flexible(
                            child: Text(
                              progress.isExceeded
                                  ? 'Vượt quá: ${Formatters.formatVND(progress.totalSpent - progress.budget.totalLimit)}'
                                  : 'Còn lại: ${Formatters.formatVND(progress.remaining)}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: progress.isExceeded
                                    ? AppColors.error
                                    : accent,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${progress.percentUsed}% đã dùng',
                            style: TextStyle(
                              fontSize: 12,
                              color: muted,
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
                  Text(
                    'Hạn mức theo từng danh mục',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: ink,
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
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: ink,
                                        ),
                                      ),
                                      Text(
                                        'Hạn mức: ${Formatters.formatVND(cp.limit)}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: muted,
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
                                            : ink,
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
                                                  : muted),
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
              ] else if (budgetCtrl.state == BudgetLoadState.error) ...[
                EmptyState(
                  icon: Icons.cloud_off_outlined,
                  title: 'Không tải được ngân sách',
                  subtitle: budgetCtrl.errorMessage ?? 'Vui lòng thử lại.',
                  actionLabel: 'Tải lại',
                  onAction: () => budgetCtrl.load(userId),
                ),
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
      )),
    ));
  }
}
