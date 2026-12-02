
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/formatters.dart';
import '../../../../data/local/savings_goal_store.dart';
import '../../../../core/utils/vnd_amount.dart';
import '../../../../core/design/app_typography.dart';
import '../../../../core/design/design_tokens.dart';
import '../../../../core/widgets/brand_header.dart';
import '../../../../core/widgets/budget_progress_bar.dart';
import '../../../../core/widgets/data_status_line.dart';
import '../../../../core/widgets/finance_chart_panel.dart';
import '../../../../core/widgets/ivory_panel.dart';
import '../../../../core/widgets/luminous_surfaces.dart';
import '../../../../core/widgets/skeleton/skeleton.dart';
import '../../../../domain/entities/budget.dart';
import '../widgets/finance_statistics_section.dart';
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

  final SavingsGoalStore _goalStore = SavingsGoalStore();

  /// The device could not read/keep the manual goal (shown, never hidden).
  bool _goalStorageProblem = false;

  int? _actorId() => context.read<AuthController>().user?.id;

  /// Reads the CURRENT account's manual goal. A delayed read for an account
  /// that has since left is dropped (no fallback identity exists).
  Future<void> _loadSavingsGoal() async {
    final userId = _actorId();
    if (userId == null) return;
    final r = await _goalStore.load(userId);
    if (!mounted || _actorId() != userId) return;
    switch (r.status) {
      case SavingsLoadStatus.absent:
        return;
      case SavingsLoadStatus.unreadable:
        setState(() => _goalStorageProblem = true);
      case SavingsLoadStatus.found:
        setState(() {
          _goalTitle = r.goal!.title;
          _goalTarget = r.goal!.target;
          _goalSaved = r.goal!.saved;
          _goalStorageProblem = false;
        });
    }
  }

  Future<void> _editSavingsGoal() async {
    final userId = _actorId();
    if (userId == null) return; // never saves under a fallback account
    final titleCtrl = TextEditingController(
      text: _goalTitle ?? 'Quỹ dự phòng cá nhân',
    );
    final targetCtrl = TextEditingController(
      text: (_goalTarget ?? 10000000).toString(),
    );
    final savedCtrl = TextEditingController(text: _goalSaved.toString());
    String? targetError;
    String? savedError;
    int? newTarget;
    int? newSaved;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: BbColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: Text(
            _goalTarget == null
                ? 'Tạo mục tiêu tiết kiệm'
                : 'Cập nhật mục tiêu',
            style: BbTypography.sectionTitle(size: 22),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Mục tiêu ghi tay, chỉ lưu trên thiết bị này. Ứng dụng không tự trừ tiền từ ví và không đồng bộ lên máy chủ.',
                  style: BbTypography.metadata(size: 12),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Tên mục tiêu'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: targetCtrl,
                  keyboardType: TextInputType.number,
                  // no digit filter: the original text is validated, never rewritten
                  decoration: InputDecoration(
                    labelText: 'Số tiền mục tiêu (₫)',
                    errorText: targetError,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: savedCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Đã tích lũy (₫)',
                    errorText: savedError,
                  ),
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
              onPressed: () {
                final t = VndAmount.parse(targetCtrl.text);
                final s = VndAmount.parse(savedCtrl.text, allowZero: true);
                if (!t.isValid || !s.isValid || titleCtrl.text.trim().isEmpty) {
                  setLocal(() {
                    targetError = t.message;
                    savedError = s.message;
                  });
                  return;
                }
                newTarget = t.value;
                newSaved = s.value;
                Navigator.pop(ctx, true);
              },
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
    final title = titleCtrl.text.trim();
    titleCtrl.dispose();
    targetCtrl.dispose();
    savedCtrl.dispose();
    if (ok != true || newTarget == null || newSaved == null) return;
    final target = newTarget!;
    final saved = newSaved!;

    // Serialized write under THIS account's key; the screen only changes (and
    // only for the same account) after the device confirms the write.
    final stored = await _goalStore.save(
      userId,
      SavingsGoal(title: title, target: target, saved: saved),
    );
    if (!mounted || _actorId() != userId) return;
    if (!stored) {
      setState(() => _goalStorageProblem = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không lưu được mục tiêu trên thiết bị này. Thay đổi chưa được áp dụng.'),
        ),
      );
      return;
    }
    setState(() {
      _goalTitle = title;
      _goalTarget = target;
      _goalSaved = saved;
      _goalStorageProblem = false;
    });
  }

  void _showSetBudgetDialog(Budget? currentBudget) {
    final limitCtrl = TextEditingController(
      // No saved budget: start empty (never an implied default amount).
      text: currentBudget != null && currentBudget.totalLimit > 0
          ? currentBudget.totalLimit.toString()
          : '',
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
            hintText: 'Nhập số tiền, ví dụ 5000000',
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
    // First load only (no authoritative summary yet): bones, never fake zeros.
    final pfInitial = summary == null && dashCtrl.state != LoadState.error;
    final budgetProgress = budgetCtrl.currentProgress;
    final totalSpent = summary?.currentMonthTotal ?? 0;
    final budgetLimit = summary?.budgetLimit ?? walletCtrl.totalBalance;

    final List<PeriodBarPoint> chartPoints;
    if (_isMonthly) {
      chartPoints = dashCtrl.monthlyTrend
          .map(
            (m) => PeriodBarPoint(
              label: 'T${m.month}',
              expense: m.spending.toDouble(),
              budget: m.budgetLimit?.toDouble(),
            ),
          )
          .toList();
    } else {
      final weekly = summary?.weeklyData ?? [];
      chartPoints = List.generate(weekly.length, (i) {
        return PeriodBarPoint(
          label: 'Tuần ${i + 1}',
          expense: weekly[i].total.toDouble(),
        );
      });
    }

    final metrics = BbLayoutMetrics.fromWidth(MediaQuery.sizeOf(context).width);
    final isDark = BbSurfaceTheme.isDark(context);
    final hasGoal = _goalTarget != null && _goalTarget! > 0;
    final goalRatio = hasGoal ? (_goalSaved / _goalTarget!) : 0.0;

    EditorialHeaderBlock title(BbHeaderPart part) => EditorialHeaderBlock(
      part: part,
      headline: 'Quản lý tài chính cá nhân',
      subtitle: 'Theo dõi chi tiêu, ngân sách và mục tiêu tích lũy.',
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
                      icon: summary?.budgetLimit != null
                          ? Icons.flag_outlined
                          : Icons.account_balance_wallet_outlined,
                      label: summary?.budgetLimit != null
                          ? 'Hạn mức tháng'
                          : 'Tổng số dư ví',
                      amount: Formatters.formatVND(budgetLimit),
                      loading: pfInitial,
                    ),
                  );
                  final expenseCard = RecipeHeroSurface(
                    recipe: BbPageRecipe.finance,
                    tone: BbRecipeHeroTone.kpi,
                    padding: const EdgeInsets.all(16),
                    onTap: _openActivities,
                    child: _MetricTileBody(
                      icon: Icons.north_east_rounded,
                      label: 'Chi tiêu đã ghi nhận',
                      amount: Formatters.formatVND(totalSpent),
                      loading: pfInitial,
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
                    'Biến động chi tiêu',
                    style: BbTypography.sectionTitle(
                      size: 23,
                      color: BbColors.primaryTextOn(isDark),
                    ),
                  ),
                  const SizedBox(height: 10),
                  DataStatusLine(
                    failed: dashCtrl.state == LoadState.error,
                    message: summary == null
                        ? 'Chưa tải được số liệu tháng này; các số hiển thị chưa phải số liệu từ máy chủ.'
                        : 'Làm mới thất bại, số liệu có thể đã cũ.',
                    onRetry: () => dashCtrl.load(user!.id),
                  ),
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
                        if (pfInitial)
                          const SkeletonSection(
                            semanticLabel: 'Đang tải biểu đồ chi tiêu',
                            child: SkeletonBone(height: 150, radius: 12),
                          )
                        else
                          FinanceComparisonChart(
                            points: chartPoints,
                            height: 150,
                          ),
                      ],
                    ),
                  ),

                  const SizedBox(height: BbSpacing.sectionGap),

                  // Công nợ và hoàn trả (authoritative /finance/statistics)
                  const FinanceStatisticsSection(),

                  const SizedBox(height: BbSpacing.sectionGap),

                  // Mục tiêu tiết kiệm
                  Text(
                    'Mục tiêu tiết kiệm',
                    style: BbTypography.sectionTitle(
                      size: 23,
                      color: BbColors.primaryTextOn(isDark),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _goalStorageProblem
                        ? 'Không đọc hoặc lưu được mục tiêu trên thiết bị này.'
                        : 'Ghi tay, lưu trên thiết bị này; không tự trừ ví hay đồng bộ.',
                    key: const ValueKey('savings_local_note'),
                    style: BbTypography.metadata(
                      size: 12,
                      color: _goalStorageProblem
                          ? BbColors.terracottaText
                          : BbColors.muted,
                    ),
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
                          style: BbTypography.sectionTitle(
                            size: 22,
                            color: BbColors.primaryTextOn(isDark),
                          ),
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
  final bool loading;

  const _MetricTileBody({
    required this.icon,
    required this.label,
    required this.amount,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    return SkeletonWhen(
      loading: loading,
      label: 'Đang tải số liệu',
      child: Column(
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
        if (loading) ...const [
          // Label and amount are unknown until the summary arrives (the label
          // depends on whether a budget exists), so both are bones.
          SizedBox(
            height: 16,
            child: Align(
              alignment: Alignment.centerLeft,
              child: SkeletonBone.line(width: 92, height: 12),
            ),
          ),
          SizedBox(height: 4),
          SizedBox(
            height: 31,
            child: Align(
              alignment: Alignment.centerLeft,
              child: SkeletonBone(width: 120, height: 24, radius: 8),
            ),
          ),
        ] else ...[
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
      ],
      ),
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
