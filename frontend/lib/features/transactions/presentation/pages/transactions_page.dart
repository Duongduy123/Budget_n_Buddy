import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/utils/financial_refresh.dart';
import '../../../../core/constants/formatters.dart';
import '../../../../core/design/app_typography.dart';
import '../../../../core/design/design_tokens.dart';
import '../../../../core/widgets/data_status_line.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/luminous_surfaces.dart';
import '../../../../domain/entities/category.dart';
import '../../../../domain/entities/transaction.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../budgets/presentation/controllers/budget_controller.dart';
import '../../../categories/presentation/controllers/category_controller.dart';
import '../../../notifications/presentation/controllers/notification_controller.dart';
import '../../../notifications/presentation/pages/notifications_sheet.dart';
import '../../../../core/widgets/skeleton/skeleton.dart';
import '../controllers/transaction_controller.dart';
import '../widgets/activity_signature_chart.dart';
import 'record_expense_page.dart';

enum _PeriodOption { all, month, week, today, custom }

class TransactionsPage extends StatefulWidget {
  final VoidCallback? onNavigateToProfile;

  const TransactionsPage({super.key, this.onNavigateToProfile});

  @override
  State<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends State<TransactionsPage> {
  final _scrollCtrl = ScrollController();
  final _searchCtrl = TextEditingController();
  final _searchFocus = FocusNode();

  bool _isCompactScrolled = false;
  bool _searchPinnedOpen = false;
  String _scopeFilter = 'all'; // all | personal | shared | bookmarked
  _PeriodOption _period = _PeriodOption.all;
  DateTime? _customFrom;
  DateTime? _customTo;
  final Set<int> _selectedCategories = {};
  final Set<int> _bookmarkedIds = {};
  final Set<String> _openedGroups = {};
  bool _initializedDefaultGroup = false;
  int? _expandedTxId;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final user = context.read<AuthController>().user;
      if (user != null) {
        context.read<TransactionController>().loadTransactions(user.id);
      }
    });
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients) return;
    final y = _scrollCtrl.offset;
    // Calibrated 155/80 hysteresis matching canonical prototype; updates only on threshold crossing
    final nextScrolled = _isCompactScrolled ? y > 80 : y > 155;
    if (nextScrolled != _isCompactScrolled) {
      setState(() {
        _isCompactScrolled = nextScrolled;
        if (!nextScrolled) _searchPinnedOpen = false;
      });
    }
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  String _periodLabel() {
    switch (_period) {
      case _PeriodOption.month:
        return 'Tháng này';
      case _PeriodOption.week:
        return 'Tuần này';
      case _PeriodOption.today:
        return 'Hôm nay';
      case _PeriodOption.custom:
        if (_customFrom != null && _customTo != null) {
          return '${_shortDate(_customFrom!)} – ${_shortDate(_customTo!)}';
        }
        return 'Tùy chỉnh';
      case _PeriodOption.all:
        return 'Mọi thời gian';
    }
  }

  String _shortDate(DateTime d) {
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    final yy = (d.year % 100).toString().padLeft(2, '0');
    return '$dd/$mm/$yy';
  }

  String? _optionalTime(DateTime d) {
    if (d.hour == 0 && d.minute == 0) return null;
    final hh = d.hour.toString().padLeft(2, '0');
    final mm = d.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  void _applyPeriod(_PeriodOption opt, TransactionController txCtrl) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    setState(() => _period = opt);

    switch (opt) {
      case _PeriodOption.all:
        txCtrl.updateDateRange(null, null);
        break;
      case _PeriodOption.today:
        txCtrl.updateDateRange(
          today,
          DateTime(today.year, today.month, today.day, 23, 59, 59),
        );
        break;
      case _PeriodOption.week:
        final weekStart = today.subtract(Duration(days: today.weekday - 1));
        txCtrl.updateDateRange(
          weekStart,
          DateTime(today.year, today.month, today.day, 23, 59, 59),
        );
        break;
      case _PeriodOption.month:
        final monthStart = DateTime(now.year, now.month, 1);
        txCtrl.updateDateRange(
          monthStart,
          DateTime(today.year, today.month, today.day, 23, 59, 59),
        );
        break;
      case _PeriodOption.custom:
        if (_customFrom != null && _customTo != null) {
          txCtrl.updateDateRange(
            _customFrom,
            DateTime(
              _customTo!.year,
              _customTo!.month,
              _customTo!.day,
              23,
              59,
              59,
            ),
          );
        }
        break;
    }
  }

  Future<void> _openDatePopup(TransactionController txCtrl) async {
    await showDialog<void>(
      context: context,
      barrierColor: BbColors.modalBarrierCool,
      builder: (ctx) {
        var customMode = false;
        DateTime tempFrom =
            _customFrom ?? DateTime.now().subtract(const Duration(days: 7));
        DateTime tempTo = _customTo ?? DateTime.now();

        return StatefulBuilder(
          builder: (ctx, setPopupState) {
            return Dialog(
              backgroundColor: Colors.transparent,
              elevation: 0,
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 24,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 300),
                child: PopupGlassSurface(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!customMode) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                          child: Text(
                            'Khoảng thời gian',
                            style: BbTypography.metadata(
                              size: 12.5,
                              color: BbColors.muted,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ),
                        for (final item in const [
                          (_PeriodOption.all, 'Mọi thời gian'),
                          (_PeriodOption.month, 'Tháng này'),
                          (_PeriodOption.week, 'Tuần này'),
                          (_PeriodOption.today, 'Hôm nay'),
                          (_PeriodOption.custom, 'Tùy chỉnh'),
                        ])
                          _PopupOptionRow(
                            icon: Icons.calendar_today_outlined,
                            label: item.$2,
                            selected: _period == item.$1,
                            trailingChevron: item.$1 == _PeriodOption.custom,
                            onTap: () {
                              if (item.$1 == _PeriodOption.custom) {
                                setPopupState(() => customMode = true);
                              } else {
                                Navigator.pop(ctx);
                                _applyPeriod(item.$1, txCtrl);
                              }
                            },
                          ),
                      ] else ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: BbColors.selectedHeaderFill,
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Row(
                            children: [
                              IconButton(
                                icon: const Icon(
                                  Icons.chevron_left_rounded,
                                  size: 20,
                                ),
                                color: BbColors.inkControl,
                                onPressed: () =>
                                    setPopupState(() => customMode = false),
                                constraints: const BoxConstraints(
                                  minWidth: 32,
                                  minHeight: 32,
                                ),
                                padding: EdgeInsets.zero,
                              ),
                              Text(
                                'Tùy chỉnh khoảng ngày',
                                style: BbTypography.label(
                                  size: 13.5,
                                  color: BbColors.brand,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        _DatePickerField(
                          label: 'Từ ngày',
                          value: Formatters.formatDate(tempFrom),
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: ctx,
                              initialDate: tempFrom,
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2035),
                            );
                            if (picked != null) {
                              setPopupState(() => tempFrom = picked);
                            }
                          },
                        ),
                        const SizedBox(height: 8),
                        _DatePickerField(
                          label: 'Đến ngày',
                          value: Formatters.formatDate(tempTo),
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: ctx,
                              initialDate: tempTo,
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2035),
                            );
                            if (picked != null) {
                              setPopupState(() => tempTo = picked);
                            }
                          },
                        ),
                        if (tempFrom.isAfter(tempTo))
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              'Khoảng ngày không hợp lệ.',
                              style: BbTypography.metadata(
                                size: 11.5,
                                color: BbColors.negative,
                              ),
                            ),
                          ),
                        const SizedBox(height: 10),
                        FilledButton(
                          onPressed: tempFrom.isAfter(tempTo)
                              ? null
                              : () {
                                  _customFrom = tempFrom;
                                  _customTo = tempTo;
                                  Navigator.pop(ctx);
                                  _applyPeriod(_PeriodOption.custom, txCtrl);
                                },
                          child: const Text('Áp dụng'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _openFilterPopup(
    TransactionController txCtrl,
    List<Category> categories,
  ) async {
    await showDialog<void>(
      context: context,
      barrierColor: BbColors.modalBarrierCool,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setPopupState) {
            return Dialog(
              backgroundColor: Colors.transparent,
              elevation: 0,
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 24,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 310,
                  maxHeight: 440,
                ),
                child: PopupGlassSurface(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Bộ lọc giao dịch',
                              style: BbTypography.metadata(
                                size: 12.5,
                                color: BbColors.muted,
                                weight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '${_selectedCategories.length} danh mục',
                              style: BbTypography.metadata(
                                size: 11.5,
                                color: BbColors.emeraldActive,
                                weight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Flexible(
                        child: ListView(
                          shrinkWrap: true,
                          children: [
                            for (final c in categories)
                              Builder(
                                builder: (_) {
                                  final badge = BbCategoryBadgeStyle.resolve(
                                    c.name,
                                  );
                                  final selected = _selectedCategories.contains(
                                    c.id,
                                  );
                                  return _PopupOptionRow(
                                    icon: badge.icon,
                                    iconColor: badge.iconColor,
                                    label: c.name,
                                    selected: selected,
                                    onTap: () {
                                      setState(() {
                                        if (selected) {
                                          _selectedCategories.remove(c.id);
                                        } else {
                                          _selectedCategories.add(c.id);
                                        }
                                      });
                                      setPopupState(() {});
                                    },
                                  );
                                },
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (_selectedCategories.isNotEmpty ||
                          _scopeFilter != 'all')
                        TextButton(
                          onPressed: () {
                            setState(() {
                              _selectedCategories.clear();
                              _scopeFilter = 'all';
                            });
                            txCtrl.updateCategoryFilter(null);
                            setPopupState(() {});
                          },
                          child: const Text('Xóa bộ lọc'),
                        ),
                      FilledButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Xong'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _openSortPopup(TransactionController txCtrl) async {
    await showDialog<void>(
      context: context,
      barrierColor: BbColors.modalBarrierCool,
      builder: (ctx) {
        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 24,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 280),
            child: PopupGlassSurface(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                    child: Text(
                      'Sắp xếp giao dịch',
                      style: BbTypography.metadata(
                        size: 12.5,
                        color: BbColors.muted,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                  for (final opt in const [
                    ('date_desc', 'Mới nhất'),
                    ('date_asc', 'Cũ nhất'),
                    ('amount_desc', 'Số tiền cao nhất'),
                  ])
                    _PopupOptionRow(
                      icon: Icons.swap_vert_rounded,
                      label: opt.$2,
                      selected: txCtrl.sortBy == opt.$1,
                      onTap: () {
                        Navigator.pop(ctx);
                        txCtrl.updateSort(opt.$1);
                      },
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  String _dateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  String _groupTitle(String key) {
    if (key == 'old') return 'Giao dịch trước đó';
    final parts = key.split('-');
    if (parts.length != 3) return key;
    final dt = DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (dt == today) return 'HÔM NAY';
    if (dt == today.subtract(const Duration(days: 1))) return 'HÔM QUA';
    return _shortDate(dt);
  }

  @override
  Widget build(BuildContext context) {
    final txCtrl = context.watch<TransactionController>();
    final catCtrl = context.watch<CategoryController>();
    final budgetCtrl = context.watch<BudgetController>();
    final notifCtrl = context.watch<NotificationController>();
    final user = context.watch<AuthController>().user;

    if (user == null) {
      return const Scaffold(
        backgroundColor: Colors.transparent,
        body: BbCanvasShell(
          recipe: BbPageRecipe.activity,
          child: SafeArea(
            child: Center(child: Text('Vui lòng đăng nhập để xem hoạt động.')),
          ),
        ),
      );
    }

    final filtered = txCtrl.transactions
        .where((tx) {
          if (_scopeFilter == 'personal' && tx.isGroupScoped) return false;
          if (_scopeFilter == 'shared' && !tx.isGroupScoped) return false;
          if (_scopeFilter == 'bookmarked' &&
              (tx.id == null || !_bookmarkedIds.contains(tx.id))) {
            return false;
          }
          if (_selectedCategories.isNotEmpty &&
              !_selectedCategories.contains(tx.categoryId)) {
            return false;
          }
          return true;
        })
        .toList(growable: false);

    int totalSpent = 0;
    int personalSpent = 0;
    int sharedSpent = 0;
    for (final tx in filtered) {
      totalSpent += tx.amount;
      if (!tx.isGroupScoped) {
        personalSpent += tx.amount;
      } else {
        sharedSpent += tx.amount;
      }
    }

    // Monthly utilization is the OFFICIAL matching-month figure (backend month
    // spending against that month's budget), never the filtered subtotal.
    final progress = budgetCtrl.currentProgress;
    final monthlyLimit = progress?.budget.totalLimit ?? 0;
    final double? budgetRatio = (progress != null && monthlyLimit > 0)
        ? (progress.totalSpent / monthlyLimit)
        : null;
    final chartSeries = ActivityChartSeries.fromTransactions(filtered);

    // Recent 7 days grouped cleanly; older items archived under localized warm header
    final now = DateTime.now();
    final todayDate = DateTime(now.year, now.month, now.day);
    final recentCutoff = todayDate.subtract(const Duration(days: 6));

    final groups = <String, List<Transaction>>{};
    for (final tx in filtered) {
      final d = DateTime(tx.date.year, tx.date.month, tx.date.day);
      final key = d.isBefore(recentCutoff) ? 'old' : _dateKey(d);
      groups.putIfAbsent(key, () => []).add(tx);
    }

    final groupKeys = groups.keys.toList()
      ..sort((a, b) {
        if (a == 'old') return 1;
        if (b == 'old') return -1;
        return txCtrl.sortBy == 'date_asc' ? a.compareTo(b) : b.compareTo(a);
      });

    if (!_initializedDefaultGroup && groupKeys.isNotEmpty) {
      _initializedDefaultGroup = true;
      if (groupKeys.first != 'old') {
        _openedGroups.add(groupKeys.first);
      }
    }

    final metrics = BbLayoutMetrics.fromWidth(MediaQuery.sizeOf(context).width);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final bottomPad =
        BbSpacing.dockHeight +
        BbSpacing.dockBottomMargin +
        MediaQuery.paddingOf(context).bottom +
        metrics.bottomPad;

    final hasTags = _selectedCategories.isNotEmpty || _scopeFilter != 'all';
    final showCompactRow = _isCompactScrolled;
    final showSearchField = !_isCompactScrolled || _searchPinnedOpen;

    double pinnedRailHeight =
        14.0 +
        (_isCompactScrolled ? 1.0 : 0.0); // top 4 + bottom 10 + 1px divider
    if (showCompactRow) pinnedRailHeight += 32.0; // compact header + gap
    if (showSearchField) pinnedRailHeight += 49.0; // 40 search + 9 gap
    pinnedRailHeight += 36.0 + 8.0 + 34.0; // controls + gap + chips
    if (hasTags) pinnedRailHeight += 34.0; // tags + gap

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BbCanvasShell(
        recipe: BbPageRecipe.activity,
        child: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            color: BbColors.emeraldActive,
            onRefresh: () => txCtrl.loadTransactions(user.id),
            child: CustomScrollView(
              controller: _scrollCtrl,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    metrics.gutter,
                    metrics.gutter,
                    metrics.gutter,
                    0,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        BbLuminousTopBar(
                          isCompact: metrics.isCompact,
                          unreadCount: notifCtrl.unreadCount,
                          onNotificationsTap: () =>
                              NotificationsSheet.show(context),
                          onProfileTap: widget.onNavigateToProfile,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Hoạt động',
                          style: BbTypography.pageDisplay(
                            size: metrics.pageTitleSize,
                            color: BbColors.primaryTextOn(
                              Theme.of(context).brightness == Brightness.dark,
                            ),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Theo dõi giao dịch và dòng tiền của bạn',
                          style: BbTypography.subtitle(),
                        ),
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                ),

                // Sticky Lightweight Cool Control Rail (Zero BackdropFilter)
                SliverPersistentHeader(
                  pinned: true,
                  delegate: _StickyFilterHeaderDelegate(
                    height: pinnedRailHeight,
                    gutter: metrics.gutter,
                    isScrolled: _isCompactScrolled,
                    child: _buildStickyControls(
                      txCtrl: txCtrl,
                      catCtrl: catCtrl,
                      metrics: metrics,
                      showCompactRow: showCompactRow,
                      showSearchField: showSearchField,
                    ),
                  ),
                ),

                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    metrics.gutter,
                    4,
                    metrics.gutter,
                    bottomPad,
                  ),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      _buildSignatureSummaryCard(
                        filteredCount: filtered.length,
                        totalSpent: totalSpent,
                        personalSpent: personalSpent,
                        sharedSpent: sharedSpent,
                        budgetRatio: budgetRatio,
                        chartSeries: chartSeries,
                        metrics: metrics,
                        // First load only (no authoritative rows yet): bones, not
                        // fake zeros. A refresh keeps the loaded rows/totals.
                        loading:
                            txCtrl.allTransactions.isEmpty &&
                            (txCtrl.state == TransactionLoadState.loading ||
                                txCtrl.state == TransactionLoadState.initial),
                      ),
                      const SizedBox(height: 16),
                      RefreshBar(
                        active:
                            txCtrl.state == TransactionLoadState.loading &&
                            txCtrl.allTransactions.isNotEmpty,
                      ),
                      const SizedBox(height: 0),
                      DataStatusLine(
                        failed:
                            txCtrl.state == TransactionLoadState.error &&
                            txCtrl.allTransactions.isNotEmpty,
                        onRetry: () => txCtrl.loadTransactions(user.id),
                      ),
                      if (txCtrl.state == TransactionLoadState.error &&
                          txCtrl.allTransactions.isEmpty)
                        SupportingGlassSurface(
                          recipe: BbPageRecipe.activity,
                          borderRadius: BbRadii.card,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 24,
                          ),
                          child: EmptyState(
                            icon: Icons.cloud_off_outlined,
                            title: 'Không tải được giao dịch',
                            subtitle:
                                txCtrl.errorMessage ??
                                'Vui lòng kiểm tra kết nối rồi thử lại.',
                            actionLabel: 'Tải lại',
                            onAction: () => txCtrl.loadTransactions(user.id),
                          ),
                        )
                      else if (txCtrl.allTransactions.isEmpty &&
                          (txCtrl.state == TransactionLoadState.loading ||
                              txCtrl.state == TransactionLoadState.initial))
                        SupportingGlassSurface(
                          recipe: BbPageRecipe.activity,
                          borderRadius: BbRadii.card,
                          padding: EdgeInsets.zero,
                          child: const SkeletonRows(
                            count: 5,
                            semanticLabel: 'Đang tải giao dịch',
                          ),
                        )
                      else if (filtered.isEmpty)
                        SupportingGlassSurface(
                          recipe: BbPageRecipe.activity,
                          borderRadius: BbRadii.card,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 24,
                          ),
                          child: EmptyState(
                            icon: Icons.receipt_long_outlined,
                            title: 'Chưa có giao dịch phù hợp',
                            subtitle: 'Thêm chi tiêu mới hoặc điều chỉnh bộ lọc tìm kiếm.',
                            actionLabel: 'Ghi chép chi tiêu',
                            onAction: () => AddExpenseModeSheet.show(context),
                          ),
                        )
                      else
                        for (var gIdx = 0; gIdx < groupKeys.length; gIdx++)
                          _buildGroupSection(
                            key: groupKeys[gIdx],
                            rows: groups[groupKeys[gIdx]]!,
                            isFirst: gIdx == 0,
                            metrics: metrics,
                            reduceMotion: reduceMotion,
                            catCtrl: catCtrl,
                            txCtrl: txCtrl,
                            userId: user.id,
                          ),
                    ]),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStickyControls({
    required TransactionController txCtrl,
    required CategoryController catCtrl,
    required BbLayoutMetrics metrics,
    required bool showCompactRow,
    required bool showSearchField,
  }) {
    final cats = catCtrl.visibleCategories;
    final hasAnyTag = _selectedCategories.isNotEmpty || _scopeFilter != 'all';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showCompactRow) ...[
          SizedBox(
            height: 26,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Hoạt động',
                  style: BbTypography.label(
                    size: 15,
                    color: BbColors.ink,
                    weight: FontWeight.w600,
                  ),
                ),
                Semantics(
                  label: 'Mở tìm kiếm',
                  button: true,
                  child: InkWell(
                    onTap: () {
                      setState(() => _searchPinnedOpen = !_searchPinnedOpen);
                      if (_searchPinnedOpen) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted) _searchFocus.requestFocus();
                        });
                      }
                    },
                    customBorder: const CircleBorder(),
                    child: const Padding(
                      padding: EdgeInsets.all(4),
                      child: Icon(
                        Icons.search_rounded,
                        size: 18,
                        color: BbColors.utilityIcon,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
        ],

        if (showSearchField) ...[
          Container(
            height: 40,
            decoration: BoxDecoration(
              color: BbColors.glassSearch,
              borderRadius: BorderRadius.circular(BbRadii.pill),
              border: Border.all(color: BbColors.glassBorder, width: 1),
              boxShadow: BbShadows.search,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 13),
            child: Row(
              children: [
                const Icon(
                  Icons.search_rounded,
                  size: 17,
                  color: BbColors.muted,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    focusNode: _searchFocus,
                    onChanged: txCtrl.updateSearch,
                    style: BbTypography.body(size: 13.5, color: BbColors.ink),
                    decoration: InputDecoration(
                      isDense: true,
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                      hintText: 'Tìm giao dịch, danh mục...',
                      hintStyle: BbTypography.body(
                        size: 13.5,
                        color: BbColors.placeholder,
                      ),
                    ),
                  ),
                ),
                if (txCtrl.searchQuery.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 16),
                    color: BbColors.muted,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    onPressed: () {
                      _searchCtrl.clear();
                      txCtrl.updateSearch('');
                    },
                  )
                else
                  IconButton(
                    icon: const Icon(Icons.tune_rounded, size: 17),
                    color: BbColors.emeraldActive,
                    tooltip: 'Bộ lọc nâng cao',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    onPressed: () => _openFilterPopup(txCtrl, cats),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 9),
        ],

        // Primary 3 Filter Capsules (1.5 : 1 : 1)
        Row(
          children: [
            Expanded(
              flex: 15,
              child: _CapsuleControlButton(
                icon: Icons.calendar_today_outlined,
                label: _periodLabel(),
                trailingChevron: true,
                active: _period != _PeriodOption.all,
                compact: metrics.isCompact,
                onTap: () => _openDatePopup(txCtrl),
              ),
            ),
            SizedBox(width: metrics.isCompact ? 5 : 7),
            Expanded(
              flex: 10,
              child: _CapsuleControlButton(
                icon: Icons.filter_alt_outlined,
                label: _selectedCategories.isEmpty
                    ? 'Bộ lọc'
                    : 'Lọc (${_selectedCategories.length})',
                active: _selectedCategories.isNotEmpty,
                compact: metrics.isCompact,
                onTap: () => _openFilterPopup(txCtrl, cats),
              ),
            ),
            SizedBox(width: metrics.isCompact ? 5 : 7),
            Expanded(
              flex: 10,
              child: _CapsuleControlButton(
                icon: Icons.swap_vert_rounded,
                label: 'Sắp xếp',
                active: txCtrl.sortBy != 'date_desc',
                compact: metrics.isCompact,
                onTap: () => _openSortPopup(txCtrl),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Horizontal Type / Scope Chips
        SizedBox(
          height: 34,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final chip in const [
                ('all', 'Tất cả', null),
                ('personal', 'Cá nhân', Icons.person_outline_rounded),
                ('shared', 'Chia sẻ', Icons.group_outlined),
                ('bookmarked', 'Đánh dấu', Icons.star_outline_rounded),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: _TypeChip(
                    label: chip.$2,
                    icon: chip.$3,
                    selected: _scopeFilter == chip.$1,
                    onTap: () => setState(() => _scopeFilter = chip.$1),
                  ),
                ),
            ],
          ),
        ),

        if (hasAnyTag) ...[
          const SizedBox(height: 6),
          SizedBox(
            height: 28,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                if (_scopeFilter != 'all')
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: _ActiveFilterTag(
                      label: switch (_scopeFilter) {
                        'personal' => 'Cá nhân',
                        'shared' => 'Chia sẻ',
                        'bookmarked' => 'Đánh dấu',
                        _ => '',
                      },
                      isSourceStyle: true,
                      onRemove: () => setState(() => _scopeFilter = 'all'),
                    ),
                  ),
                for (final catId in _selectedCategories)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: _ActiveFilterTag(
                      label: catCtrl.resolve(catId)?.name ?? 'Danh mục',
                      onRemove: () =>
                          setState(() => _selectedCategories.remove(catId)),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSignatureSummaryCard({
    required int filteredCount,
    required int totalSpent,
    required int personalSpent,
    required int sharedSpent,
    required double? budgetRatio,
    required ActivityChartSeries chartSeries,
    required BbLayoutMetrics metrics,
    bool loading = false,
  }) {
    final isOverBudget = budgetRatio != null && budgetRatio > 1.0;
    final progressFillFraction = budgetRatio != null
        ? budgetRatio.clamp(0.0, 1.0)
        : (totalSpent > 0 ? (personalSpent / totalSpent).clamp(0.0, 1.0) : 0.0);

    final ratioLeftLabel = budgetRatio != null
        ? 'Đã dùng ${(budgetRatio * 100).toStringAsFixed(1)}% hạn mức tháng'
        : (totalSpent > 0 ? 'Tỷ trọng cá nhân / chia sẻ' : 'Chưa có chi tiêu');
    final ratioRightLabel = budgetRatio != null
        ? (budgetRatio <= 1.0
              ? 'Còn lại ${((1.0 - budgetRatio) * 100).toStringAsFixed(1)}%'
              : 'Vượt ${((budgetRatio - 1.0) * 100).toStringAsFixed(1)}%')
        : (totalSpent > 0
              ? '${((personalSpent / totalSpent) * 100).round()}% · ${((sharedSpent / totalSpent) * 100).round()}%'
              : '');

    return LuminousSignatureCard(
      padding: metrics.signatureCardPadding,
      chartHeight: metrics.chartHeight,
      chartHorizontalInset: metrics.chartHorizontalInset,
      chartBottomInset: metrics.chartBottomInset,
      chartLayer: ActivitySignatureChart(
        series: chartSeries,
        omitZeroPersonalBars: _scopeFilter != 'shared',
      ),
      child: SkeletonWhen(
        loading: loading,
        label: 'Đang tải tổng chi',
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Tổng chi theo bộ lọc',
                  style: BbTypography.metadata(
                    size: 12.5,
                    color: BbColors.cardLabelInk,
                    weight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9.5,
                  vertical: 3.5,
                ),
                decoration: BoxDecoration(
                  color: BbColors.white.withValues(alpha: 0.68),
                  borderRadius: BorderRadius.circular(BbRadii.pill),
                  border: Border.all(
                    color: BbColors.white.withValues(alpha: 0.88),
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: BbColors.countShadowCool,
                      blurRadius: 2,
                      offset: Offset(0, 1),
                    ),
                  ],
                ),
                child: loading
                    ? const SkeletonBone.line(width: 56, height: 12)
                    : Text(
                        '$filteredCount giao dịch',
                        style: BbTypography.metadata(
                          size: 11.5,
                          color: BbColors.cardBadgeInk,
                          weight: FontWeight.w600,
                        ),
                      ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (loading)
            SizedBox(
              height: metrics.heroAmountSize * 1.2,
              child: Align(
                alignment: Alignment.centerLeft,
                child: SkeletonBone(
                  width: 170,
                  height: metrics.heroAmountSize * 0.85,
                  radius: 10,
                ),
              ),
            )
          else
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                totalSpent > 0 ? '−${Formatters.formatVND(totalSpent)}' : '0 ₫',
                style: BbTypography.heroAmount(
                  size: metrics.heroAmountSize,
                  color: isOverBudget ? BbColors.negative : BbColors.brand,
                ),
              ),
            ),
          const SizedBox(height: 13),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.person_outline_rounded,
                          size: 14,
                          color: BbColors.incomeIcon,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            'Chi cá nhân',
                            style: BbTypography.metadata(
                              size: 12,
                              color: BbColors.cardMetricLabelInk,
                              weight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    if (loading)
                      SizedBox(
                        height: metrics.metricAmountSize * 1.25,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: SkeletonBone(
                            width: 86,
                            height: metrics.metricAmountSize * 0.9,
                            radius: 7,
                          ),
                        ),
                      )
                    else
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          Formatters.formatVND(personalSpent),
                          style: BbTypography.secondaryAmount(
                            size: metrics.metricAmountSize,
                            color: BbColors.brand,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.group_outlined,
                          size: 14,
                          color: BbColors.expenseIcon,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            'Chi chia sẻ',
                            style: BbTypography.metadata(
                              size: 12,
                              color: BbColors.cardMetricLabelInk,
                              weight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    if (loading)
                      SizedBox(
                        height: metrics.metricAmountSize * 1.25,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: SkeletonBone(
                            width: 86,
                            height: metrics.metricAmountSize * 0.9,
                            radius: 7,
                          ),
                        ),
                      )
                    else
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          Formatters.formatVND(sharedSpent),
                          style: BbTypography.secondaryAmount(
                            size: metrics.metricAmountSize,
                            color: BbColors.ink,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            height: 6,
            decoration: BoxDecoration(
              color: BbColors.incomeAccent.withValues(alpha: 0.34),
              borderRadius: BorderRadius.circular(BbRadii.pill),
            ),
            clipBehavior: Clip.antiAlias,
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: progressFillFraction,
              child: Container(
                decoration: BoxDecoration(
                  gradient: isOverBudget
                      ? BbMaterials.ratioExceededGradient
                      : BbMaterials.ratioProgressGradient,
                  borderRadius: BorderRadius.circular(BbRadii.pill),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: loading
                    ? const SizedBox(
                        height: 15,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: SkeletonBone.line(width: 130, height: 11),
                        ),
                      )
                    : Text(
                        ratioLeftLabel,
                        style: BbTypography.metadata(
                          size: 11.5,
                          color: BbColors.cardRatioInk,
                          weight: FontWeight.w500,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
              ),
              if (!loading && ratioRightLabel.isNotEmpty) ...[
                const SizedBox(width: 8),
                Text(
                  ratioRightLabel,
                  style: BbTypography.metadata(
                    size: 11.5,
                    color: isOverBudget
                        ? BbColors.negative
                        : BbColors.cardRatioInk,
                    weight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildGroupSection({
    required String key,
    required List<Transaction> rows,
    required bool isFirst,
    required BbLayoutMetrics metrics,
    required bool reduceMotion,
    required CategoryController catCtrl,
    required TransactionController txCtrl,
    required int userId,
  }) {
    final isArchive = key == 'old';
    final isOpen = _openedGroups.contains(key);
    final groupTotal = rows.fold<int>(0, (sum, tx) => sum + tx.amount);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: isArchive ? 16 : (isFirst ? 0 : 10)),
        if (isArchive)
          ArchiveHeaderSurface(
            onTap: () {
              setState(() {
                isOpen ? _openedGroups.remove(key) : _openedGroups.add(key);
              });
            },
            child: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: BbColors.historyBadge,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: const Icon(
                    Icons.access_time_rounded,
                    size: 16,
                    color: BbColors.historyInk,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'LỊCH SỬ · ${rows.length} GIAO DỊCH',
                        style: BbTypography.metadata(
                          size: 10.5,
                          color: BbColors.historyInk,
                          weight: FontWeight.w600,
                        ).copyWith(letterSpacing: 0.35),
                      ),
                      const SizedBox(height: 1.5),
                      Text(
                        'Giao dịch trước đó',
                        style: BbTypography.label(
                          size: 13.5,
                          color: BbColors.ink,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  isOpen
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: BbColors.historyInk,
                ),
              ],
            ),
          )
        else
          UtilityGlassSurface(
            borderRadius: BbRadii.groupHeader,
            color: BbColors.glassUiSoft,
            borderColor: BbColors.glassBorderSubtle,
            shadows: const [],
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            onTap: () {
              setState(() {
                isOpen ? _openedGroups.remove(key) : _openedGroups.add(key);
              });
            },
            child: Row(
              children: [
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: BbColors.incomeAccent.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.calendar_today_outlined,
                    size: 13.5,
                    color: BbColors.groupCalInk,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    '${_groupTitle(key)} · ${rows.length} GIAO DỊCH',
                    style: BbTypography.metadata(
                      size: 11,
                      color: BbColors.groupLabelInk,
                      weight: FontWeight.w600,
                    ).copyWith(letterSpacing: 0.35),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  '−${Formatters.formatVND(groupTotal)}',
                  style: BbTypography.uiAmount(
                    size: 12.5,
                    color: BbColors.groupMoneyNegInk,
                    weight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  isOpen
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  size: 17,
                  color: BbColors.groupChevronInk,
                ),
              ],
            ),
          ),

        // Lazy expanded entries rendered only when group is opened
        if (isOpen)
          for (var i = 0; i < rows.length; i++)
            _buildTransactionEntry(
              tx: rows[i],
              isArchive: isArchive,
              isLast: i == rows.length - 1,
              isCompact: metrics.isCompact,
              reduceMotion: reduceMotion,
              catCtrl: catCtrl,
              txCtrl: txCtrl,
              userId: userId,
            ),
      ],
    );
  }

  Widget _buildTransactionEntry({
    required Transaction tx,
    required bool isArchive,
    required bool isLast,
    required bool isCompact,
    required bool reduceMotion,
    required CategoryController catCtrl,
    required TransactionController txCtrl,
    required int userId,
  }) {
    final cat = catCtrl.resolve(tx.categoryId);
    final catName = cat?.name ?? 'Khác';
    final badge = BbCategoryBadgeStyle.resolve(catName, title: tx.title);
    final isExpanded = tx.id != null && _expandedTxId == tx.id;
    final isBookmarked = tx.id != null && _bookmarkedIds.contains(tx.id);
    final scopeText = tx.isGroupScoped ? 'Chia sẻ' : 'Cá nhân';
    final timeStr = _optionalTime(tx.date);
    final metaParts = <String>[
      catName,
      scopeText,
      if (isArchive) _shortDate(tx.date),
      ?timeStr,
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            key: ValueKey('activity_tx_row_${tx.id ?? tx.title}'),
            onTap: () {
              if (tx.id == null) return;
              setState(() {
                _expandedTxId = isExpanded ? null : tx.id;
              });
            },
            hoverColor: BbColors.white.withValues(alpha: 0.64),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isCompact ? 4 : 6,
                vertical: isCompact ? 10 : 11,
              ),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: badge.fill,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: BbColors.white.withValues(alpha: 0.7),
                        width: 1,
                      ),
                    ),
                    child: Icon(badge.icon, size: 18, color: badge.iconColor),
                  ),
                  SizedBox(width: isCompact ? 9 : 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                tx.title,
                                style: BbTypography.body(
                                  size: 14,
                                  weight: FontWeight.w600,
                                  // Readable in dark mode too (live smoke).
                                  color: BbColors.primaryTextOn(
                                    Theme.of(context).brightness ==
                                        Brightness.dark,
                                  ),
                                  height: 1.3,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (isBookmarked) ...[
                              const SizedBox(width: 5),
                              const Icon(
                                Icons.star_rounded,
                                size: 13.5,
                                color: BbColors.starAccent,
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          metaParts.join(' · '),
                          style: BbTypography.metadata(
                            size: 12,
                            color: BbColors.txSubInk,
                            weight: FontWeight.w400,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '−${Formatters.formatVND(tx.amount)}',
                    style: BbTypography.uiAmount(
                      size: 13.5,
                      color: BbColors.ink,
                      weight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: reduceMotion ? Duration.zero : BbMotion.control,
          curve: BbMotion.easeCurve,
          alignment: Alignment.topCenter,
          child: isExpanded
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                  child: SupportingGlassSurface(
                    recipe: BbPageRecipe.activity,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _DetailRow(label: 'Danh mục', value: catName),
                        _DetailRow(
                          label: 'Ngày',
                          value: Formatters.formatFullDate(tx.date),
                        ),
                        if (tx.paymentMethod != null)
                          _DetailRow(
                            label: 'Thanh toán',
                            value: tx.paymentMethod!,
                          ),
                        _DetailRow(label: 'Phân loại', value: scopeText),
                        if (tx.note != null && tx.note!.isNotEmpty)
                          _DetailRow(label: 'Ghi chú', value: tx.note!),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            if (tx.id != null)
                              _DetailPillButton(
                                icon: isBookmarked
                                    ? Icons.star_rounded
                                    : Icons.star_outline_rounded,
                                iconColor: isBookmarked
                                    ? BbColors.starAccent
                                    : BbColors.inkControl,
                                label: isBookmarked
                                    ? 'Bỏ đánh dấu'
                                    : 'Đánh dấu giao dịch',
                                onTap: () {
                                  setState(() {
                                    isBookmarked
                                        ? _bookmarkedIds.remove(tx.id!)
                                        : _bookmarkedIds.add(tx.id!);
                                  });
                                },
                              ),
                            if (tx.id != null && tx.userId == userId)
                              _DetailPillButton(
                                icon: Icons.edit_outlined,
                                iconColor: BbColors.ink,
                                textColor: BbColors.ink,
                                label: 'Sửa',
                                onTap: () async {
                                  final saved = await Navigator.of(context)
                                      .push<bool>(
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              RecordExpensePage(existing: tx),
                                        ),
                                      );
                                  if (saved == true && mounted) {
                                    setState(() => _expandedTxId = null);
                                  }
                                },
                              ),
                            if (tx.id != null)
                              _DetailPillButton(
                                icon: Icons.delete_outline_rounded,
                                iconColor: BbColors.negative,
                                textColor: BbColors.negative,
                                label: 'Xóa',
                                onTap: () async {
                                  final confirmed = await showDialog<bool>(
                                    context: context,
                                    builder: (ctx) => AlertDialog(
                                      title: const Text('Xóa giao dịch?'),
                                      content: Text(
                                        'Giao dịch "${tx.title}" sẽ bị xóa và số dư ví được hoàn lại theo máy chủ.',
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(ctx, false),
                                          child: const Text('Hủy'),
                                        ),
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(ctx, true),
                                          child: const Text('Xóa'),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (confirmed != true || !mounted) return;
                                  final ok = await txCtrl.deleteTransaction(
                                    tx.id!,
                                  );
                                  if (!mounted) return;
                                  if (!ok) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          txCtrl.errorMessage ??
                                              'Không thể xóa giao dịch.',
                                        ),
                                      ),
                                    );
                                    return;
                                  }
                                  setState(() => _expandedTxId = null);
                                  // The refund is the server's: re-read wallets
                                  // (never add it locally) plus the summaries.
                                  final refreshed =
                                      await FinancialRefresh.afterExpenseChange(
                                        context,
                                        userId,
                                      );
                                  if (!refreshed && mounted) {
                                    FinancialRefresh.showRefreshWarning(
                                      context,
                                      userId,
                                      saved: 'Đã xóa',
                                    );
                                  }
                                },
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),
        if (!isLast)
          const Divider(color: BbColors.divider, height: 1, thickness: 1),
      ],
    );
  }
}

class _StickyFilterHeaderDelegate extends SliverPersistentHeaderDelegate {
  final double height;
  final double gutter;
  final bool isScrolled;
  final Widget child;

  const _StickyFilterHeaderDelegate({
    required this.height,
    required this.gutter,
    required this.isScrolled,
    required this.child,
  });

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    // Light mode: the rail only needs an opaque fill while content actually
    // scrolls beneath it. At rest it is transparent so the Aqua Pearl canvas
    // shows through (no flat band with hard edges); once pinned it uses the
    // recipe canvas tone instead of the generic blue. Dark mode is unchanged.
    final dark = Theme.of(context).brightness == Brightness.dark;
    final pinned = isScrolled || overlapsContent;
    final Color railFill;
    if (dark) {
      railFill = isScrolled
          ? BbColors.stickyRailScrolledBg
          : BbColors.stickyRailBg;
    } else if (pinned) {
      // Fully opaque: content scrolls beneath, so no ghosting may show through.
      railFill = BbPageAtmosphere.of(BbPageRecipe.activity)!.canvasMid;
    } else {
      railFill = Colors.transparent;
    }
    return SizedBox(
      height: height,
      child: Container(
        alignment: Alignment.topCenter,
        decoration: BoxDecoration(
          color: railFill,
          border: isScrolled
              ? const Border(
                  bottom: BorderSide(
                    color: BbColors.glassBorderSubtle,
                    width: 1,
                  ),
                )
              : null,
          boxShadow: isScrolled ? BbShadows.stickyScrolled : null,
        ),
        padding: EdgeInsets.fromLTRB(gutter, 4, gutter, 10),
        child: child,
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _StickyFilterHeaderDelegate oldDelegate) =>
      oldDelegate.height != height ||
      oldDelegate.gutter != gutter ||
      oldDelegate.isScrolled != isScrolled ||
      oldDelegate.child != child;
}

class _CapsuleControlButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool trailingChevron;
  final bool active;
  final bool compact;
  final VoidCallback onTap;

  const _CapsuleControlButton({
    required this.icon,
    required this.label,
    this.trailingChevron = false,
    required this.active,
    required this.compact,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = active ? BbColors.white : BbColors.inkControl;
    return Material(
      color: active ? BbColors.emeraldActive : BbColors.glassUi,
      shape: StadiumBorder(
        side: BorderSide(
          color: active ? Colors.transparent : BbColors.glassBorder,
          width: 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Container(
          height: 36,
          padding: EdgeInsets.symmetric(horizontal: compact ? 9 : 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(BbRadii.pill),
            boxShadow: active ? BbShadows.activeCapsule : BbShadows.ui,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 14, color: fg),
              SizedBox(width: compact ? 4 : 5),
              Flexible(
                child: Text(
                  label,
                  style: BbTypography.metadata(
                    size: compact ? 12 : 12.5,
                    color: fg,
                    weight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (trailingChevron) ...[
                const SizedBox(width: 3),
                Icon(Icons.keyboard_arrow_down_rounded, size: 15, color: fg),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TypeChip extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  const _TypeChip({
    required this.label,
    this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = selected ? BbColors.white : BbColors.mutedStrong;
    return Material(
      color: selected ? BbColors.emeraldActive : BbColors.glassUiSoft,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? Colors.transparent : BbColors.glassBorder,
          width: 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 11.5),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 13.5, color: fg),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: BbTypography.metadata(
                  size: 12,
                  color: fg,
                  weight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActiveFilterTag extends StatelessWidget {
  final String label;
  final bool isSourceStyle;
  final VoidCallback onRemove;

  const _ActiveFilterTag({
    required this.label,
    this.isSourceStyle = false,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final bg = isSourceStyle ? BbColors.sourceTagFill : BbColors.tagFill;
    final fg = isSourceStyle ? BbColors.sourceTagInk : BbColors.tagInk;
    final border = isSourceStyle
        ? BbColors.expenseAccent.withValues(alpha: 0.45)
        : BbColors.incomeAccent.withValues(alpha: 0.42);

    return Material(
      color: bg,
      shape: StadiumBorder(side: BorderSide(color: border, width: 1)),
      child: InkWell(
        onTap: onRemove,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: BbTypography.metadata(
                  size: 11.5,
                  color: fg,
                  weight: FontWeight.w500,
                ),
              ),
              const SizedBox(width: 5),
              Icon(Icons.close_rounded, size: 12, color: fg),
            ],
          ),
        ),
      ),
    );
  }
}

class _PopupOptionRow extends StatelessWidget {
  final IconData icon;
  final Color? iconColor;
  final String label;
  final bool selected;
  final bool trailingChevron;
  final VoidCallback onTap;

  const _PopupOptionRow({
    required this.icon,
    this.iconColor,
    required this.label,
    required this.selected,
    this.trailingChevron = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? BbColors.selectedOptionFill : Colors.transparent,
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        onTap: onTap,
        hoverColor: BbColors.hoverOptionFill,
        borderRadius: BorderRadius.circular(11),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 16,
                  color:
                      iconColor ??
                      (selected ? BbColors.brand : BbColors.mutedStrong),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    label,
                    style: BbTypography.body(
                      size: 13.5,
                      color: selected ? BbColors.brand : BbColors.ink,
                      weight: selected ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
                if (selected)
                  const Icon(
                    Icons.check_rounded,
                    size: 16,
                    color: BbColors.emeraldActive,
                  )
                else if (trailingChevron)
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 16,
                    color: BbColors.muted,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DatePickerField extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback onTap;

  const _DatePickerField({
    required this.label,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: BbTypography.metadata(
            size: 12,
            color: BbColors.muted,
            weight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            decoration: BoxDecoration(
              color: BbColors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: BbColors.glassBorder),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(value, style: BbTypography.body(size: 13.5)),
                const Icon(
                  Icons.calendar_today_outlined,
                  size: 15,
                  color: BbColors.muted,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _DetailPillButton extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color? textColor;
  final String label;
  final VoidCallback onTap;

  const _DetailPillButton({
    required this.icon,
    required this.iconColor,
    this.textColor,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: BbColors.detailActionFill,
      shape: const StadiumBorder(
        side: BorderSide(color: BbColors.glassBorder, width: 1),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: iconColor),
              const SizedBox(width: 6),
              Text(
                label,
                style: BbTypography.metadata(
                  size: 12.5,
                  color: textColor ?? BbColors.inkControl,
                  weight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 5.5),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: BbColors.detailDividerCool)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: BbTypography.metadata(size: 12.5, color: BbColors.muted),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: BbTypography.body(
                size: 12.5,
                color: BbColors.ink,
                weight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
