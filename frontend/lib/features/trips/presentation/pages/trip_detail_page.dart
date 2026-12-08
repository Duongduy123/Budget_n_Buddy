import 'dart:async';
import 'dart:math' as math;

import 'package:intl/intl.dart';

import '../../../budgets/presentation/widgets/category_limits_dialog.dart';
import '../widgets/expense_detail_sheet.dart';
import '../../../groups/presentation/controllers/group_budget_controller.dart';
import '../../../groups/presentation/controllers/group_workspace_controller.dart';
import '../../../groups/presentation/widgets/member_import_widgets.dart';
import '../../../payments/presentation/pages/debts_page.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/formatters.dart';
import '../../../../core/utils/vnd_amount.dart';
import '../../../../core/design/app_typography.dart';
import '../../../../core/design/design_tokens.dart';
import '../../../../core/widgets/brand_header.dart';
import '../../../../core/widgets/luminous_surfaces.dart';
import '../../../../domain/entities/category.dart';
import '../../../../domain/entities/group_budget.dart';
import '../../../../domain/repos/group_budget_repo.dart';
import '../../../../core/utils/financial_refresh.dart';
import '../../../../domain/entities/transaction.dart';
import '../../../../domain/entities/trip.dart';
import '../../../../domain/repos/trip_repo.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../categories/presentation/controllers/category_controller.dart';
import '../../../transactions/presentation/controllers/transaction_controller.dart';
import '../../../transactions/presentation/pages/record_expense_page.dart';
import '../controllers/event_workspace_controller.dart';
import '../controllers/trip_controller.dart';
import '../widgets/add_trip_member_dialog.dart';
import '../../../../core/widgets/persistent_page_layout.dart';
import '../../../../core/widgets/skeleton/skeleton.dart';
import '../widgets/event_cover.dart';

// The standalone group workspace reuses this page's private presentation
// (surfaces, rows, tabs, summary card) so both screens share one visual
// language. It is a part of this library on purpose: no second copy of them.
part 'group_detail_page.dart';

// Golden Journey Workspace tokens that are specific to this page (from the
// approved Design Lab 06 reference). Page atmosphere/surfaces come from
// BbPageRecipe.event.
const Color _kGreen = Color(0xFF0A5D4B);
const Color _kLeaderBg = Color(0xFFE9DFC5); // champagne "Trưởng nhóm"
const Color _kLeaderInk = Color(0xFF64502A);
const Color _kMemberBg = Color(0xFFD4EAE3); // sage "Thành viên"
const Color _kWarmTile = Color(0xFFF0E5CF);
const Color _kSageTile = Color(0xFFD6EAE3);
const Color _kLabel = Color(0xFF45616A);
const Color _kSoft = Color(0xFF5A7078);
const int _kExpensePage = 40;

/// Event Details — Golden Journey Workspace: cover hero, Golden Horizon budget
/// summary and a three-tab workspace (Tổng quan / Thành viên / Chi tiêu).
class TripDetailPage extends StatefulWidget {
  final int tripId;

  const TripDetailPage({super.key, required this.tripId});

  @override
  State<TripDetailPage> createState() => _TripDetailPageState();
}

class _TripDetailPageState extends State<TripDetailPage> {
  late final EventWorkspaceController _ws;
  final ValueNotifier<int> _tab = ValueNotifier<int>(0);
  final GlobalKey _menuKey = GlobalKey();
  int _expenseShown = _kExpensePage;

  @override
  void initState() {
    super.initState();
    _ws = EventWorkspaceController(context.read<TripRepo>(), widget.tripId)
      ..load();
  }

  @override
  void dispose() {
    _ws.dispose();
    _tab.dispose();
    super.dispose();
  }

  // ── Data ────────────────────────────────────────────────────────────────

  /// Event-wide expenses. In API mode these come from the event endpoint. In
  /// unavailable-source mode the source cannot provide an event ledger, so the
  /// session-local transaction list filtered by event is used and the page
  /// discloses it ("Dữ liệu demo").
  List<Transaction> _expensesFor(Trip trip, TransactionController txCtrl) {
    final list = List<Transaction>.of(
      _ws.transactions ??
          txCtrl.allTransactions.where((t) => t.tripId == trip.id),
    );
    list.sort((a, b) {
      final byDate = b.date.compareTo(a.date);
      return byDate != 0 ? byDate : (b.id ?? 0).compareTo(a.id ?? 0);
    });
    return list;
  }

  // ── Build ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final tripCtrl = context.watch<TripController>();
    final trip = tripCtrl.findById(widget.tripId);
    final isDark = BbSurfaceTheme.isDark(context);

    if (trip == null) {
      return _NotFound(loading: tripCtrl.isLoading);
    }

    final user = context.watch<AuthController>().user;
    final txCtrl = context.watch<TransactionController>();
    final cats = context.watch<CategoryController>().categories;
    final metrics = BbLayoutMetrics.fromWidth(MediaQuery.sizeOf(context).width);
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final footerHeight = 45 + 10 + (safeBottom > 14 ? safeBottom : 14);
    final atmos = BbPageAtmosphere.of(BbPageRecipe.event)!;
    final tripIndex = tripCtrl.trips.indexWhere((t) => t.id == trip.id);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BbCanvasShell(
        recipe: BbPageRecipe.event,
        child: ListenableBuilder(
          listenable: _ws,
          builder: (context, _) {
            final expenses = _expensesFor(trip, txCtrl);
            final figures = _Figures.of(trip, expenses, _ws.summaries);
            final sessionLocal = _ws.isSessionLocal;
            final isLeader = trip.members.any(
              (m) => m.userId == user?.id && _isLeader(m),
            );

            return Stack(
              children: [
                Positioned.fill(
                  child: BbPersistentPage(
                    gutter: metrics.gutter,
                    isDark: isDark,
                    onRefresh: () => _ws.load(silent: true),
                    appBar: _Header(
                      menuKey: _menuKey,
                      onBack: () => Navigator.of(context).pop(),
                      onMenu: () => _openMenu(
                        context,
                        trip,
                        tripCtrl,
                        canEditBudget: isLeader,
                      ),
                    ),
                    primary: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Crumb(sessionLocal: sessionLocal),
                        const SizedBox(height: 8),
                        _CoverHero(
                          trip: trip,
                          compact: metrics.isCompact,
                          asset: eventCoverAsset(trip.name, tripIndex),
                        ),
                      ],
                    ),
                    slivers: [
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          metrics.gutter,
                          2,
                          metrics.gutter,
                          12,
                        ),
                        sliver: SliverToBoxAdapter(
                          child: _BudgetSummary(figures: figures),
                        ),
                      ),
                      SliverPersistentHeader(
                        pinned: true,
                        delegate: _TabsDelegate(
                          tab: _tab,
                          gutter: metrics.gutter,
                          solid: atmos.canvasMid,
                          isDark: isDark,
                        ),
                      ),
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          metrics.gutter,
                          2,
                          metrics.gutter,
                          footerHeight + 24,
                        ),
                        sliver: SliverToBoxAdapter(
                          child: ValueListenableBuilder<int>(
                            valueListenable: _tab,
                            builder: (context, tab, _) => switch (tab) {
                              0 => _buildOverview(
                                context,
                                trip,
                                figures,
                                expenses,
                                cats,
                                user?.id,
                                sessionLocal,
                              ),
                              1 => _buildMembers(
                                context,
                                trip,
                                tripCtrl,
                                figures,
                                sessionLocal,
                              ),
                              _ => _buildExpenses(
                                context,
                                trip,
                                figures,
                                expenses,
                                cats,
                                sessionLocal,
                              ),
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: _BottomAction(
                    gutter: metrics.gutter,
                    isDark: isDark,
                    onPressed: () => _addExpense(context, trip),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  // ── Tabs ────────────────────────────────────────────────────────────────

  Widget _buildOverview(
    BuildContext context,
    Trip trip,
    _Figures f,
    List<Transaction> expenses,
    List<Category> cats,
    int? userId,
    bool sessionLocal,
  ) {
    final recent = expenses.take(2).toList();
    final me = f.summaryOf(userId);
    final hasSettlement =
        me != null &&
        me.active &&
        (me.outstandingPayable > 0 || me.outstandingReceivable > 0);

    return Column(
      key: const ValueKey('tab_overview'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _MiniCard(
                onTap: () => _tab.value = 1,
                icon: Icons.group_outlined,
                label: 'Thành viên',
                value: '${trip.members.length} người',
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: _MiniCard(
                icon: Icons.account_balance_wallet_outlined,
                label: f.hasLimit ? 'Dự kiến/người' : 'Tổng đã chi',
                value: f.hasLimit
                    ? (f.perPerson == null
                          ? '—'
                          : Formatters.formatVND(f.perPerson!))
                    : Formatters.formatVND(f.spent),
              ),
            ),
          ],
        ),
        _SectionHead(
          title: 'Chi tiêu gần đây',
          actionLabel: 'Xem tất cả →',
          onAction: () => _tab.value = 2,
        ),
        if (_ws.isLoading && _ws.transactions == null)
          const _LoadingBlock()
        else if (_ws.hasError)
          _ErrorBlock(message: _ws.errorMessage!, onRetry: _ws.load)
        else if (recent.isEmpty)
          const _EmptyBlock(
            title: 'Chưa có khoản chi',
            message: 'Ghi lại khoản chi đầu tiên của sự kiện.',
          )
        else
          _Surface(
            child: Column(
              children: [
                for (var i = 0; i < recent.length; i++)
                  _ExpenseRow(
                    tx: recent[i],
                    category: _catOf(cats, recent[i].categoryId),
                    payer: _payerName(trip, f, recent[i]),
                    first: i == 0,
                  ),
              ],
            ),
          ),
        if (hasSettlement) ...[
          const _SectionHead(title: 'Tất toán của bạn'),
          _Surface(
            child: Row(
              children: [
                Expanded(
                  child: _Stat(
                    label: 'Cần trả thêm',
                    value: Formatters.formatVND(me.outstandingPayable),
                    color: me.outstandingPayable > 0
                        ? BbColors.negative
                        : BbColors.brand,
                  ),
                ),
                Expanded(
                  child: _Stat(
                    label: 'Sẽ nhận lại',
                    value: Formatters.formatVND(me.outstandingReceivable),
                    color: BbColors.brand,
                  ),
                ),
              ],
            ),
          ),
        ],
        Align(
          alignment: Alignment.centerRight,
          child: MyDebtsEntryButton(eventId: trip.id),
        ),
        _Note(
          f.hasLimit
              ? 'Dự kiến/người là phép chia ngân sách theo số thành viên hiện tại, không phải công nợ hay số tiền phải tất toán.'
              : 'Sự kiện chưa đặt hạn mức nên chỉ theo dõi chi tiêu.',
          sessionLocal: sessionLocal,
        ),
      ],
    );
  }

  Widget _buildMembers(
    BuildContext context,
    Trip trip,
    TripController tripCtrl,
    _Figures f,
    bool sessionLocal,
  ) {
    final activeIds = trip.members.map((m) => m.userId).toSet();
    final former = [
      for (final s in _ws.summaries ?? const <EventMemberSummary>[])
        if (!s.active && !activeIds.contains(s.userId)) s,
    ];

    return Column(
      key: const ValueKey('tab_members'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHead(
          title: 'Thành viên (${trip.members.length})',
          first: true,
          actionLabel: 'Thêm bạn',
          actionIcon: Icons.add_rounded,
          onAction: () => _showAddMember(context, trip, tripCtrl),
        ),
        if (trip.members.isEmpty)
          const _EmptyBlock(
            title: 'Chưa có thành viên',
            message: 'Thêm bạn bè để cùng theo dõi chi tiêu.',
            icon: Icons.group_outlined,
          )
        else
          _Surface(
            child: Column(
              children: [
                for (var i = 0; i < trip.members.length; i++)
                  _MemberRow(
                    key: ValueKey('member_${trip.members[i].userId}'),
                    name: trip.members[i].name,
                    leader: _isLeader(trip.members[i]),
                    paid: f.paidBy(trip.members[i].userId),
                    summary: f.summaryOf(trip.members[i].userId),
                    first: i == 0,
                    onRemove: _isLeader(trip.members[i])
                        ? null
                        : () => _confirmRemoveMember(
                            context,
                            trip,
                            trip.members[i],
                            tripCtrl,
                          ),
                  ),
              ],
            ),
          ),
        if (former.isNotEmpty) ...[
          _SectionHead(title: 'Đã rời nhóm (${former.length})'),
          _Surface(
            child: Column(
              children: [
                for (var i = 0; i < former.length; i++)
                  _MemberRow(
                    key: ValueKey('former_${former[i].userId}'),
                    name: former[i].name.isEmpty
                        ? 'Thành viên #${former[i].userId}'
                        : former[i].name,
                    leader: false,
                    former: true,
                    paid: former[i].totalPaid,
                    summary: former[i],
                    first: i == 0,
                  ),
              ],
            ),
          ),
        ],
        if (_ws.summariesFailed)
          const _Note(
            'Không tải được số liệu đóng góp chính thức; số tiền đã chi được cộng từ các khoản chi của sự kiện.',
          ),
        _Note(
          'Vai trò lấy từ dữ liệu thành viên của sự kiện. “Đã chi” là khoản thành viên đã thanh toán, không phải nghĩa vụ chia tiền.',
          sessionLocal: sessionLocal,
        ),
      ],
    );
  }

  Widget _buildExpenses(
    BuildContext context,
    Trip trip,
    _Figures f,
    List<Transaction> expenses,
    List<Category> cats,
    bool sessionLocal,
  ) {
    final shown = expenses.take(_expenseShown).toList();
    return Column(
      key: const ValueKey('tab_expenses'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHead(
          title: 'Chi tiêu (${expenses.length})',
          first: true,
          trailing: _Pill(text: Formatters.formatVND(f.spent)),
        ),
        if (_ws.isLoading && _ws.transactions == null && !sessionLocal)
          const _LoadingBlock()
        else if (_ws.hasError)
          _ErrorBlock(message: _ws.errorMessage!, onRetry: _ws.load)
        else if (expenses.isEmpty)
          const _EmptyBlock(
            title: 'Chưa có khoản chi',
            message: 'Nhấn Thêm chi tiêu để bắt đầu theo dõi.',
          )
        else ...[
          _Surface(
            child: Column(
              children: [
                for (var i = 0; i < shown.length; i++)
                  _ExpenseRow(
                    key: ValueKey('expense_${shown[i].id ?? i}'),
                    tx: shown[i],
                    category: _catOf(cats, shown[i].categoryId),
                    payer: _payerName(trip, f, shown[i]),
                    first: i == 0,
                    onTap: () => ExpenseDetailSheet.show(
                      context,
                      trip: trip,
                      tx: shown[i],
                      categoryName: _catOf(cats, shown[i].categoryId)?.name,
                      payerName: _payerName(trip, f, shown[i]),
                    ),
                  ),
              ],
            ),
          ),
          if (expenses.length > shown.length)
            Align(
              child: TextButton(
                onPressed: () => setState(() => _expenseShown += _kExpensePage),
                child: Text(
                  'Xem thêm ${expenses.length - shown.length} khoản',
                  style: BbTypography.label(size: 12.5, color: _kGreen),
                ),
              ),
            ),
        ],
        if (sessionLocal)
          const _Note(
            'Chi tiêu hiển thị là dữ liệu demo lưu tạm trong phiên, chưa phải sổ chi tiêu từ máy chủ.',
            sessionLocal: true,
          ),
      ],
    );
  }

  // ── Helpers ─────────────────────────────────────────────────────────────

  /// Leader = authoritative OWNER role (or the ownership flag derived from it).
  /// Never inferred from list position or `Trip.ownerId` alone.
  static bool _isLeader(TripMember m) => m.role == 'OWNER' || m.isOwner;

  static Category? _catOf(List<Category> cats, int id) {
    for (final c in cats) {
      if (c.id == id) return c;
    }
    return null;
  }

  static String _payerName(Trip trip, _Figures f, Transaction tx) {
    final id = tx.paidByUserId ?? tx.userId;
    for (final m in trip.members) {
      if (m.userId == id && m.name.isNotEmpty) return m.name;
    }
    final s = f.summaryOf(id);
    if (s != null && s.name.isNotEmpty) return s.name;
    return 'Không xác định';
  }

  /// Opens the SAME method selector as the dock "+" button, carrying this
  /// event's id through manual / OCR / voice / text drafts. The selected tab is
  /// kept; the event ledger and summaries are refreshed afterwards (also after
  /// cancel, which is a cheap read-only reload).
  Future<void> _addExpense(BuildContext context, Trip trip) async {
    await AddExpenseModeSheet.show(context, tripId: trip.id ?? widget.tripId);
    if (!mounted) return;
    await _ws.load(silent: true);
  }

  Future<void> _openMenu(
    BuildContext context,
    Trip trip,
    TripController tripCtrl, {
    required bool canEditBudget,
  }) async {
    final box = _menuKey.currentContext?.findRenderObject() as RenderBox?;
    final overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (box == null || overlay == null) return;
    final topLeft = box.localToGlobal(Offset.zero, ancestor: overlay);
    final position = RelativeRect.fromLTRB(
      topLeft.dx + box.size.width - 205,
      topLeft.dy + box.size.height,
      overlay.size.width - (topLeft.dx + box.size.width),
      0,
    );
    final choice = await showMenu<String>(
      context: context,
      position: position,
      color: const Color(0xFFF9FCFA),
      elevation: 6,
      constraints: const BoxConstraints(minWidth: 205, maxWidth: 240),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFD1E2DC)),
      ),
      items: [
        if (canEditBudget)
          PopupMenuItem<String>(
            value: 'budget',
            height: 44,
            child: Row(
              children: [
                const Icon(
                  Icons.account_balance_wallet_outlined,
                  size: 18,
                  color: BbColors.brand,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Chỉnh sửa ngân sách',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: BbTypography.label(size: 12.5, color: BbColors.ink),
                  ),
                ),
              ],
            ),
          ),
        if (canEditBudget)
          PopupMenuItem<String>(
            value: 'limits',
            height: 44,
            child: Row(
              children: [
                const Icon(Icons.tune_rounded, size: 18, color: BbColors.brand),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Giới hạn theo danh mục',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: BbTypography.label(size: 12.5, color: BbColors.ink),
                  ),
                ),
              ],
            ),
          ),
        if (canEditBudget)
          PopupMenuItem<String>(
            value: 'import',
            height: 44,
            child: Row(
              children: [
                const Icon(
                  Icons.group_add_outlined,
                  size: 18,
                  color: BbColors.brand,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Thêm từ nhóm khác',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: BbTypography.label(size: 12.5, color: BbColors.ink),
                  ),
                ),
              ],
            ),
          ),
        PopupMenuItem<String>(
          value: 'delete',
          height: 44,
          child: Row(
            children: [
              const Icon(
                Icons.delete_outline_rounded,
                size: 18,
                color: BbColors.negative,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Xóa sự kiện',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: BbTypography.label(
                    size: 12.5,
                    color: BbColors.negative,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
    if (!context.mounted) return;
    if (choice == 'budget') {
      await _editBudget(context, trip, tripCtrl);
    } else if (choice == 'limits') {
      await _editCategoryLimits(context, trip, tripCtrl);
    } else if (choice == 'import') {
      await _importMembers(context, trip, tripCtrl);
    } else if (choice == 'delete') {
      await _confirmDelete(context, trip, tripCtrl);
    }
  }

  /// Adds members selected from the actor's other accessible groups to THIS
  /// Event through the existing Event member API (identities only).
  Future<void> _importMembers(
    BuildContext context,
    Trip trip,
    TripController tripCtrl,
  ) async {
    final actor = context.read<AuthController>().user?.id;
    if (actor == null) return;
    final id = trip.id ?? widget.tripId;
    final added = await MemberImportSheet.show(
      context,
      actorUserId: actor,
      target: ImportTarget.event(
        context.read<TripRepo>(),
        id,
        groupName: trip.name,
        groupBudgetId: trip.groupBudgetId,
      ),
    );
    if (added == true) {
      // The Event's authoritative member list is re-read, never patched locally.
      await tripCtrl.refresh();
      if (mounted) await _ws.load(silent: true);
    }
  }

  Future<void> _editCategoryLimits(
    BuildContext context,
    Trip trip,
    TripController tripCtrl,
  ) async {
    final id = trip.id ?? widget.tripId;
    final messenger = ScaffoldMessenger.of(context);
    final categories = context.read<CategoryController>().visibleCategories;
    Map<int, int> current;
    try {
      current = await tripCtrl.loadCategoryLimits(id);
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Chưa tải được giới hạn danh mục hiện tại; chưa thể sửa.',
          ),
        ),
      );
      return;
    }
    if (!context.mounted) return;
    final desired = await CategoryLimitsDialog.show(
      context,
      title: 'Giới hạn theo danh mục',
      categories: categories,
      initial: current,
    );
    if (desired == null || !context.mounted) return;
    var results = await tripCtrl.applyCategoryLimits(
      id,
      desired: desired,
      current: current,
    );
    // Report each category's own outcome; retry ONLY the rejected ones, and
    // only when the user asks (successful writes are never repeated).
    while (context.mounted) {
      final failed = results.where((r) => !r.ok).toList();
      if (failed.isEmpty) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Đã cập nhật giới hạn danh mục')),
        );
        break;
      }
      if (!context.mounted) return;
      final retry = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Một số giới hạn chưa được lưu'),
          content: Text(
            'Đã lưu ${results.length - failed.length}/${results.length} thay đổi. '
            '${failed.length} danh mục bị từ chối hoặc chưa rõ kết quả. '
            'Chỉ các mục lỗi sẽ được gửi lại.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Để sau'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Thử lại các mục lỗi'),
            ),
          ],
        ),
      );
      if (retry != true || !context.mounted) break;
      final retried = await tripCtrl.retryCategoryLimits(id, failed);
      results = [...results.where((r) => r.ok), ...retried];
    }
  }

  Future<void> _editBudget(
    BuildContext context,
    Trip trip,
    TripController tripCtrl,
  ) async {
    final id = trip.id ?? widget.tripId;
    final ctrl = TextEditingController(
      text: trip.budgetLimit?.toString() ?? '',
    );
    String? error;
    final value = await showDialog<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(
            'Chỉnh sửa ngân sách',
            style: BbTypography.sectionTitle(size: 19),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: ctrl,
                autofocus: true,
                keyboardType: TextInputType.number,
                // no digit filter: the original text is validated (VndAmount), never rewritten
                decoration: InputDecoration(
                  labelText: 'Hạn mức (₫)',
                  errorText: error,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Hủy'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _kGreen),
              onPressed: () {
                final r = VndAmount.parse(ctrl.text); // > 0, safe
                if (!r.isValid) {
                  setLocal(() => error = r.message);
                  return;
                }
                Navigator.of(ctx).pop(r.value);
              },
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
    if (value == null) return;
    final ok = await tripCtrl.updateBudgetLimit(id, value);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok ? 'Đã cập nhật ngân sách' : 'Không thể cập nhật ngân sách',
        ),
        backgroundColor: ok ? BbColors.brand : BbColors.negative,
      ),
    );
  }

  Future<void> _showAddMember(
    BuildContext context,
    Trip trip,
    TripController tripCtrl,
  ) async {
    final effectiveId = trip.id ?? widget.tripId;
    final email = await AddTripMemberDialog.show(context, effectiveId);
    if (email != null) {
      final ok = await tripCtrl.addMemberByEmail(effectiveId, email);
      if (ok) _ws.load(silent: true);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ok
                  ? (tripCtrl.errorMessage ?? 'Đã thêm thành viên vào nhóm')
                  : (tripCtrl.errorMessage ?? 'Không thể thêm thành viên'),
            ),
            backgroundColor: ok ? BbColors.brand : BbColors.negative,
          ),
        );
      }
    }
  }

  Future<void> _confirmRemoveMember(
    BuildContext context,
    Trip trip,
    TripMember member,
    TripController tripCtrl,
  ) async {
    final effectiveId = trip.id ?? widget.tripId;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Xóa thành viên?',
          style: BbTypography.sectionTitle(size: 19),
        ),
        content: Text('Bạn có chắc muốn xóa "${member.name}" khỏi sự kiện?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: BbColors.negative),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await tripCtrl.removeMember(effectiveId, member.userId);
      _ws.load(silent: true);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Đã xóa ${member.name} khỏi nhóm')),
        );
      }
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    Trip trip,
    TripController tripCtrl,
  ) async {
    final effectiveId = trip.id ?? widget.tripId;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Xóa sự kiện?', style: BbTypography.sectionTitle(size: 19)),
        content: Text(
          'Bạn có chắc chắn muốn xóa sự kiện "${trip.name}"? Hành động này không thể hoàn tác.',
        ),
        actions: [
          TextButton(
            key: const ValueKey('event_delete_cancel'),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            key: const ValueKey('event_delete_confirm'),
            style: FilledButton.styleFrom(backgroundColor: BbColors.negative),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final ok = await tripCtrl.deleteTrip(effectiveId);
      if (context.mounted) {
        if (ok) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Đã xóa sự kiện "${trip.name}"'),
              backgroundColor: BbColors.brand,
            ),
          );
          Navigator.of(context).pop();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Không thể xóa sự kiện'),
              backgroundColor: BbColors.negative,
            ),
          );
        }
      }
    }
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Derived figures (no invented numbers)
// ═══════════════════════════════════════════════════════════════════════════

class _Figures {
  final int memberCount;
  final int spent;
  final int expenseCount;
  final int? limit; // null => tracking-only
  final Map<int, int> _paid;
  final Map<int, EventMemberSummary> _summaries;

  const _Figures._(
    this.memberCount,
    this.spent,
    this.expenseCount,
    this.limit,
    this._paid,
    this._summaries,
  );

  factory _Figures.of(
    Trip trip,
    List<Transaction> expenses,
    List<EventMemberSummary>? summaries,
  ) {
    final paid = <int, int>{};
    var spent = 0;
    for (final tx in expenses) {
      spent += tx.amount;
      final payer = tx.paidByUserId ?? tx.userId;
      paid[payer] = (paid[payer] ?? 0) + tx.amount;
    }
    final lim = trip.budgetLimit;
    return _Figures._(
      trip.members.length,
      spent,
      expenses.length,
      (lim != null && lim > 0) ? lim : null,
      paid,
      {for (final s in summaries ?? const <EventMemberSummary>[]) s.userId: s},
    );
  }

  /// Figures of a standalone group (no Event, no Trip involved).
  factory _Figures.group({
    required int memberCount,
    required int spent,
    required int expenseCount,
    required int? limit,
    required Map<int, int> paid,
    List<EventMemberSummary>? summaries,
  }) => _Figures._(
    memberCount,
    spent,
    expenseCount,
    (limit != null && limit > 0) ? limit : null,
    paid,
    {for (final s in summaries ?? const <EventMemberSummary>[]) s.userId: s},
  );

  bool get hasLimit => limit != null;

  /// Utilization ratio (can exceed 1.0); null when tracking-only.
  double? get ratio => hasLimit ? spent / limit! : null;
  int? get percent => ratio == null ? null : (ratio! * 100).round();
  bool get over => hasLimit && spent > limit!;
  bool get near => hasLimit && !over && (ratio ?? 0) >= 0.8;
  int? get remaining => hasLimit ? limit! - spent : null;

  /// Budget split by current members (an estimate, not a debt).
  int? get perPerson {
    if (!hasLimit || memberCount == 0) return null;
    return (limit! / memberCount).round();
  }

  EventMemberSummary? summaryOf(int? userId) =>
      userId == null ? null : _summaries[userId];

  /// Amount a member paid: authoritative `totalPaid` when the backend summary
  /// exists, otherwise the sum of the event expenses they paid.
  int paidBy(int userId) => _summaries[userId]?.totalPaid ?? _paid[userId] ?? 0;
}

// ═══════════════════════════════════════════════════════════════════════════
// Header, cover, summary
// ═══════════════════════════════════════════════════════════════════════════

class _Header extends StatelessWidget {
  final GlobalKey menuKey;
  final VoidCallback onBack;
  final VoidCallback onMenu;
  final String menuLabel;

  const _Header({
    required this.menuKey,
    required this.onBack,
    required this.onMenu,
    this.menuLabel = 'Quản lý sự kiện',
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          BbUtilityCircleButton(
            icon: Icons.arrow_back_rounded,
            semanticLabel: 'Quay lại',
            onTap: onBack,
            soft: true,
          ),
          const SizedBox(width: 6),
          const Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: BrandWordmark(),
            ),
          ),
          KeyedSubtree(
            key: menuKey,
            child: BbUtilityCircleButton(
              icon: Icons.more_horiz_rounded,
              semanticLabel: menuLabel,
              onTap: onMenu,
              soft: true,
            ),
          ),
        ],
      ),
    );
  }
}

class _Crumb extends StatelessWidget {
  final bool sessionLocal;
  final String label;

  const _Crumb({required this.sessionLocal, this.label = 'CHI TIẾT SỰ KIỆN'});

  @override
  Widget build(BuildContext context) {
    final isDark = BbSurfaceTheme.isDark(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: BbTypography.metadata(
              size: 10,
              color: isDark
                  ? BbColors.mutedTextOn(true)
                  : const Color(0xFF607570),
              weight: FontWeight.w700,
            ).copyWith(letterSpacing: 1),
          ),
        ),
        if (sessionLocal)
          Tooltip(
            message: 'Bản thử nghiệm: dữ liệu thành viên và chi tiêu được lưu tạm trong phiên làm việc, không đồng bộ với máy chủ.',
            child: Semantics(
              label: 'Dữ liệu demo: thành viên và chi tiêu chỉ lưu tạm trong phiên làm việc',
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xB9F9FAF5),
                  border: Border.all(color: const Color(0xFFD9D9C8)),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Dữ liệu demo',
                  style: BbTypography.metadata(
                    size: 10,
                    color: const Color(0xFF506773),
                    weight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _CoverHero extends StatelessWidget {
  final Trip trip;
  final bool compact;
  final String? asset;

  const _CoverHero({
    required this.trip,
    required this.compact,
    required this.asset,
  });

  @override
  Widget build(BuildContext context) {
    final end = trip.endDate;
    final days = end == null ? 1 : end.difference(trip.startDate).inDays + 1;
    final dates = end == null
        ? Formatters.formatDate(trip.startDate)
        : (trip.startDate.year == end.year
              ? '${Formatters.formatDayMonth(trip.startDate)} – ${Formatters.formatDate(end)}'
              : '${Formatters.formatDate(trip.startDate)} – ${Formatters.formatDate(end)}');

    return Semantics(
      container: true,
      label: '${trip.name}, $dates, $days ngày',
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: BbShadows.card,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: kEventCoverTone,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: BbColors.white.withValues(alpha: 0.86),
                width: 1,
              ),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 126),
              child: Stack(
                children: [
                  Positioned.fill(child: EventCoverBackdrop(asset: asset)),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 17, 16, 17),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'SỰ KIỆN · $days NGÀY',
                          style: BbTypography.metadata(
                            size: 12,
                            color: _kLabel,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          trip.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: BbTypography.eventTitle(
                            size: compact ? 27 : 31,
                            color: BbColors.brand,
                          ).copyWith(letterSpacing: -1.1),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(
                              Icons.calendar_today_outlined,
                              size: 14,
                              color: Color(0xFF435D61),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                dates,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: BbTypography.metadata(
                                  size: 12,
                                  color: const Color(0xFF435D61),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        _Pill(
                          icon: Icons.group_outlined,
                          text: '${trip.members.length} thành viên',
                          color: const Color(0xDEFCFDF7),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BudgetSummary extends StatelessWidget {
  final _Figures figures;
  final String limitTitle;

  const _BudgetSummary({
    required this.figures,
    this.limitTitle = 'Ngân sách sự kiện',
  });

  @override
  Widget build(BuildContext context) {
    final f = figures;
    final tracking = !f.hasLimit;
    final String status = tracking
        ? 'Chỉ theo dõi'
        : f.over
        ? 'Vượt ngân sách'
        : f.near
        ? 'Gần hạn mức'
        : 'Đúng tiến độ';
    final bool alert = f.over;
    final pillBg = alert
        ? const Color(0xFFF8DFE1)
        : f.near
        ? BbColors.peach
        : _kMemberBg;
    final pillInk = alert
        ? BbColors.negative
        : f.near
        ? BbColors.ink
        : const Color(0xFF125244);

    return LuminousSignatureCard(
      recipe: BbPageRecipe.event,
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tracking ? 'Tổng đã chi' : limitTitle,
                      style: BbTypography.metadata(size: 12, color: _kLabel),
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        Formatters.formatVND(tracking ? f.spent : f.limit!),
                        key: const ValueKey('budget_headline_amount'),
                        maxLines: 1,
                        style: BbTypography.heroAmount(
                          size: 29,
                          color: BbColors.brand,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    _Pill(
                      key: const ValueKey('budget_status'),
                      text: status,
                      color: pillBg,
                      ink: pillInk,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (!tracking) ...[
            const SizedBox(height: 12),
            _BudgetMeter(spent: f.spent, limit: f.limit!),
          ],
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.only(top: 10),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Color(0xFFBDD3D2))),
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _Metric(
                      label: tracking ? 'Khoản chi' : 'Đã chi',
                      value: tracking
                          ? '${f.expenseCount}'
                          : Formatters.formatVND(f.spent),
                    ),
                  ),
                  Container(width: 1, color: const Color(0xFFC6D9D8)),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 10),
                      child: _Metric(
                        label: tracking
                            ? 'Ngân sách'
                            : f.over
                            ? 'Vượt hạn mức'
                            : 'Còn lại',
                        value: tracking
                            ? 'Không giới hạn'
                            : Formatters.formatVND(f.remaining!.abs()),
                        color: f.over ? BbColors.negative : BbColors.brand,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Budget-vs-spent bar: one shared scale (the larger of spent and limit),
/// a green in-budget segment, a red overage segment and a "Hạn mức" marker
/// at the limit, so overspend is read as length instead of a raw percent.
class _BudgetMeter extends StatelessWidget {
  final int spent;
  final int limit;

  const _BudgetMeter({required this.spent, required this.limit});

  /// The limit marker stays visible even on extreme overspend; the exact
  /// figures are always given as text above and below the bar.
  static const double _minLimitFraction = 0.06;
  static const double _barHeight = 14;
  static const Color _track = Color(0xFFC7E3DB);

  String _usageText(double ratio) {
    if (ratio >= 10) {
      final times = NumberFormat.decimalPattern('vi').format(ratio.floor());
      return 'Đã chi gấp $times lần ngân sách';
    }
    return 'Đã dùng ${(ratio * 100).round()}% ngân sách';
  }

  @override
  Widget build(BuildContext context) {
    final over = spent > limit;
    final ratio = spent / limit;
    final scale = math.max(spent, limit).toDouble();
    var limitFrac = limit / scale;
    var spentInBudgetFrac = math.min(spent, limit) / scale;
    if (over && limitFrac < _minLimitFraction) {
      limitFrac = _minLimitFraction;
      spentInBudgetFrac = _minLimitFraction;
    }
    final usage = _usageText(ratio);

    return Semantics(
      label: usage,
      child: ExcludeSemantics(
        child: Column(
          key: const ValueKey('budget_meter'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                usage,
                maxLines: 1,
                style: BbTypography.metadata(
                  size: 12,
                  color: over ? BbColors.negative : _kLabel,
                ).copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: 6),
            LayoutBuilder(
              builder: (context, constraints) {
                final w = constraints.maxWidth;
                final limitX = w * limitFrac;
                final greenW = w * spentInBudgetFrac;
                return SizedBox(
                  height: _barHeight + 22,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // Track = full budget scale.
                      Positioned(
                        left: 0,
                        top: 0,
                        width: over ? limitX : w,
                        height: _barHeight,
                        child: Container(
                          decoration: BoxDecoration(
                            color: _track,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                      // Spent within budget.
                      if (greenW > 0)
                        Positioned(
                          left: 0,
                          top: 0,
                          width: greenW,
                          height: _barHeight,
                          child: Container(
                            decoration: BoxDecoration(
                              color: _kGreen,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      // Overspend beyond the limit (2px gap at the limit).
                      if (over)
                        Positioned(
                          left: limitX + 2,
                          top: 0,
                          width: math.max(0, w - limitX - 2),
                          height: _barHeight,
                          child: Container(
                            decoration: BoxDecoration(
                              color: BbColors.negative,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      // Limit marker + caption.
                      Positioned(
                        left: limitX - 1,
                        top: -3,
                        width: 2,
                        height: _barHeight + 6,
                        child: const ColoredBox(color: BbColors.ink),
                      ),
                      Positioned(
                        top: _barHeight + 5,
                        left: limitFrac > 0.75
                            ? null
                            : math.max(0, limitX - 30),
                        right: limitFrac > 0.75 ? 0 : null,
                        child: Text(
                          'Hạn mức',
                          style: BbTypography.metadata(
                            size: 11,
                            color: _kLabel,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 14,
              runSpacing: 4,
              children: [
                const _LegendDot(
                  color: _kGreen,
                  label: 'Đã chi trong ngân sách',
                ),
                if (over)
                  const _LegendDot(
                    color: BbColors.negative,
                    label: 'Phần vượt',
                  )
                else
                  const _LegendDot(color: _track, label: 'Chưa dùng'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 5),
        Text(label, style: BbTypography.metadata(size: 11, color: _kLabel)),
      ],
    );
  }
}

class _Metric extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _Metric({
    required this.label,
    required this.value,
    this.color = BbColors.brand,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: BbTypography.metadata(size: 12, color: _kLabel)),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            maxLines: 1,
            style: BbTypography.uiAmount(
              size: 17,
              color: color,
              weight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Tabs
// ═══════════════════════════════════════════════════════════════════════════

class _TabsDelegate extends SliverPersistentHeaderDelegate {
  final ValueNotifier<int> tab;
  final double gutter;
  final Color solid;
  final bool isDark;

  const _TabsDelegate({
    required this.tab,
    required this.gutter,
    required this.solid,
    required this.isDark,
  });

  static const double _height = 66;

  @override
  double get minExtent => _height;

  @override
  double get maxExtent => _height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    // Opaque only while pinned (content scrolls beneath it). `overlapsContent`
    // is not set by a pinned header at the top of the viewport, so the pinned
    // state is read from `shrinkOffset` (the scrolled-off part of the bar).
    final fill = (shrinkOffset > 0 || overlapsContent)
        ? (isDark ? BbColors.darkCanvas : solid)
        : Colors.transparent;
    return Container(
      color: fill,
      padding: EdgeInsets.fromLTRB(gutter, 12, gutter, 8),
      child: _TabBar(tab: tab),
    );
  }

  @override
  bool shouldRebuild(covariant _TabsDelegate old) =>
      old.gutter != gutter ||
      old.solid != solid ||
      old.isDark != isDark ||
      old.tab != tab;
}

class _TabBar extends StatelessWidget {
  final ValueNotifier<int> tab;

  const _TabBar({required this.tab});

  static const _labels = ['Tổng quan', 'Thành viên', 'Chi tiêu'];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xCCF8FBF9),
        border: Border.all(color: const Color(0xFFC9DFDC)),
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0C477D94),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: ValueListenableBuilder<int>(
        valueListenable: tab,
        builder: (context, selected, _) => Row(
          children: [
            for (var i = 0; i < _labels.length; i++)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: selected == i,
                  label: _labels[i],
                  excludeSemantics: true,
                  child: Material(
                    key: ValueKey('event_tab_$i'),
                    color: selected == i ? _kGreen : Colors.transparent,
                    borderRadius: BorderRadius.circular(20),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => tab.value = i,
                      child: SizedBox(
                        height: 38,
                        child: Center(
                          child: Text(
                            _labels[i],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: BbTypography.label(
                              size: 12.5,
                              color: selected == i
                                  ? BbColors.white
                                  : const Color(0xFF48636C),
                              weight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Rows & small building blocks
// ═══════════════════════════════════════════════════════════════════════════

class _Surface extends StatelessWidget {
  final Widget child;

  const _Surface({required this.child});

  @override
  Widget build(BuildContext context) {
    return SupportingGlassSurface(
      recipe: BbPageRecipe.event,
      borderRadius: 16,
      padding: const EdgeInsets.all(13),
      child: child,
    );
  }
}

class _SectionHead extends StatelessWidget {
  final String title;
  final bool first;
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;
  final Widget? trailing;

  const _SectionHead({
    required this.title,
    this.first = false,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = BbSurfaceTheme.isDark(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(0, first ? 4 : 16, 0, 9),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: BbTypography.sectionTitle(
                size: 17,
                color: BbColors.primaryTextOn(isDark),
              ),
            ),
          ),
          ?trailing,
          if (actionLabel != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                minimumSize: const Size(44, 44),
                padding: const EdgeInsets.symmetric(horizontal: 6),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (actionIcon != null) ...[
                    Icon(actionIcon, size: 16, color: _kGreen),
                    const SizedBox(width: 3),
                  ],
                  Text(
                    actionLabel!,
                    style: BbTypography.label(
                      size: 12,
                      color: isDark ? BbColors.incomeAccent : _kGreen,
                      weight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String text;
  final IconData? icon;
  final Color color;
  final Color ink;

  const _Pill({
    super.key,
    required this.text,
    this.icon,
    this.color = _kMemberBg,
    this.ink = const Color(0xFF125244),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: ink),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: BbTypography.metadata(
                size: 11,
                color: ink,
                weight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;

  const _MiniCard({
    required this.icon,
    required this.label,
    required this.value,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SupportingGlassSurface(
      recipe: BbPageRecipe.event,
      borderRadius: 16,
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: _kLabel),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: BbTypography.metadata(size: 12, color: _kLabel),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: BbTypography.uiAmount(
                size: 18,
                color: BbColors.brand,
                weight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _Stat({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: BbTypography.metadata(size: 12, color: _kLabel)),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            maxLines: 1,
            style: BbTypography.uiAmount(
              size: 16,
              color: color,
              weight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _IconTile extends StatelessWidget {
  final IconData icon;
  final bool warm;

  const _IconTile({required this.icon, this.warm = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: warm ? _kWarmTile : _kSageTile,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Icon(icon, size: 18, color: _kGreen),
    );
  }
}

class _ExpenseRow extends StatelessWidget {
  final Transaction tx;
  final Category? category;
  final String payer;
  final bool first;
  final VoidCallback? onTap;

  const _ExpenseRow({
    super.key,
    required this.tx,
    required this.category,
    required this.payer,
    required this.first,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final title = tx.title.isNotEmpty
        ? tx.title
        : (tx.note != null && tx.note!.isNotEmpty
              ? tx.note!
              : (tx.tripId != null ? 'Chi tiêu sự kiện' : 'Chi tiêu nhóm'));
    final catName = category?.name;
    final warm = (catName ?? '').toLowerCase().contains('ăn');
    final meta = [
      payer,
      Formatters.formatDayMonth(tx.date),
      ?catName,
    ].join(' · ');

    return InkWell(
      key: const ValueKey('expense_row_tap'),
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.only(top: first ? 0 : 11, bottom: 11),
        decoration: BoxDecoration(
          border: first
              ? null
              : const Border(top: BorderSide(color: Color(0xFFDBE6E5))),
        ),
        child: Row(
          children: [
            _IconTile(
              icon: category?.icon ?? Icons.receipt_long_outlined,
              warm: warm,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: BbTypography.label(size: 13, color: BbColors.ink),
                  ),
                  Text(
                    meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: BbTypography.metadata(size: 11, color: _kSoft),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 120),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  Formatters.formatVND(tx.amount),
                  maxLines: 1,
                  style: BbTypography.uiAmount(
                    size: 13,
                    color: BbColors.brand,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MemberRow extends StatelessWidget {
  final String name;
  final bool leader;
  final bool former;
  final int paid;
  final EventMemberSummary? summary;
  final bool first;
  final VoidCallback? onRemove;

  const _MemberRow({
    super.key,
    required this.name,
    required this.leader,
    this.former = false,
    required this.paid,
    required this.summary,
    required this.first,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final initial = trimmed.isEmpty
        ? '?'
        : trimmed.split(RegExp(r'\s+')).last.characters.first.toUpperCase();
    final payable = summary?.outstandingPayable ?? 0;
    final receivable = summary?.outstandingReceivable ?? 0;

    final badgeBg = former
        ? const Color(0xFFE6E9E6)
        : leader
        ? _kLeaderBg
        : _kMemberBg;
    final badgeInk = former
        ? _kSoft
        : leader
        ? _kLeaderInk
        : _kGreen;
    final badge = former
        ? 'Đã rời nhóm'
        : leader
        ? 'Trưởng nhóm'
        : 'Thành viên';

    return Container(
      padding: EdgeInsets.only(top: first ? 0 : 11, bottom: 11),
      decoration: BoxDecoration(
        border: first
            ? null
            : const Border(top: BorderSide(color: Color(0xFFDBE6E5))),
      ),
      child: Row(
        children: [
          Container(
            width: 37,
            height: 37,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: leader ? const Color(0xFF0B6552) : const Color(0xFFD4E8E1),
            ),
            child: Text(
              initial,
              style: BbTypography.label(
                size: 15,
                color: leader ? BbColors.white : _kGreen,
                weight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: BbTypography.label(size: 13, color: BbColors.ink),
                ),
                const SizedBox(height: 4),
                Container(
                  key: ValueKey(
                    leader ? 'role_badge_leader' : 'role_badge_member',
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(
                    badge,
                    style: BbTypography.metadata(
                      size: 10,
                      color: badgeInk,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 124),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  'Đã chi',
                  style: BbTypography.metadata(size: 11, color: _kSoft),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    Formatters.formatVND(paid),
                    maxLines: 1,
                    style: BbTypography.uiAmount(
                      size: 13,
                      color: BbColors.brand,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
                if (payable > 0)
                  Text(
                    'Còn nợ ${Formatters.formatVND(payable)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: BbTypography.metadata(
                      size: 10.5,
                      color: BbColors.negative,
                    ),
                  )
                else if (receivable > 0)
                  Text(
                    'Chờ nhận ${Formatters.formatVND(receivable)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: BbTypography.metadata(
                      size: 10.5,
                      color: BbColors.brand,
                    ),
                  ),
              ],
            ),
          ),
          if (onRemove != null)
            IconButton(
              tooltip: 'Xóa khỏi nhóm',
              onPressed: onRemove,
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
              padding: EdgeInsets.zero,
              icon: const Icon(
                Icons.remove_circle_outline,
                size: 20,
                color: BbColors.muted,
              ),
            ),
        ],
      ),
    );
  }
}

class _EmptyBlock extends StatelessWidget {
  final String title;
  final String message;
  final IconData icon;

  const _EmptyBlock({
    required this.title,
    required this.message,
    this.icon = Icons.receipt_long_outlined,
  });

  @override
  Widget build(BuildContext context) {
    return _Surface(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 1),
        child: Column(
          children: [
            _IconTile(icon: icon),
            const SizedBox(height: 9),
            Text(
              title,
              textAlign: TextAlign.center,
              style: BbTypography.label(
                size: 14,
                color: const Color(0xFF163F37),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              message,
              textAlign: TextAlign.center,
              style: BbTypography.metadata(
                size: 12,
                color: const Color(0xFF587078),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LoadingBlock extends StatelessWidget {
  const _LoadingBlock();

  @override
  Widget build(BuildContext context) {
    // Ledger rows not loaded yet (initial load only): row-shaped bones with the
    // expense-row rhythm instead of a spinner; no amounts or names are faked.
    return const _Surface(
      child: SkeletonRows(count: 3, semanticLabel: 'Đang tải chi tiêu'),
    );
  }
}

class _ErrorBlock extends StatelessWidget {
  final String message;
  final Future<void> Function({bool silent}) onRetry;

  const _ErrorBlock({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return _Surface(
      child: Column(
        children: [
          const _IconTile(icon: Icons.error_outline_rounded),
          const SizedBox(height: 9),
          Text(
            message,
            textAlign: TextAlign.center,
            style: BbTypography.label(
              size: 13.5,
              color: const Color(0xFF163F37),
            ),
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: () => onRetry(),
            child: Text(
              'Thử lại',
              style: BbTypography.label(size: 13, color: _kGreen),
            ),
          ),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  final String text;
  final bool sessionLocal;

  const _Note(this.text, {this.sessionLocal = false});

  @override
  Widget build(BuildContext context) {
    final isDark = BbSurfaceTheme.isDark(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(1, 14, 1, 0),
      child: Text(
        sessionLocal && !text.contains('demo')
            ? '$text Dữ liệu demo chỉ lưu tạm trong phiên, không đồng bộ với máy chủ.'
            : text,
        style: BbTypography.metadata(
          size: 10.5,
          color: isDark ? BbColors.mutedTextOn(true) : const Color(0xFF5A716D),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Bottom action & not-found
// ═══════════════════════════════════════════════════════════════════════════

class _BottomAction extends StatelessWidget {
  final double gutter;
  final bool isDark;
  final VoidCallback onPressed;

  const _BottomAction({
    required this.gutter,
    required this.isDark,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final base = isDark ? BbColors.darkCanvas : const Color(0xFFF1F7F3);
    return Container(
      padding: EdgeInsets.fromLTRB(
        gutter,
        10,
        gutter,
        bottom > 14 ? bottom : 14,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [base.withValues(alpha: 0), base.withValues(alpha: 0.91)],
          stops: const [0.0, 0.28],
        ),
      ),
      child: Semantics(
        button: true,
        label: 'Thêm chi tiêu',
        excludeSemantics: true,
        child: Container(
          key: const ValueKey('event_add_expense'),
          height: 45,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment(-0.8, -1),
              end: Alignment(0.8, 1),
              colors: [Color(0xFF12715E), Color(0xFF07483B)],
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0x66FFFFFF)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x2B0A5D4B),
                blurRadius: 13,
                offset: Offset(0, 5),
              ),
            ],
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: onPressed,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.add_rounded, color: Colors.white, size: 22),
                  const SizedBox(width: 8),
                  Text(
                    'Thêm chi tiêu',
                    style: BbTypography.label(
                      size: 14,
                      color: Colors.white,
                      weight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NotFound extends StatelessWidget {
  final bool loading;
  final String message;

  const _NotFound({
    required this.loading,
    this.message = 'Không tìm thấy sự kiện này hoặc đã bị xóa.',
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BbCanvasShell(
        recipe: BbPageRecipe.event,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              children: [
                SizedBox(
                  height: 44,
                  child: Row(
                    children: [
                      BbUtilityCircleButton(
                        icon: Icons.arrow_back_rounded,
                        semanticLabel: 'Quay lại',
                        onTap: () => Navigator.of(context).maybePop(),
                        soft: true,
                      ),
                      const SizedBox(width: 6),
                      const BrandWordmark(),
                    ],
                  ),
                ),
                Expanded(
                  child: Center(
                    child: loading
                        ? const CircularProgressIndicator(color: _kGreen)
                        : Text(
                            message,
                            textAlign: TextAlign.center,
                            style: BbTypography.subtitle(size: 14),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
