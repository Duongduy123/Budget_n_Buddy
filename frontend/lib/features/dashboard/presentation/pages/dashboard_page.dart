import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_routes.dart';
import '../../../../core/constants/formatters.dart';
import '../../../../core/design/app_typography.dart';
import '../../../../core/design/design_tokens.dart';
import '../../../../core/widgets/data_status_line.dart';
import '../../../../core/widgets/brand_header.dart';
import '../../../../core/widgets/landscape/landscape_time_controller.dart';
import '../../../../core/widgets/finance_chart_panel.dart';
import '../../../../core/widgets/luminous_surfaces.dart';
import '../../../../core/widgets/skeleton/skeleton.dart';
import '../../../../domain/entities/trip.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../budgets/presentation/controllers/budget_controller.dart';
import '../../../finance/presentation/pages/personal_finance_page.dart';
import '../../../notifications/presentation/controllers/notification_controller.dart';
import '../../../notifications/presentation/pages/notifications_sheet.dart';
import '../../../transactions/presentation/controllers/transaction_controller.dart';
import '../../../trips/presentation/controllers/trip_controller.dart';
import '../../../trips/presentation/pages/trip_detail_page.dart';
import '../../../wallets/presentation/controllers/wallet_controller.dart';
import '../controllers/dashboard_controller.dart';
import '../../../../core/widgets/persistent_page_layout.dart';

class DashboardPage extends StatefulWidget {
  final VoidCallback? onNavigateToTransactions;
  final VoidCallback? onNavigateToBudgets;
  final VoidCallback? onNavigateToProfile;
  final VoidCallback? onOpenRecordExpense;

  const DashboardPage({
    super.key,
    this.onNavigateToTransactions,
    this.onNavigateToBudgets,
    this.onNavigateToProfile,
    this.onOpenRecordExpense,
  });

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late final LandscapeTimeController _landscapeTimeController;
  bool _isMonthlyPeriod = true;
  final Set<String> _pinnedShortcuts = {
    'digishop',
    'record',
    'groups',
    'savings',
    'wallets',
    'events',
  };

  @override
  void initState() {
    super.initState();
    _landscapeTimeController = LandscapeTimeController();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadData());
  }

  @override
  void dispose() {
    _landscapeTimeController.dispose();
    super.dispose();
  }

  void _loadData() {
    _landscapeTimeController.refreshNow();
    final user = context.read<AuthController>().user;
    if (user != null) {
      context.read<DashboardController>().load(user.id);
      context.read<BudgetController>().load(user.id);
      context.read<TransactionController>().loadTransactions(user.id);
      context.read<NotificationController>().load(user.id);
      context.read<TripController>().load(user.id);
      // The app already started this account's wallet read on sign-in: join it.
      context.read<WalletController>().loadWallets(user.id, coalesce: true);
    }
  }

  String _timeGreetingFor(DateTime time) {
    final hour = time.hour;
    if (hour < 12) return 'Chào buổi sáng.';
    if (hour < 18) return 'Chào buổi chiều.';
    return 'Chào buổi tối.';
  }

  Widget _buildDebugPhaseMenu() {
    const presets = <(int id, String label, int hour, int minute)>[
      (-1, 'Theo giờ máy', 0, 0),
      (0, 'Bình minh (06:00)', 6, 0),
      (1, 'Buổi sáng (09:00)', 9, 0),
      (2, 'Buổi trưa (12:30)', 12, 30),
      (3, 'Buổi chiều (15:30)', 15, 30),
      (4, 'Hoàng hôn (18:00)', 18, 0),
      (5, 'Ban đêm (22:30)', 22, 30),
    ];

    return ListenableBuilder(
      listenable: _landscapeTimeController,
      builder: (context, _) {
        final isOverridden = _landscapeTimeController.debugTimeOverride != null;
        return PopupMenuButton<int>(
          tooltip: 'Dev: Thử pha thời gian',
          padding: EdgeInsets.zero,
          onSelected: (id) {
            if (id == 99) {
              Navigator.of(context).pushNamed(AppRoutes.materialPreview);
              return;
            }
            if (id < 0) {
              _landscapeTimeController.setDebugTimeOverride(null);
              return;
            }
            final preset = presets.firstWhere((p) => p.$1 == id);
            final now = DateTime.now();
            _landscapeTimeController.setDebugTimeOverride(
              DateTime(now.year, now.month, now.day, preset.$3, preset.$4),
            );
          },
          itemBuilder: (_) => [
            for (final preset in presets)
              PopupMenuItem<int>(
                value: preset.$1,
                child: Text(preset.$2, style: BbTypography.body(size: 13)),
              ),
            const PopupMenuDivider(),
            PopupMenuItem<int>(
              value: 99,
              child: Text(
                'P3.1 Bảng chất liệu',
                style: BbTypography.label(size: 13, color: BbColors.brand),
              ),
            ),
          ],
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: isOverridden
                  ? BbColors.selectedOptionFill
                  : BbColors.glassUi,
              borderRadius: BorderRadius.circular(BbRadii.pill),
              border: Border.all(
                color: isOverridden
                    ? BbColors.emeraldActive.withValues(alpha: 0.45)
                    : BbColors.glassBorder,
                width: 0.9,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.wb_twilight_rounded,
                  size: 12,
                  color: isOverridden ? BbColors.emeraldActive : BbColors.muted,
                ),
                const SizedBox(width: 4),
                Text(
                  _landscapeTimeController.phase.label,
                  style: BbTypography.metadata(
                    size: 10,
                    color: isOverridden
                        ? BbColors.emeraldActive
                        : BbColors.mutedStrong,
                    weight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openPersonalFinance({bool focusSavings = false}) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PersonalFinancePage(
          initialMonthly: _isMonthlyPeriod,
          focusSavings: focusSavings,
          onOpenActivities: widget.onNavigateToTransactions,
        ),
      ),
    );
  }

  void _showCustomizeShortcutsDialog() {
    final allItems = [
      ('digishop', 'DigiShop'),
      ('record', 'Ghi chép chi tiêu'),
      ('groups', 'Nhóm chi tiêu'),
      ('savings', 'Tiết kiệm'),
      ('wallets', 'Ví của tôi'),
      ('events', 'Sự kiện'),
    ];
    showModalBottomSheet(
      context: context,
      backgroundColor: BbColors.surface,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Tùy chỉnh chức năng yêu thích',
                  style: BbTypography.sectionTitle(size: 24),
                ),
                const SizedBox(height: 6),
                Text(
                  'Chọn các lối tắt bạn muốn hiển thị trên màn hình chính.',
                  style: BbTypography.body(size: 13.5, color: BbColors.muted),
                ),
                const SizedBox(height: 12),
                for (final item in allItems)
                  CheckboxListTile(
                    value: _pinnedShortcuts.contains(item.$1),
                    activeColor: BbColors.forest,
                    title: Text(item.$2, style: BbTypography.body(size: 15)),
                    controlAffinity: ListTileControlAffinity.trailing,
                    onChanged: (checked) {
                      if (checked == false && _pinnedShortcuts.length <= 2) {
                        return;
                      }
                      setState(() {
                        if (checked == true) {
                          _pinnedShortcuts.add(item.$1);
                        } else {
                          _pinnedShortcuts.remove(item.$1);
                        }
                      });
                      setSheetState(() {});
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showAvailableFormulaDialog(bool hasBudget) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: BbColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          hasBudget ? 'Cách tính hạn mức còn lại' : 'Cách tính tổng số dư ví',
          style: BbTypography.sectionTitle(size: 22),
        ),
        content: Text(
          hasBudget
              ? 'Hạn mức còn lại = hạn mức ngân sách tháng đã thiết lập trừ tổng chi tiêu đã ghi nhận trong tháng hiện tại. Đây không phải số dư ví.'
              : 'Bạn chưa thiết lập hạn mức tháng nên hệ thống hiển thị tổng số dư hiện có trên các ví của bạn.',
          style: BbTypography.body(size: 14, color: BbColors.muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Đã hiểu'),
          ),
        ],
      ),
    );
  }

  void _showComingSoonDialog(String featureName) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: BbColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(featureName, style: BbTypography.sectionTitle(size: 22)),
        content: Text(
          '$featureName đang trong lộ trình phát triển và chưa kết nối dịch vụ bên thứ ba.',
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
  }

  @override
  Widget build(BuildContext context) {
    final authCtrl = context.watch<AuthController>();
    final user = authCtrl.user;
    if (user == null) {
      return const Scaffold(
        backgroundColor: BbColors.canvas,
        body: SafeArea(
          child: Center(
            child: Text('Vui lòng đăng nhập để xem tổng quan tài chính.'),
          ),
        ),
      );
    }

    final dashCtrl = context.watch<DashboardController>();
    final notifCtrl = context.watch<NotificationController>();
    final tripCtrl = context.watch<TripController>();
    final walletCtrl = context.watch<WalletController>();

    final summary = dashCtrl.summary;
    final spent = summary?.currentMonthTotal ?? 0;
    final budgetLimit = summary?.budgetLimit;
    final hasBudget = budgetLimit != null && budgetLimit > 0;
    final availableToSpend = hasBudget
        ? (budgetLimit - spent)
        : walletCtrl.totalBalance;
    final inflowDisplay = hasBudget ? budgetLimit : walletCtrl.totalBalance;

    final String statusLabel;
    final IconData statusIcon;
    final Color statusBg;
    final Color statusBorder;
    final Color statusFg;
    if (!hasBudget) {
      statusLabel = 'Chưa đặt hạn mức';
      statusIcon = Icons.tune_rounded;
      statusBg = BbColors.glassUiStrong;
      statusBorder = BbColors.glassBorder;
      statusFg = BbColors.inkControl;
    } else if (spent > budgetLimit) {
      statusLabel = 'Vượt hạn mức';
      statusIcon = Icons.warning_amber_rounded;
      statusBg = BbColors.negative.withValues(alpha: 0.12);
      statusBorder = BbColors.negative.withValues(alpha: 0.28);
      statusFg = BbColors.negative;
    } else if ((spent / budgetLimit) >= 0.8) {
      statusLabel = 'Gần hạn mức';
      statusIcon = Icons.schedule_rounded;
      statusBg = BbColors.peachSoft;
      statusBorder = BbColors.starAccent.withValues(alpha: 0.35);
      statusFg = BbColors.ink;
    } else {
      statusLabel = 'Đúng tiến độ';
      statusIcon = Icons.check_circle_outline_rounded;
      statusBg = BbColors.tagFill;
      statusBorder = BbColors.emeraldPositive.withValues(alpha: 0.24);
      statusFg = BbColors.cardBadgeInk;
    }

    // Build chart data from real controller state
    final List<PeriodBarPoint> chartPoints;
    if (_isMonthlyPeriod) {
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

    // Period change calculation from real trend
    String changeText = 'Ổn định';
    if (dashCtrl.monthlyTrend.length >= 2) {
      final prev = dashCtrl
          .monthlyTrend[dashCtrl.monthlyTrend.length - 2]
          .spending
          .toDouble();
      final curr = dashCtrl.monthlyTrend.last.spending.toDouble();
      if (prev > 0) {
        final pct = (((curr - prev) / prev) * 100).round();
        changeText = pct >= 0 ? '+$pct% so kỳ trước' : '$pct% so kỳ trước';
      }
    }

    final Trip? upcomingEvent = tripCtrl.trips.isNotEmpty
        ? tripCtrl.trips.first
        : null;

    final metrics = BbLayoutMetrics.fromWidth(MediaQuery.sizeOf(context).width);
    final bottomPad =
        BbSpacing.dockHeight +
        BbSpacing.dockBottomMargin +
        MediaQuery.paddingOf(context).bottom +
        metrics.bottomPad;

    final topSafePad = MediaQuery.paddingOf(context).top;

    // P3-FINAL-06C: one hero, rendered as a fixed header (see BbPersistentPage).
    HomeHeroHeader hero(BbHeaderPart part, double topPad) => HomeHeroHeader(
      part: part,
      eyebrow: Formatters.formatFullDate(_landscapeTimeController.currentTime),
      eyebrowBuilder: Formatters.formatFullDate,
      eyebrowTrailing: kDebugMode ? _buildDebugPhaseMenu() : null,
      headline: _timeGreetingFor(_landscapeTimeController.currentTime),
      headlineBuilder: _timeGreetingFor,
      subtitle: 'Tổng quan tài chính của ${user.name}.',
      userName: user.name,
      unreadCount: notifCtrl.unreadCount,
      onNotificationsTap: () => NotificationsSheet.show(context),
      onAvatarTap: widget.onNavigateToProfile,
      landscapeTimeController: _landscapeTimeController,
      topPadding: topPad,
      bottomOverlapCard:
          (dashCtrl.state == LoadState.loading && summary == null)
          ? _buildHeroSkeleton(metrics.isCompact)
          : (dashCtrl.state == LoadState.error && summary == null)
          ? SizedBox(
              width: double.infinity,
              child: SupportingGlassSurface(
                recipe: BbPageRecipe.home,
                borderRadius: BbRadii.signatureCard,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 20,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      dashCtrl.errorMessage ??
                          'Không thể tải dữ liệu tổng quan.',
                      textAlign: TextAlign.center,
                      style: BbTypography.body(color: BbColors.negative),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton(
                      onPressed: _loadData,
                      child: const Text('Thử lại'),
                    ),
                  ],
                ),
              ),
            )
          : LuminousSignatureCard(
              key: const ValueKey('home_balance_card'),
              recipe: BbPageRecipe.home,
              // Tapping the balance card opens the user's wallets (inner buttons keep their own action).
              onTap: () => Navigator.of(context).pushNamed(AppRoutes.wallets),
              padding: EdgeInsets.fromLTRB(
                metrics.isCompact ? 16 : 19,
                metrics.isCompact ? 16 : 18,
                metrics.isCompact ? 16 : 19,
                metrics.isCompact ? 16 : 18,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                // Honest label: the amount is either the
                                // remaining monthly limit or the wallet total.
                                hasBudget ? 'Hạn mức còn lại' : 'Tổng số dư ví',
                                key: const ValueKey('home_hero_balance_label'),
                                style: BbTypography.label(
                                  size: 13.5,
                                  color: BbColors.cardLabelInk,
                                  weight: FontWeight.w600,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 4),
                            InkWell(
                              onTap: () =>
                                  _showAvailableFormulaDialog(hasBudget),
                              borderRadius: BorderRadius.circular(12),
                              child: const Padding(
                                padding: EdgeInsets.all(3),
                                child: Icon(
                                  Icons.info_outline_rounded,
                                  size: 16,
                                  color: BbColors.mutedStrong,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: statusBg,
                          borderRadius: BorderRadius.circular(BbRadii.pill),
                          border: Border.all(color: statusBorder, width: 1),
                          boxShadow: BbShadows.ui,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(statusIcon, size: 13.5, color: statusFg),
                            const SizedBox(width: 4),
                            Text(
                              statusLabel,
                              style: BbTypography.metadata(
                                size: 11.5,
                                color: statusFg,
                                weight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      Formatters.formatVND(availableToSpend),
                      style: BbTypography.heroAmount(
                        size: (metrics.heroAmountSize + 3.5).clamp(30.0, 36.0),
                        color: availableToSpend < 0
                            ? BbColors.negative
                            : BbColors.brand,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Divider(
                    color: BbColors.detailDividerCool,
                    height: 1,
                    thickness: 1,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _HeroMetricCol(
                          icon: hasBudget
                              ? Icons.flag_outlined
                              : Icons.account_balance_wallet_outlined,
                          iconColor: BbColors.emeraldPositive,
                          label: hasBudget ? 'Hạn mức tháng' : 'Tổng ví',
                          amount: Formatters.formatVND(inflowDisplay),
                          amountSize: metrics.metricAmountSize,
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 34,
                        color: BbColors.detailDividerCool,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: _HeroMetricCol(
                          icon: Icons.north_east_rounded,
                          iconColor: BbColors.expenseIcon,
                          label: 'Chi tiêu tháng',
                          amount: Formatters.formatVND(spent),
                          amountSize: metrics.metricAmountSize,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
    );

    final compact = BbPersistentPage.isCompact(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BbCanvasShell(
        recipe: BbPageRecipe.home,
        child: BbPersistentPage(
          gutter: metrics.gutter,
          useSafeTop: false,
          topPadding: 0,
          isDark: BbSurfaceTheme.isDark(context),
          bottomInset: bottomPad,
          onRefresh: () async => _loadData(),
          appBar: compact
              ? hero(BbHeaderPart.appBar, topSafePad + 12)
              : hero(BbHeaderPart.all, topSafePad + 12),
          primary: compact ? hero(BbHeaderPart.content, 0) : null,
          slivers: [
            SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: metrics.gutter),
              sliver: SliverList.list(
                children: [
                  const SizedBox(height: BbSpacing.sectionGap),

                  // Favorite features grid (Utility Glass surfaces)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Chức năng yêu thích',
                          style: BbTypography.sectionTitle(
                            size: metrics.isCompact ? 19.5 : 21,
                            color: BbColors.primaryTextOn(
                              Theme.of(context).brightness == Brightness.dark,
                            ),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      TextButton(
                        onPressed: _showCustomizeShortcutsDialog,
                        child: const Text('Tùy chỉnh'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final cols = constraints.maxWidth < 370 ? 2 : 3;
                      final shortcuts = _buildShortcuts(context);
                      return GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: shortcuts.length,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: cols,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          mainAxisExtent: 68,
                        ),
                        itemBuilder: (context, index) => shortcuts[index],
                      );
                    },
                  ),

                  const SizedBox(height: BbSpacing.sectionGap),

                  // Personal Finance Chart + Period Toggle (responsive composition avoids 2-line wrap)
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final title = Text(
                        'Quản lý tài chính cá nhân',
                        style: BbTypography.sectionTitle(
                          size: metrics.isCompact ? 19.5 : 21,
                          color: BbColors.primaryTextOn(
                            Theme.of(context).brightness == Brightness.dark,
                          ),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      );
                      final periodSegment = _PeriodSegment(
                        isMonthly: _isMonthlyPeriod,
                        onChanged: (v) => setState(() => _isMonthlyPeriod = v),
                      );
                      if (constraints.maxWidth < 375) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            title,
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Biểu đồ chi tiêu định kỳ',
                                    style: BbTypography.metadata(
                                      size: 12,
                                      color: BbColors.mutedStrong,
                                    ),
                                  ),
                                ),
                                periodSegment,
                              ],
                            ),
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(child: title),
                          const SizedBox(width: 8),
                          periodSegment,
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                  DataStatusLine(
                    failed: dashCtrl.state == LoadState.error,
                    message: summary == null
                        ? 'Chưa tải được số liệu tháng này; các số 0 bên trên chỉ là chưa có dữ liệu.'
                        : 'Làm mới thất bại, số liệu có thể đã cũ.',
                    onRetry: () => dashCtrl.load(user.id),
                  ),
                  SupportingGlassSurface(
                    recipe: BbPageRecipe.home,
                    key: const Key('personal_finance_card'),
                    borderRadius: BbRadii.card,
                    padding: EdgeInsets.all(metrics.isCompact ? 14 : 16),
                    onTap: () => _openPersonalFinance(),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final stackVertically = constraints.maxWidth < 330;
                        // First load only: no authoritative summary exists yet,
                        // so show bones instead of a fake "0 ₫" and flat chart.
                        // A background refresh keeps the loaded numbers.
                        if (summary == null &&
                            dashCtrl.state != LoadState.error) {
                          return _PersonalFinanceCardBones(
                            stacked: stackVertically,
                          );
                        }
                        final summaryBlock = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _isMonthlyPeriod ? 'Theo tháng' : 'Theo tuần',
                                  style: BbTypography.metadata(
                                    size: 12,
                                    color: BbColors.mutedStrong,
                                  ),
                                ),
                                const Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 18,
                                  color: BbColors.utilityIcon,
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Chi tiêu kỳ',
                              style: BbTypography.metadata(size: 11.5),
                            ),
                            const SizedBox(height: 2),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                Formatters.formatVND(spent),
                                style: BbTypography.secondaryAmount(
                                  size: 21,
                                  color: BbColors.ink,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              hasBudget
                                  ? 'Hạn mức ${Formatters.formatVND(budgetLimit)}'
                                  : 'Chưa thiết lập hạn mức',
                              style: BbTypography.metadata(size: 11.5),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: BbColors.tagFill,
                                borderRadius: BorderRadius.circular(
                                  BbRadii.pill,
                                ),
                              ),
                              child: Text(
                                changeText,
                                style: BbTypography.metadata(
                                  size: 11,
                                  color: BbColors.tagInk,
                                  weight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        );

                        if (stackVertically) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              FinanceComparisonChart(
                                points: chartPoints,
                                height: 120,
                              ),
                              const Divider(
                                height: 22,
                                color: BbColors.detailDividerCool,
                              ),
                              summaryBlock,
                            ],
                          );
                        }

                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              flex: 52,
                              child: FinanceComparisonChart(
                                points: chartPoints,
                                height: 124,
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 118,
                              margin: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              color: BbColors.detailDividerCool,
                            ),
                            Expanded(flex: 48, child: summaryBlock),
                          ],
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: BbSpacing.sectionGap),

                  // Upcoming Event — Quiet Insight / Supporting Surface (subordinate to Hero)
                  if (upcomingEvent != null)
                    InsightSurface(
                      recipe: BbPageRecipe.home,
                      useLavender: true,
                      borderRadius: BbRadii.card,
                      padding: EdgeInsets.all(metrics.isCompact ? 14 : 16),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              TripDetailPage(tripId: upcomingEvent.id ?? 0),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: BbColors.sourceTagFill,
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(
                                color: BbColors.white.withValues(alpha: 0.72),
                                width: 1,
                              ),
                            ),
                            child: const Icon(
                              Icons.celebration_outlined,
                              color: BbColors.sourceTagInk,
                              size: 21,
                            ),
                          ),
                          const SizedBox(width: 13),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'SỰ KIỆN SẮP TỚI',
                                  style: BbTypography.metadata(
                                    size: 10.5,
                                    color: BbColors.sourceTagInk,
                                    weight: FontWeight.w700,
                                  ).copyWith(letterSpacing: 0.7),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  upcomingEvent.name,
                                  style: BbTypography.eventTitle(
                                    size: 19,
                                    color: BbColors.ink,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${Formatters.formatDayMonth(upcomingEvent.startDate)} • '
                                  '${upcomingEvent.budgetLimit != null ? Formatters.formatVND(upcomingEvent.budgetLimit!) : 'Chưa đặt ngân sách'}',
                                  style: BbTypography.metadata(
                                    size: 12,
                                    color: BbColors.mutedStrong,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            color: BbColors.utilityIcon,
                            size: 19,
                          ),
                        ],
                      ),
                    )
                  else
                    SupportingGlassSurface(
                      recipe: BbPageRecipe.home,
                      borderRadius: BbRadii.card,
                      padding: EdgeInsets.all(metrics.isCompact ? 14 : 16),
                      onTap: () =>
                          Navigator.of(context).pushNamed(AppRoutes.trips),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: BbColors.sourceTagFill,
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(
                                color: BbColors.white.withValues(alpha: 0.72),
                                width: 1,
                              ),
                            ),
                            child: const Icon(
                              Icons.event_available_outlined,
                              color: BbColors.sourceTagInk,
                              size: 21,
                            ),
                          ),
                          const SizedBox(width: 13),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Chưa có sự kiện sắp tới',
                                  style: BbTypography.label(
                                    size: 14.5,
                                    color: BbColors.ink,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Tạo ngân sách sự kiện để chi tiêu và chia tiền cùng bạn bè.',
                                  style: BbTypography.metadata(size: 12),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            color: BbColors.utilityIcon,
                            size: 19,
                          ),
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

  List<Widget> _buildShortcuts(BuildContext context) {
    final defs = <String, _ShortcutDef>{
      'digishop': _ShortcutDef(
        label: 'DigiShop',
        icon: Icons.storefront_outlined,
        tileBg: BbColors.tagFill,
        iconColor: BbColors.cardBadgeInk,
        onTap: () => _showComingSoonDialog('DigiShop'),
      ),
      'record': _ShortcutDef(
        label: 'Ghi chép chi tiêu',
        icon: Icons.edit_note_rounded,
        tileBg: BbColors.cardS0,
        iconColor: BbColors.incomeIcon,
        onTap: () {
          if (widget.onOpenRecordExpense != null) {
            widget.onOpenRecordExpense!();
          } else {
            Navigator.of(context).pushNamed(AppRoutes.recordExpense);
          }
        },
      ),
      'groups': _ShortcutDef(
        label: 'Nhóm chi tiêu',
        icon: Icons.groups_outlined,
        tileBg: BbColors.sourceTagFill,
        iconColor: BbColors.expenseIcon,
        onTap: () => Navigator.of(context).pushNamed(AppRoutes.groups),
      ),
      'savings': _ShortcutDef(
        label: 'Tiết kiệm',
        icon: Icons.savings_outlined,
        tileBg: BbColors.tagFill,
        iconColor: BbColors.emeraldPositive,
        onTap: () => _openPersonalFinance(focusSavings: true),
      ),
      'wallets': _ShortcutDef(
        label: 'Ví của tôi',
        icon: Icons.account_balance_wallet_outlined,
        tileBg: BbColors.cardS1,
        iconColor: BbColors.inkControl,
        onTap: () => Navigator.of(context).pushNamed(AppRoutes.wallets),
      ),
      'events': _ShortcutDef(
        label: 'Sự kiện',
        icon: Icons.celebration_outlined,
        tileBg: BbColors.sourceTagFill,
        iconColor: BbColors.sourceTagInk,
        onTap: () => Navigator.of(context).pushNamed(AppRoutes.trips),
      ),
    };

    return defs.entries
        .where((e) => _pinnedShortcuts.contains(e.key))
        .map((e) => _ShortcutTile(def: e.value))
        .toList();
  }

  /// Initial-load placeholder for the hero card: the REAL card chrome with the
  /// same padding and vertical rhythm as the loaded card (label row + status
  /// pill, hero amount, divider, two metrics), so no layout shift. Bones carry
  /// no text, so no amount can be faked.
  Widget _buildHeroSkeleton(bool compact) {
    final hPad = compact ? 16.0 : 19.0;
    final vPad = compact ? 16.0 : 18.0;
    return LuminousSignatureCard(
      recipe: BbPageRecipe.home,
      padding: EdgeInsets.fromLTRB(hPad, vPad, hPad, vPad),
      child: const SkeletonSection(
        semanticLabel: 'Đang tải tổng quan tài chính',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 27,
              child: Row(
                children: [
                  SkeletonBone.line(width: 120, height: 14),
                  Spacer(),
                  SkeletonBone(width: 96, height: 26, radius: BbRadii.pill),
                ],
              ),
            ),
            SizedBox(height: 8),
            SizedBox(
              height: 42,
              child: Align(
                alignment: Alignment.centerLeft,
                child: SkeletonBone(width: 190, height: 32, radius: 10),
              ),
            ),
            SizedBox(height: 14),
            Divider(color: BbColors.detailDividerCool, height: 1, thickness: 1),
            SizedBox(height: 12),
            SizedBox(
              height: 36,
              child: Row(
                children: [
                  SkeletonBone.circle(28),
                  SizedBox(width: 8),
                  Expanded(child: _HeroMetricBones()),
                  SizedBox(width: 1),
                  SkeletonBone.circle(28),
                  SizedBox(width: 8),
                  Expanded(child: _HeroMetricBones()),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Initial-load content of the Home "Chi tiêu kỳ" card: same two layouts, chart
/// height (124/120), divider and summary-block rhythm as the loaded card.
class _PersonalFinanceCardBones extends StatelessWidget {
  final bool stacked;

  const _PersonalFinanceCardBones({required this.stacked});

  @override
  Widget build(BuildContext context) {
    const summary = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 18,
          child: Align(
            alignment: Alignment.centerLeft,
            child: SkeletonBone.line(width: 64, height: 12),
          ),
        ),
        SizedBox(height: 8),
        SkeletonBone.line(width: 56, height: 11),
        SizedBox(height: 6),
        SkeletonBone(width: 110, height: 22, radius: 7),
        SizedBox(height: 10),
        SkeletonBone.line(width: 96, height: 11),
        SizedBox(height: 8),
        SkeletonBone(width: 84, height: 22, radius: BbRadii.pill),
      ],
    );
    return SkeletonSection(
      semanticLabel: 'Đang tải chi tiêu kỳ',
      child: stacked
          ? const Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SkeletonBone(height: 120, radius: 12),
                Divider(height: 22, color: BbColors.detailDividerCool),
                summary,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Expanded(
                  flex: 52,
                  child: SkeletonBone(height: 124, radius: 12),
                ),
                Container(
                  width: 1,
                  height: 118,
                  margin: const EdgeInsets.symmetric(horizontal: 14),
                  color: BbColors.detailDividerCool,
                ),
                const Expanded(flex: 48, child: summary),
              ],
            ),
    );
  }
}

/// Two stacked text lines (label + amount) of one hero metric.
class _HeroMetricBones extends StatelessWidget {
  const _HeroMetricBones();

  @override
  Widget build(BuildContext context) => const Column(
    mainAxisAlignment: MainAxisAlignment.center,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SkeletonBone.line(width: 72, height: 11),
      SizedBox(height: 6),
      SkeletonBone.line(width: 96, height: 14),
    ],
  );
}

class _HeroMetricCol extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String amount;
  final double amountSize;

  const _HeroMetricCol({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.amount,
    this.amountSize = 16,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: BbColors.white.withValues(alpha: 0.62),
            shape: BoxShape.circle,
            border: Border.all(color: BbColors.glassBorderSubtle, width: 1),
          ),
          child: Icon(icon, size: 15, color: iconColor),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: BbTypography.metadata(
                  size: 11.5,
                  color: BbColors.cardMetricLabelInk,
                  weight: FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  amount,
                  style: BbTypography.secondaryAmount(
                    size: amountSize,
                    color: BbColors.ink,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ShortcutDef {
  final String label;
  final IconData icon;
  final Color tileBg;
  final Color iconColor;
  final VoidCallback onTap;

  const _ShortcutDef({
    required this.label,
    required this.icon,
    required this.tileBg,
    required this.iconColor,
    required this.onTap,
  });
}

class _ShortcutTile extends StatelessWidget {
  final _ShortcutDef def;
  const _ShortcutTile({required this.def});

  @override
  Widget build(BuildContext context) {
    return UtilityGlassSurface(
      borderRadius: 16,
      color: BbColors.glassUiSoft,
      borderColor: BbColors.glassBorderSubtle,
      shadows: BbShadows.ui,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      onTap: def.onTap,
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: def.tileBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: BbColors.white.withValues(alpha: 0.72),
                width: 1,
              ),
            ),
            child: Icon(def.icon, size: 17, color: def.iconColor),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              def.label,
              style: BbTypography.label(
                size: 12.5,
                color: BbColors.ink,
                weight: FontWeight.w600,
              ).copyWith(height: 1.18),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _PeriodSegment extends StatelessWidget {
  final bool isMonthly;
  final ValueChanged<bool> onChanged;

  const _PeriodSegment({required this.isMonthly, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: BbColors.glassUi,
        borderRadius: BorderRadius.circular(BbRadii.pill),
        border: Border.all(color: BbColors.glassBorder, width: 1),
        boxShadow: BbShadows.ui,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _SegmentBtn(
            label: 'Tháng',
            selected: isMonthly,
            onTap: () => onChanged(true),
          ),
          _SegmentBtn(
            label: 'Tuần',
            selected: !isMonthly,
            onTap: () => onChanged(false),
          ),
        ],
      ),
    );
  }
}

class _SegmentBtn extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SegmentBtn({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: reduceMotion ? Duration.zero : BbMotion.control,
        curve: BbMotion.defaultCurve,
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? BbColors.emeraldActive : Colors.transparent,
          borderRadius: BorderRadius.circular(BbRadii.pill),
        ),
        child: Text(
          label,
          style: BbTypography.metadata(
            size: 11.5,
            color: selected ? BbColors.white : BbColors.inkControl,
            weight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
