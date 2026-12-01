import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/formatters.dart';
import '../../../../core/utils/vnd_amount.dart';
import '../../../../core/design/app_typography.dart';
import '../../../../core/design/design_tokens.dart';
import '../../../../core/widgets/brand_header.dart';
import '../../../../core/widgets/budget_progress_bar.dart';
import '../../../../core/widgets/finance_chart_panel.dart';
import '../../../../core/widgets/ivory_panel.dart';
import '../../../../core/widgets/luminous_surfaces.dart';
import '../../../../domain/entities/budget.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../budgets/presentation/controllers/budget_controller.dart';
import '../../../categories/presentation/controllers/category_controller.dart';
import '../../../dashboard/presentation/controllers/dashboard_controller.dart';
import '../../../notifications/presentation/controllers/notification_controller.dart';
import '../../../notifications/presentation/pages/notifications_sheet.dart';
import '../../../../core/widgets/persistent_page_layout.dart';
import '../../../wallets/presentation/controllers/wallet_controller.dart';

class PersonalFinancePage extends StatefulWidget {
  final bool initialMonthly;
  final bool focusSavings;
  final VoidCallback? onOpenActivities;

  const PersonalFinancePage({
    super.key,
    this.initialMonthly = true,
    this.focusSavings = false,
    this.onOpenActivities,
  });

  @override
  State<PersonalFinancePage> createState() => _PersonalFinancePageState();
}

class _PersonalFinancePageState extends State<PersonalFinancePage> {
  late bool _isMonthly;
  String? _goalTitle;
  int? _goalTarget;
  int _goalSaved = 0;

  @override
  void initState() {
    super.initState();
    _isMonthly = widget.initialMonthly;
    _loadSavingsGoal();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final user = context.read<AuthController>().user;
      if (user != null) {
        context.read<BudgetController>().load(user.id);
        context.read<DashboardController>().load(user.id);
      }
    });
  }

  Future<void> _loadSavingsGoal() async {
    try {
      final user = context.read<AuthController>().user;
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('bb_savings_goal_${user?.id ?? 0}');
      if (raw != null && mounted) {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        setState(() {
          _goalTitle = map['title']?.toString();
          _goalTarget = (map['target'] as num?)?.toInt();
          _goalSaved = (map['saved'] as num?)?.toInt() ?? 0;
        });
      }
    } catch (_) {}
  }

  Future<void> _editSavingsGoal() async {
    final userId = context.read<AuthController>().user?.id ?? 0;
    final titleCtrl = TextEditingController(
      text: _goalTitle ?? 'Quỹ dự phòng cá nhân',
    );
    final targetCtrl = TextEditingController(
      text: (_goalTarget ?? 10000000).toString(),
    );
    final savedCtrl = TextEditingController(text: _goalSaved.toString());

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: BbColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          _goalTarget == null ? 'Tạo mục tiêu tiết kiệm' : 'Cập nhật mục tiêu',
          style: BbTypography.sectionTitle(size: 22),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Tên mục tiêu'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: targetCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Số tiền mục tiêu (₫)',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: savedCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(labelText: 'Đã tích lũy (₫)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Lưu'),
          ),
        ],
      ),
    );

    if (ok == true) {
      final target = int.tryParse(targetCtrl.text.trim()) ?? 0;
      final saved = int.tryParse(savedCtrl.text.trim()) ?? 0;
      if (target <= 0 || titleCtrl.text.trim().isEmpty) return;

      setState(() {
        _goalTitle = titleCtrl.text.trim();
        _goalTarget = target;
        _goalSaved = saved;
      });
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          'bb_savings_goal_$userId',
          jsonEncode({
            'title': _goalTitle,
            'target': _goalTarget,
            'saved': _goalSaved,
          }),
        );
      } catch (_) {}
    }
  }

  void _showSetBudgetDialog(Budget? currentBudget) {
    final limitCtrl = TextEditingController(
      text: currentBudget != null && currentBudget.totalLimit > 0
          ? currentBudget.totalLimit.toString()
          : '5000000',
    );
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: BbColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          currentBudget != null && currentBudget.id != null
              ? 'Chỉnh sửa hạn mức tháng'
              : 'Thiết lập hạn mức tháng',
          style: BbTypography.sectionTitle(size: 22),
        ),
        content: TextField(
          controller: limitCtrl,
          keyboardType: TextInputType.number,
          // no digit filter: the original text is validated (VndAmount), never rewritten
          decoration: const InputDecoration(
            labelText: 'Hạn mức chi tiêu (₫)',
            suffixText: '₫',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            onPressed: () async {
              final limitResult = VndAmount.parse(limitCtrl.text); // > 0, safe
              final user = context.read<AuthController>().user;
              if (!limitResult.isValid || user == null) {
                if (!limitResult.isValid && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(limitResult.message!)),
                  );
                }
                return;
              }
              final limit = limitResult.value!;
              final budgetCtrl = context.read<BudgetController>();
              final dashCtrl = context.read<DashboardController>();
              final ok = await budgetCtrl.saveBudget(
                userId: user.id,
                totalLimit: limit,
                categoryLimits: currentBudget?.categoryLimits ?? [],
                existingId: currentBudget?.id,
              );
              if (ctx.mounted) {
                Navigator.pop(ctx);
              }
              if (ok && mounted) {
                dashCtrl.load(user.id);
              }
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
  }

  void _openActivities() {
    Navigator.of(context).pop();
    widget.onOpenActivities?.call();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthController>().user;
    final dashCtrl = context.watch<DashboardController>();
    final budgetCtrl = context.watch<BudgetController>();
    final walletCtrl = context.watch<WalletController>();
    final catCtrl = context.watch<CategoryController>();
    final notifCtrl = context.watch<NotificationController>();

    final summary = dashCtrl.summary;
    final budgetProgress = budgetCtrl.currentProgress;
    final totalSpent = summary?.currentMonthTotal ?? 0;
    final budgetLimit = summary?.budgetLimit ?? walletCtrl.totalBalance;

    final List<PeriodBarPoint> chartPoints;
    if (_isMonthly) {
      chartPoints = dashCtrl.monthlyTrend.map((m) {
        final monthNum = (m['month'] as num?)?.toInt() ?? 1;
        return PeriodBarPoint(
          label: 'T$monthNum',
          income: budgetLimit.toDouble(),
          expense: (m['total'] as num?)?.toDouble() ?? 0,
        );
      }).toList();
    } else {
      final weekly = summary?.weeklyData ?? [];
      final weeklyCap = (budgetLimit / 4).roundToDouble();
      chartPoints = List.generate(weekly.length, (i) {
        return PeriodBarPoint(
          label: 'Tuần ${i + 1}',
          income: weeklyCap,
          expense: weekly[i].total.toDouble(),
        );
      });
    }

    final metrics = BbLayoutMetrics.fromWidth(MediaQuery.sizeOf(context).width);
    final hasGoal = _goalTarget != null && _goalTarget! > 0;
    final goalRatio = hasGoal ? (_goalSaved / _goalTarget!) : 0.0;

    EditorialHeaderBlock title(BbHeaderPart part) => EditorialHeaderBlock(
      part: part,
      headline: 'Quản lý tài chính cá nhân',
      subtitle: 'Theo dõi thu chi, biến động kỳ và mục tiêu tích lũy.',
      userName: user?.name,
      unreadCount: notifCtrl.unreadCount,
      onBack: () => Navigator.of(context).pop(),
      onNotificationsTap: () => NotificationsSheet.show(context),
      trailingAction: IconButton(
        icon: const Icon(Icons.info_outline_rounded, color: BbColors.muted),
        tooltip: 'Mô tả tính năng',
        onPressed: () {
          showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              backgroundColor: BbColors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
              ),
              title: Text(
                'Tài chính cá nhân',
                style: BbTypography.sectionTitle(size: 22),
              ),
              content: Text(
                'Tổng hợp ngân sách, dòng tiền theo tuần/tháng và mục tiêu tiết kiệm từ dữ liệu giao dịch của bạn.',
                style: BbTypography.body(size: 14, color: BbColors.muted),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Đóng'),
                ),
              ],
            ),
          );
        },
      ),
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BbCanvasShell(
        recipe: BbPageRecipe.finance,
        child: BbPersistentPage(
          gutter: metrics.gutter,
          isDark: BbSurfaceTheme.isDark(context),
          bottomInset: 32,
          appBar: title(BbHeaderPart.appBar),
          primary: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              title(BbHeaderPart.content),

              const SizedBox(height: 18),

              // Period header + toggle
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Tổng quan theo kỳ',
                      style: BbTypography.sectionTitle(
                        size: 22,
                        color: BbColors.primaryTextOn(
                          BbSurfaceTheme.isDark(context),
                        ),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: BbColors.surface,
                      borderRadius: BorderRadius.circular(BbRadii.pill),
                      border: Border.all(color: BbColors.border),
                    ),
                    child: Row(
                      children: [
                        _PeriodPill(
                          label: 'Tháng',
                          selected: _isMonthly,
                          onTap: () => setState(() => _isMonthly = true),
                        ),
                        _PeriodPill(
                          label: 'Tuần',
                          selected: !_isMonthly,
                          onTap: () => setState(() => _isMonthly = false),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Two side-by-side GoldenWaveCards
              LayoutBuilder(
                builder: (context, constraints) {
                  final narrow = constraints.maxWidth < 330;
                  final incomeCard = LuminousSignatureCard(
                    recipe: BbPageRecipe.finance,
                    padding: const EdgeInsets.all(16),
                    onTap: _openActivities,
                    child: _MetricTileBody(
                      icon: Icons.south_west_rounded,
                      label: summary?.budgetLimit != null
                          ? 'Hạn mức tháng'
                          : 'Tổng số dư ví',
                      amount: Formatters.formatVND(budgetLimit),
                    ),
                  );
                  final expenseCard = RecipeHeroSurface(
                    recipe: BbPageRecipe.finance,
                    tone: BbRecipeHeroTone.kpi,
                    padding: const EdgeInsets.all(16),
                    onTap: _openActivities,
                    child: _MetricTileBody(
                      icon: Icons.north_east_rounded,
                      label: 'Tổng chi tiêu',
                      amount: Formatters.formatVND(totalSpent),
                    ),
                  );
                  if (narrow) {
                    return Column(
                      children: [
                        incomeCard,
                        const SizedBox(height: 12),
                        expenseCard,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: incomeCard),
                      const SizedBox(width: 12),
                      Expanded(child: expenseCard),
                    ],
                  );
                },
              ),
            ],
          ),
          slivers: [
            SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: metrics.gutter),
              sliver: SliverList.list(
                children: [
                  const SizedBox(height: BbSpacing.sectionGap),

                  // Biến động thu / chi
                  Text(
                    'Biến động thu / chi',
                    style: BbTypography.sectionTitle(size: 23),
                  ),
                  const SizedBox(height: 10),
                  InsightSurface(
                    recipe: BbPageRecipe.finance,
                    onTap: _openActivities,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                _isMonthly
                                    ? 'So sánh 6 tháng gần nhất'
                                    : 'Phân bổ theo tuần trong tháng',
                                style: BbTypography.metadata(size: 12.5),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Icon(
                              Icons.arrow_forward_rounded,
                              size: 18,
                              color: BbColors.forest,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        FinanceComparisonChart(
                          points: chartPoints,
                          height: 150,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: BbSpacing.sectionGap),

                  // Mục tiêu tiết kiệm
                  Text(
                    'Mục tiêu tiết kiệm',
                    style: BbTypography.sectionTitle(size: 23),
                  ),
                  const SizedBox(height: 10),
                  SupportingGlassSurface(
                    recipe: BbPageRecipe.finance,
                    borderRadius: BbRadii.card,
                    padding: const EdgeInsets.all(18),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final narrow = constraints.maxWidth < 330;
                        final textCol = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              hasGoal
                                  ? _goalTitle!
                                  : 'Chưa thiết lập mục tiêu tiết kiệm',
                              style: BbTypography.sectionTitle(size: 21),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              hasGoal
                                  ? 'Đã tích lũy ${Formatters.formatVND(_goalSaved)} / ${Formatters.formatVND(_goalTarget!)}'
                                  : 'Đặt một con số rõ ràng để theo dõi tiến độ tích lũy mỗi tháng.',
                              style: BbTypography.body(
                                size: 13.5,
                                color: BbColors.muted,
                              ),
                            ),
                            const SizedBox(height: 12),
                            ElevatedButton(
                              onPressed: _editSavingsGoal,
                              child: Text(
                                hasGoal ? 'Cập nhật mục tiêu' : 'Tạo mục tiêu',
                              ),
                            ),
                          ],
                        );

                        final ringWidget = hasGoal
                            ? CircularProgressRing(
                                ratio: goalRatio,
                                size: 86,
                                strokeWidth: 9,
                                trackColor: BbColors.sageSoft,
                                progressColor: BbColors.forest,
                                textColor: BbColors.ink,
                              )
                            : Container(
                                width: 82,
                                height: 82,
                                decoration: const BoxDecoration(
                                  color: BbColors.sageSoft,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.savings_outlined,
                                  color: BbColors.forest,
                                  size: 32,
                                ),
                              );

                        if (narrow) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Center(child: ringWidget),
                              const SizedBox(height: 14),
                              textCol,
                            ],
                          );
                        }

                        return Row(
                          children: [
                            Expanded(flex: 62, child: textCol),
                            const SizedBox(width: 14),
                            ringWidget,
                          ],
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: BbSpacing.sectionGap),

                  // Hạn mức ngân sách tháng (from BudgetController)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Hạn mức danh mục tháng',
                          style: BbTypography.sectionTitle(size: 22),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      TextButton(
                        onPressed: () =>
                            _showSetBudgetDialog(budgetCtrl.currentBudget),
                        child: Text(
                          budgetCtrl.hasCurrentBudget
                              ? 'Chỉnh sửa'
                              : 'Thiết lập',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (budgetProgress == null ||
                      budgetProgress.categoryProgress.isEmpty)
                    IvoryPanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Chưa có phân bổ theo danh mục',
                            style: BbTypography.label(size: 15),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Bạn có thể thiết lập tổng hạn mức tháng để kiểm soát chi tiêu hiệu quả hơn.',
                            style: BbTypography.body(
                              size: 13.5,
                              color: BbColors.muted,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    IvoryPanel(
                      child: Column(
                        children: [
                          for (
                            int i = 0;
                            i < budgetProgress.categoryProgress.length;
                            i++
                          ) ...[
                            Builder(
                              builder: (context) {
                                final cp = budgetProgress.categoryProgress[i];
                                final cat = catCtrl.resolve(cp.categoryId);
                                final ratio = cp.limit > 0
                                    ? (cp.spent / cp.limit)
                                    : 0.0;
                                return Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(
                                            cat?.icon ??
                                                Icons.category_outlined,
                                            size: 18,
                                            color:
                                                cat?.color ?? BbColors.forest,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              cat?.name ??
                                                  'Danh mục #${cp.categoryId}',
                                              style: BbTypography.label(
                                                size: 14,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Flexible(
                                            child: FittedBox(
                                              fit: BoxFit.scaleDown,
                                              alignment: Alignment.centerRight,
                                              child: Text(
                                                '${Formatters.formatVND(cp.spent)} / ${Formatters.formatVND(cp.limit)}',
                                                style: BbTypography.uiAmount(
                                                  size: 13,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      BudgetProgressBar(
                                        percent: ratio,
                                        showLabel: true,
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                            if (i < budgetProgress.categoryProgress.length - 1)
                              const Divider(height: 12),
                          ],
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricTileBody extends StatelessWidget {
  final IconData icon;
  final String label;
  final String amount;

  const _MetricTileBody({
    required this.icon,
    required this.label,
    required this.amount,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: BbPageAtmosphere.of(BbPageRecipe.finance)!
                    .overrides!
                    .kpiIcon,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, size: 18, color: BbColors.brand),
            ),
            Container(
              width: 30,
              height: 30,
              decoration: const BoxDecoration(
                color: BbColors.tagFill,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.arrow_forward_rounded,
                size: 16,
                color: BbColors.brand,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          label,
          style: BbTypography.metadata(size: 12, color: BbColors.mutedStrong),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            amount,
            style: BbTypography.secondaryAmount(
              size: 24,
              color: BbColors.brand,
            ),
          ),
        ),
      ],
    );
  }
}

class _PeriodPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _PeriodPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: BbMotion.control,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? BbColors.forest : Colors.transparent,
          borderRadius: BorderRadius.circular(BbRadii.pill),
        ),
        child: Text(
          label,
          style: BbTypography.metadata(
            size: 12,
            color: selected ? BbColors.white : BbColors.muted,
            weight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
