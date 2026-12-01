part of 'trip_detail_page.dart';

/// Standalone GroupBudget workspace ("Nhóm chi tiêu"): the same Golden Journey
/// language as the Event workspace (summary card, three tabs, fixed add-expense
/// action) over the canonical `/group-budgets` API. It never creates or reads
/// an Event/Trip: the group id is the only identity used here.
class GroupDetailPage extends StatefulWidget {
  final int groupBudgetId;

  const GroupDetailPage({super.key, required this.groupBudgetId});

  @override
  State<GroupDetailPage> createState() => _GroupDetailPageState();
}

class _LimitEdit {
  final int? value; // null = tracking-only
  const _LimitEdit(this.value);
}

class _GroupDetailPageState extends State<GroupDetailPage> {
  late final GroupWorkspaceController _ws;
  final ValueNotifier<int> _tab = ValueNotifier<int>(0);
  final GlobalKey _menuKey = GlobalKey();
  int _expenseShown = _kExpensePage;

  @override
  void initState() {
    super.initState();
    _ws = GroupWorkspaceController(
      context.read<GroupBudgetRepo>(),
      widget.groupBudgetId,
    )..load();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<GroupBudgetController>().loadMembers(
        widget.groupBudgetId,
        force: true,
      );
    });
  }

  @override
  void dispose() {
    _ws.dispose();
    _tab.dispose();
    super.dispose();
  }

  List<Transaction> _expenses() {
    final list = List<Transaction>.of(_ws.transactions ?? const <Transaction>[]);
    list.sort((a, b) {
      final byDate = b.date.compareTo(a.date);
      return byDate != 0 ? byDate : (b.id ?? 0).compareTo(a.id ?? 0);
    });
    return list;
  }

  _Figures _figures(GroupBudget group, List<TripMember> members, List<Transaction> expenses) {
    final paid = <int, int>{};
    var sum = 0;
    for (final tx in expenses) {
      sum += tx.amount;
      final payer = tx.paidByUserId ?? tx.userId;
      paid[payer] = (paid[payer] ?? 0) + tx.amount;
    }
    final s = _ws.summary;
    return _Figures.group(
      memberCount: s?.activeMemberCount ?? members.length,
      // The authoritative summary wins; the ledger sum is only the fallback.
      spent: s?.totalSpent ?? sum,
      expenseCount: expenses.length,
      limit: s != null ? s.totalLimit : group.totalLimit,
      paid: paid,
      summaries: _ws.memberSummaries,
    );
  }

  @override
  Widget build(BuildContext context) {
    final groups = context.watch<GroupBudgetController>();
    final group = groups.findById(widget.groupBudgetId);
    final isDark = BbSurfaceTheme.isDark(context);
    if (group == null) {
      return _NotFound(
        loading: groups.isLoading,
        message: 'Không tìm thấy nhóm này hoặc bạn không còn quyền truy cập.',
      );
    }
    final user = context.watch<AuthController>().user;
    final cats = context.watch<CategoryController>().categories;
    final members = groups.membersOf(group.id) ?? const <TripMember>[];
    final metrics = BbLayoutMetrics.fromWidth(MediaQuery.sizeOf(context).width);
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final footerHeight = 45 + 10 + (safeBottom > 14 ? safeBottom : 14);
    final atmos = BbPageAtmosphere.of(BbPageRecipe.event)!;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BbCanvasShell(
        recipe: BbPageRecipe.event,
        child: ListenableBuilder(
          listenable: _ws,
          builder: (context, _) {
            final expenses = _expenses();
            final figures = _figures(group, members, expenses);
            return Stack(
              children: [
                Positioned.fill(
                  child: BbPersistentPage(
                    gutter: metrics.gutter,
                    isDark: isDark,
                    onRefresh: () async {
                      await groups.loadMembers(group.id, force: true);
                      await _ws.load(silent: true);
                    },
                    appBar: _Header(
                      menuKey: _menuKey,
                      onBack: () => Navigator.of(context).pop(),
                      onMenu: () => _openMenu(context, group, members, groups),
                      menuLabel: 'Quản lý nhóm',
                    ),
                    primary: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const _Crumb(
                          sessionLocal: false,
                          label: 'CHI TIẾT NHÓM CHI TIÊU',
                        ),
                        const SizedBox(height: 8),
                        _GroupHero(
                          group: group,
                          memberCount: figures.memberCount,
                          compact: metrics.isCompact,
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
                          child: _BudgetSummary(
                            figures: figures,
                            limitTitle: 'Hạn mức nhóm (cả vòng đời)',
                          ),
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
                              0 => _overview(
                                context,
                                group,
                                figures,
                                expenses,
                                cats,
                                members,
                                user?.id,
                              ),
                              1 => _membersTab(
                                context,
                                group,
                                groups,
                                members,
                                figures,
                                user?.id,
                              ),
                              _ => _expensesTab(
                                context,
                                group,
                                figures,
                                expenses,
                                cats,
                                members,
                                user?.id,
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
                    onPressed: () => _addExpense(context, group),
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

  /// Shown instead of a ledger when the server reports the standalone finance
  /// capability OFF: honest, not an empty ledger.
  Widget _disabledBlock() => _EmptyBlock(
    title: 'Chưa bật tài chính nhóm độc lập',
    message:
        _ws.errorMessage ??
        'Tính năng tài chính cho nhóm độc lập chưa được bật trên máy chủ này.',
    icon: Icons.lock_outline_rounded,
  );

  Widget _ledgerState({required Widget empty}) {
    if (_ws.financeDisabled) return _disabledBlock();
    if (_ws.isLoading && _ws.transactions == null) return const _LoadingBlock();
    if (_ws.hasError) {
      return _ErrorBlock(message: _ws.errorMessage!, onRetry: _ws.load);
    }
    return empty;
  }

  Widget _overview(
    BuildContext context,
    GroupBudget group,
    _Figures f,
    List<Transaction> expenses,
    List<Category> cats,
    List<TripMember> members,
    int? userId,
  ) {
    final recent = expenses.take(2).toList();
    final me = f.summaryOf(userId);
    final hasSettlement =
        me != null &&
        me.active &&
        (me.outstandingPayable > 0 || me.outstandingReceivable > 0);
    final s = _ws.summary;
    final showLedger =
        !_ws.financeDisabled &&
        !(_ws.isLoading && _ws.transactions == null) &&
        !_ws.hasError &&
        recent.isNotEmpty;

    return Column(
      key: const ValueKey('group_tab_overview'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _MiniCard(
                onTap: () => _tab.value = 1,
                icon: Icons.group_outlined,
                label: 'Thành viên',
                value: '${f.memberCount} người',
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: _MiniCard(
                icon: Icons.account_balance_wallet_outlined,
                label: 'Công nợ toàn nhóm',
                value: s == null
                    ? '—'
                    : Formatters.formatVND(s.totalOutstandingDebt),
              ),
            ),
          ],
        ),
        _SectionHead(
          title: 'Chi tiêu gần đây',
          actionLabel: 'Xem tất cả →',
          onAction: () => _tab.value = 2,
        ),
        if (!showLedger)
          _ledgerState(
            empty: const _EmptyBlock(
              title: 'Chưa có khoản chi',
              message: 'Ghi lại khoản chi đầu tiên của nhóm.',
            ),
          )
        else
          _Surface(
            child: Column(
              children: [
                for (var i = 0; i < recent.length; i++)
                  _ExpenseRow(
                    tx: recent[i],
                    category: _TripDetailPageState._catOf(cats, recent[i].categoryId),
                    payer: _payer(members, f, recent[i]),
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
        if (s != null && s.unallocatedAmount > 0)
          _Note(
            'Có ${Formatters.formatVND(s.unallocatedAmount)} chi tiêu chưa được phân bổ cho thành viên nên chưa tạo công nợ.',
          ),
        Align(
          alignment: Alignment.centerRight,
          child: MyDebtsEntryButton(
            groupBudgetId: group.id,
            label: 'Công nợ của tôi trong nhóm',
          ),
        ),
        _Note(
          f.hasLimit
              ? 'Hạn mức áp dụng cho cả vòng đời nhóm (không đặt lại theo tháng). Dự kiến/người chỉ là phép chia hạn mức, không phải công nợ.'
              : 'Nhóm chưa đặt hạn mức nên chỉ theo dõi chi tiêu.',
        ),
      ],
    );
  }

  Widget _membersTab(
    BuildContext context,
    GroupBudget group,
    GroupBudgetController groups,
    List<TripMember> members,
    _Figures f,
    int? userId,
  ) {
    final activeIds = members.map((m) => m.userId).toSet();
    final former = [
      for (final s in _ws.memberSummaries ?? const <EventMemberSummary>[])
        if (!s.active && !activeIds.contains(s.userId)) s,
    ];
    final owner = group.actorIsOwner;

    return Column(
      key: const ValueKey('group_tab_members'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHead(
          title: 'Thành viên (${members.length})',
          first: true,
          actionLabel: owner ? 'Thêm bạn' : null,
          actionIcon: Icons.add_rounded,
          onAction: owner ? () => _addMember(context, group, groups) : null,
        ),
        if (owner)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const ValueKey('group_import_members'),
              onPressed: () => _importMembers(context, group, groups),
              icon: const Icon(Icons.group_add_outlined, size: 18),
              label: const Text('Thêm từ nhóm khác'),
            ),
          ),
        if (members.isEmpty)
          const _EmptyBlock(
            title: 'Chưa tải được thành viên',
            message: 'Kéo để làm mới danh sách thành viên.',
            icon: Icons.group_outlined,
          )
        else
          _Surface(
            child: Column(
              children: [
                for (var i = 0; i < members.length; i++)
                  _MemberRow(
                    key: ValueKey('group_member_${members[i].userId}'),
                    name: members[i].name,
                    leader: _TripDetailPageState._isLeader(members[i]),
                    paid: f.paidBy(members[i].userId),
                    summary: f.summaryOf(members[i].userId),
                    first: i == 0,
                    onRemove:
                        owner &&
                            !_TripDetailPageState._isLeader(members[i]) &&
                            members[i].userId != userId
                        ? () => _confirmRemove(context, group, members[i], groups)
                        : null,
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
                    key: ValueKey('group_former_${former[i].userId}'),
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
            'Không tải được số liệu đóng góp chính thức; số tiền đã chi được cộng từ các khoản chi của nhóm.',
          ),
        const _Note(
          '“Đã chi” là khoản thành viên đã thanh toán, không phải nghĩa vụ chia tiền. Chỉ “Còn nợ” và “Chờ nhận” là công nợ.',
        ),
      ],
    );
  }

  Widget _expensesTab(
    BuildContext context,
    GroupBudget group,
    _Figures f,
    List<Transaction> expenses,
    List<Category> cats,
    List<TripMember> members,
    int? userId,
  ) {
    final shown = expenses.take(_expenseShown).toList();
    final ready =
        !_ws.financeDisabled &&
        !(_ws.isLoading && _ws.transactions == null) &&
        !_ws.hasError &&
        expenses.isNotEmpty;
    return Column(
      key: const ValueKey('group_tab_expenses'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHead(
          title: 'Chi tiêu (${expenses.length})',
          first: true,
          trailing: _Pill(text: Formatters.formatVND(f.spent)),
        ),
        if (!ready)
          _ledgerState(
            empty: const _EmptyBlock(
              title: 'Chưa có khoản chi',
              message: 'Nhấn Thêm chi tiêu để bắt đầu theo dõi.',
            ),
          )
        else ...[
          _Surface(
            child: Column(
              children: [
                for (var i = 0; i < shown.length; i++)
                  _groupExpenseRow(
                    context,
                    shown[i],
                    cats,
                    members,
                    f,
                    first: i == 0,
                    mine: shown[i].userId == userId,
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
        const _Note(
          'Chỉ người ghi khoản chi mới sửa hoặc xóa được; khoản đã có thanh toán/tất toán sẽ bị máy chủ từ chối thay đổi.',
        ),
      ],
    );
  }

  Widget _groupExpenseRow(
    BuildContext context,
    Transaction tx,
    List<Category> cats,
    List<TripMember> members,
    _Figures f, {
    required bool first,
    required bool mine,
  }) {
    final row = _ExpenseRow(
      key: ValueKey('group_expense_${tx.id}'),
      tx: tx,
      category: _TripDetailPageState._catOf(cats, tx.categoryId),
      payer: _payer(members, f, tx),
      first: first,
    );
    if (!mine || tx.id == null) return row;
    return Row(
      children: [
        Expanded(child: row),
        PopupMenuButton<String>(
          key: ValueKey('group_expense_menu_${tx.id}'),
          tooltip: 'Tùy chọn khoản chi',
          icon: const Icon(Icons.more_vert, size: 18),
          onSelected: (v) {
            if (v == 'edit') {
              _editExpense(context, tx);
            } else if (v == 'delete') {
              _deleteExpense(context, tx);
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'edit', child: Text('Sửa khoản chi')),
            PopupMenuItem(value: 'delete', child: Text('Xóa khoản chi')),
          ],
        ),
      ],
    );
  }

  static String _payer(List<TripMember> members, _Figures f, Transaction tx) {
    final id = tx.paidByUserId ?? tx.userId;
    for (final m in members) {
      if (m.userId == id && m.name.isNotEmpty) return m.name;
    }
    final s = f.summaryOf(id);
    if (s != null && s.name.isNotEmpty) return s.name;
    return 'Không xác định';
  }

  // ── Actions ─────────────────────────────────────────────────────────────

  void _snack(String text, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor: error ? BbColors.negative : BbColors.brand,
      ),
    );
  }

  Future<void> _addExpense(BuildContext context, GroupBudget group) async {
    if (_ws.financeDisabled) {
      _snack(
        'Tài chính nhóm độc lập chưa được bật trên máy chủ; chưa thể ghi khoản chi.',
        error: true,
      );
      return;
    }
    // Members are needed for the explicit split review.
    await context.read<GroupBudgetController>().loadMembers(group.id);
    if (!context.mounted) return;
    await AddExpenseModeSheet.show(context, groupBudgetId: group.id);
    if (!mounted) return;
    await _ws.load(silent: true);
  }

  Future<void> _editExpense(BuildContext context, Transaction tx) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => RecordExpensePage(existing: tx)),
    );
    if (mounted) await _ws.load(silent: true);
  }

  Future<void> _deleteExpense(BuildContext context, Transaction tx) async {
    final id = tx.id;
    if (id == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa khoản chi?'),
        content: Text('Xóa "${tx.title}" (${Formatters.formatVND(tx.amount)}) khỏi nhóm?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            key: const ValueKey('group_expense_delete_confirm'),
            style: FilledButton.styleFrom(backgroundColor: BbColors.negative),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final txCtrl = context.read<TransactionController>();
    final user = context.read<AuthController>().user;
    final done = await txCtrl.deleteTransaction(id);
    if (!mounted) return;
    if (!done) {
      _snack(txCtrl.errorMessage ?? 'Không thể xóa khoản chi.', error: true);
      return;
    }
    _snack('Đã xóa khoản chi');
    await _ws.load(silent: true);
    if (user != null && mounted) {
      // ignore: use_build_context_synchronously
      unawaited(FinancialRefresh.afterExpenseChange(this.context, user.id));
    }
  }

  Future<void> _addMember(
    BuildContext context,
    GroupBudget group,
    GroupBudgetController groups,
  ) async {
    final email = await AddTripMemberDialog.show(context, group.id);
    if (email == null) return;
    final ok = await groups.addMemberByEmail(group.id, email);
    if (ok && mounted) await _ws.load(silent: true);
    _snack(
      ok
          ? 'Đã thêm thành viên vào nhóm'
          : (groups.errorMessage ?? 'Không thể thêm thành viên'),
      error: !ok,
    );
  }

  Future<void> _importMembers(
    BuildContext context,
    GroupBudget group,
    GroupBudgetController groups,
  ) async {
    final actor = context.read<AuthController>().user?.id;
    if (actor == null) return;
    final added = await MemberImportSheet.show(
      context,
      actorUserId: actor,
      target: ImportTarget.group(
        context.read<GroupBudgetRepo>(),
        group.id,
        name: group.name,
      ),
    );
    if (added == true && mounted) {
      await groups.loadMembers(group.id, force: true);
      await _ws.load(silent: true);
    }
  }

  Future<void> _confirmRemove(
    BuildContext context,
    GroupBudget group,
    TripMember m,
    GroupBudgetController groups,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa thành viên?'),
        content: Text('Bạn có chắc muốn xóa "${m.name}" khỏi nhóm?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: BbColors.negative),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final done = await groups.removeMember(group.id, m.userId);
    if (done && mounted) await _ws.load(silent: true);
    _snack(
      done ? 'Đã xóa ${m.name} khỏi nhóm' : (groups.errorMessage ?? 'Không thể xóa thành viên'),
      error: !done,
    );
  }

  Future<void> _openMenu(
    BuildContext context,
    GroupBudget group,
    List<TripMember> members,
    GroupBudgetController groups,
  ) async {
    final box = _menuKey.currentContext?.findRenderObject() as RenderBox?;
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (box == null || overlay == null) return;
    final topLeft = box.localToGlobal(Offset.zero, ancestor: overlay);
    final position = RelativeRect.fromLTRB(
      topLeft.dx + box.size.width - 215,
      topLeft.dy + box.size.height,
      overlay.size.width - (topLeft.dx + box.size.width),
      0,
    );
    PopupMenuItem<String> item(String v, IconData icon, String text, {bool danger = false}) =>
        PopupMenuItem<String>(
          value: v,
          height: 44,
          child: Row(
            children: [
              Icon(icon, size: 18, color: danger ? BbColors.negative : BbColors.brand),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: BbTypography.label(
                    size: 12.5,
                    color: danger ? BbColors.negative : BbColors.ink,
                  ),
                ),
              ),
            ],
          ),
        );
    final owner = group.actorIsOwner;
    final choice = await showMenu<String>(
      context: context,
      position: position,
      color: const Color(0xFFF9FCFA),
      elevation: 6,
      constraints: const BoxConstraints(minWidth: 215, maxWidth: 260),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFD1E2DC)),
      ),
      items: [
        if (owner) item('rename', Icons.edit_outlined, 'Đổi tên / nhãn nhóm'),
        if (owner) item('budget', Icons.account_balance_wallet_outlined, 'Hạn mức nhóm'),
        if (owner) item('limits', Icons.tune_rounded, 'Giới hạn theo danh mục'),
        if (owner) item('transfer', Icons.swap_horiz_rounded, 'Chuyển quyền sở hữu'),
        if (owner && group.isStandalone)
          item('archive', Icons.inventory_2_outlined, 'Lưu trữ nhóm', danger: true),
        if (!owner) item('leave', Icons.logout_rounded, 'Rời nhóm', danger: true),
      ],
    );
    if (!context.mounted || choice == null) return;
    switch (choice) {
      case 'rename':
        await _rename(context, group, groups);
      case 'budget':
        await _editBudget(context, group, groups);
      case 'limits':
        await _editLimits(context, group, groups);
      case 'transfer':
        await _transfer(context, group, members, groups);
      case 'archive':
        await _archive(context, group, groups);
      case 'leave':
        await _leave(context, group, groups);
    }
  }

  Future<void> _rename(
    BuildContext context,
    GroupBudget group,
    GroupBudgetController groups,
  ) async {
    final name = TextEditingController(text: group.name);
    var tag = group.groupTag;
    final result = await showDialog<({String? name, String? tag})>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Đổi tên / nhãn nhóm'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                key: const ValueKey('group_rename_name'),
                controller: name,
                decoration: const InputDecoration(labelText: 'Tên nhóm'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<GroupTag>(
                initialValue: tag,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Nhãn'),
                items: [
                  for (final t in GroupTag.values)
                    DropdownMenuItem(value: t, child: Text(t.label)),
                ],
                onChanged: (v) => setLocal(() => tag = v ?? tag),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Hủy'),
            ),
            FilledButton(
              key: const ValueKey('group_rename_save'),
              onPressed: () {
                final n = name.text.trim();
                if (n.isEmpty) return;
                Navigator.pop(ctx, (
                  name: n == group.name ? null : n,
                  tag: tag.code == group.groupTag.code ? null : tag.code,
                ));
              },
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
    name.dispose();
    if (result == null || (result.name == null && result.tag == null)) return;
    final ok = await groups.rename(group.id, name: result.name, tag: result.tag);
    _snack(
      ok ? 'Đã cập nhật nhóm' : (groups.errorMessage ?? 'Không thể cập nhật nhóm'),
      error: !ok,
    );
  }

  Future<void> _editBudget(
    BuildContext context,
    GroupBudget group,
    GroupBudgetController groups,
  ) async {
    final ctrl = TextEditingController(text: group.totalLimit?.toString() ?? '');
    String? error;
    final edit = await showDialog<_LimitEdit>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Hạn mức nhóm'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                key: const ValueKey('group_budget_field'),
                controller: ctrl,
                autofocus: true,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Hạn mức cả vòng đời (₫)',
                  helperText: 'Để trống = chỉ theo dõi, không giới hạn.',
                  errorText: error,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Hủy'),
            ),
            FilledButton(
              key: const ValueKey('group_budget_save'),
              onPressed: () {
                final r = VndAmount.parse(ctrl.text, required: false);
                if (!r.isValid) {
                  setLocal(() => error = r.message);
                  return;
                }
                Navigator.pop(ctx, _LimitEdit(r.value));
              },
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
    if (edit == null) return;
    final ok = await groups.setBudget(group.id, edit.value);
    if (ok && mounted) await _ws.load(silent: true);
    _snack(
      ok ? 'Đã cập nhật hạn mức' : (groups.errorMessage ?? 'Không thể cập nhật hạn mức'),
      error: !ok,
    );
  }

  Future<void> _editLimits(
    BuildContext context,
    GroupBudget group,
    GroupBudgetController groups,
  ) async {
    final categories = context.read<CategoryController>().visibleCategories;
    Map<int, int> current;
    try {
      current = await groups.loadCategoryLimits(group.id);
    } catch (_) {
      _snack('Chưa tải được giới hạn danh mục hiện tại; chưa thể sửa.', error: true);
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
    var results = await groups.applyCategoryLimits(
      group.id,
      desired: desired,
      current: current,
    );
    // Each category has its own outcome; only rejected ones are re-sent, and
    // only when the user asks.
    while (context.mounted) {
      final failed = results.where((r) => !r.ok).toList();
      if (failed.isEmpty) {
        _snack('Đã cập nhật giới hạn danh mục');
        await _ws.load(silent: true);
        break;
      }
      if (!context.mounted) break;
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
      final retried = await groups.retryCategoryLimits(group.id, failed);
      results = [...results.where((r) => r.ok), ...retried];
    }
  }

  Future<void> _transfer(
    BuildContext context,
    GroupBudget group,
    List<TripMember> members,
    GroupBudgetController groups,
  ) async {
    final me = context.read<AuthController>().user?.id;
    final others = [for (final m in members) if (m.userId != me) m];
    if (others.isEmpty) {
      _snack('Nhóm chưa có thành viên khác để nhận quyền sở hữu.', error: true);
      return;
    }
    final target = await showDialog<TripMember>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Chuyển quyền sở hữu cho'),
        children: [
          for (final m in others)
            SimpleDialogOption(
              key: ValueKey('group_transfer_${m.userId}'),
              onPressed: () => Navigator.pop(ctx, m),
              child: Text(m.name.isEmpty ? 'Tài khoản #${m.userId}' : m.name),
            ),
        ],
      ),
    );
    if (target == null || !context.mounted) return;
    final ok = await groups.transferOwnership(group.id, target.userId);
    if (ok && mounted) {
      await groups.loadMembers(group.id, force: true);
      await _ws.load(silent: true);
    }
    _snack(
      ok ? 'Đã chuyển quyền sở hữu' : (groups.errorMessage ?? 'Không thể chuyển quyền sở hữu'),
      error: !ok,
    );
  }

  Future<void> _archive(
    BuildContext context,
    GroupBudget group,
    GroupBudgetController groups,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Lưu trữ nhóm?'),
        content: const Text(
          'Nhóm sẽ ẩn khỏi danh sách và không nhận thêm chi tiêu; lịch sử tài chính được giữ lại. Nhóm còn công nợ chưa tất toán sẽ không thể lưu trữ.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            key: const ValueKey('group_archive_confirm'),
            style: FilledButton.styleFrom(backgroundColor: BbColors.negative),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Lưu trữ'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final done = await groups.archive(group.id);
    if (!mounted) return;
    if (done) {
      _snack('Đã lưu trữ nhóm "${group.name}"');
      Navigator.of(this.context).pop();
    } else {
      _snack(groups.errorMessage ?? 'Không thể lưu trữ nhóm', error: true);
    }
  }

  Future<void> _leave(
    BuildContext context,
    GroupBudget group,
    GroupBudgetController groups,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rời nhóm?'),
        content: const Text(
          'Bạn vẫn xem được các khoản nợ và biên nhận của riêng mình sau khi rời nhóm.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            key: const ValueKey('group_leave_confirm'),
            style: FilledButton.styleFrom(backgroundColor: BbColors.negative),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Rời nhóm'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final done = await groups.leave(group.id);
    if (!mounted) return;
    if (done) {
      _snack('Đã rời nhóm "${group.name}"');
      Navigator.of(this.context).pop();
    } else {
      _snack(groups.errorMessage ?? 'Không thể rời nhóm', error: true);
    }
  }
}

/// Group header card: same Event-cover surface without Event dates or art.
class _GroupHero extends StatelessWidget {
  final GroupBudget group;
  final int memberCount;
  final bool compact;

  const _GroupHero({
    required this.group,
    required this.memberCount,
    required this.compact,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: '${group.name}, ${group.groupTag.label}, $memberCount thành viên',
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
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 17, 16, 17),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'NHÓM CHI TIÊU · ${group.groupTag.label.toUpperCase()}',
                    style: BbTypography.metadata(size: 12, color: _kLabel),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    group.name,
                    key: const ValueKey('group_hero_name'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: BbTypography.eventTitle(
                      size: compact ? 27 : 31,
                      color: BbColors.brand,
                    ).copyWith(letterSpacing: -1.1),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _Pill(
                        icon: Icons.group_outlined,
                        text: '$memberCount thành viên',
                        color: const Color(0xDEFCFDF7),
                      ),
                      if (group.isEventLinked)
                        const _Pill(
                          icon: Icons.celebration_outlined,
                          text: 'Thuộc một sự kiện',
                          color: Color(0xDEFCFDF7),
                        ),
                    ],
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
