import 'package:flutter/material.dart';

import '../../../../core/widgets/persistent_page_layout.dart';

import 'package:provider/provider.dart';

import '../../../../core/constants/formatters.dart';
import '../../../../core/constants/app_routes.dart';
import '../../../../core/design/app_typography.dart';
import '../../../../core/design/design_tokens.dart';
import '../../../../core/widgets/brand_header.dart';
import '../../../../core/widgets/budget_progress_bar.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/finance_chart_panel.dart';
import '../../../../core/widgets/floating_dock.dart';
import '../../../../core/widgets/ivory_panel.dart';
import '../../../../core/widgets/luminous_surfaces.dart';
import '../../../../domain/entities/transaction.dart';
import '../../../../domain/entities/trip.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../notifications/presentation/controllers/notification_controller.dart';
import '../../../notifications/presentation/pages/notifications_sheet.dart';
import '../../../transactions/presentation/pages/record_expense_page.dart';
import '../../../transactions/presentation/controllers/transaction_controller.dart';
import '../controllers/trip_controller.dart';
import '../widgets/add_trip_sheet.dart';
import '../widgets/event_cover.dart';
import 'trip_detail_page.dart';

class TripsPage extends StatefulWidget {
  const TripsPage({super.key});

  @override
  State<TripsPage> createState() => _TripsPageState();
}

class _TripsPageState extends State<TripsPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final user = context.read<AuthController>().user;
      if (user != null) {
        context.read<TripController>().load(user.id);
      }
    });
  }

  String? _eventImageAsset(String name, int index) =>
      eventCoverAsset(name, index);

  /// Shared dock navigation. Events is not a dock tab, so no tab is active;
  /// destinations reuse the existing `/home` route + `tab` arguments.
  void _onDockTab(int index) {
    final tab = switch (index) {
      1 => 'transactions',
      2 => 'profile',
      3 => 'buddy',
      _ => 'home',
    };
    Navigator.of(context).pushNamedAndRemoveUntil(
      AppRoutes.home,
      (route) => false,
      arguments: {'tab': tab},
    );
  }

  @override
  Widget build(BuildContext context) {
    final tripCtrl = context.watch<TripController>();
    final authCtrl = context.watch<AuthController>();
    final txCtrl = context.watch<TransactionController>();
    final notifCtrl = context.watch<NotificationController>();
    final user = authCtrl.user;

    if (user == null) {
      return Scaffold(
        backgroundColor: BbColors.canvas,
        appBar: AppBar(title: const Text('Ngân sách sự kiện')),
        body: const Center(
          child: Text('Vui lòng đăng nhập để xem danh sách sự kiện.'),
        ),
      );
    }

    final trips = tripCtrl.trips;
    final totalBudget = trips.fold<int>(
      0,
      (sum, t) => sum + (t.budgetLimit ?? 0),
    );
    final Map<int, int> spentByTrip = {};
    for (final tx in txCtrl.allTransactions) {
      if (tx.tripId != null) {
        spentByTrip[tx.tripId!] = (spentByTrip[tx.tripId!] ?? 0) + tx.amount;
      }
    }
    final totalSpent = trips.fold<int>(
      0,
      (sum, t) => sum + (spentByTrip[t.id ?? -1] ?? 0),
    );
    final usedRatio = totalBudget > 0 ? (totalSpent / totalBudget) : 0.0;

    // Calculate honest settlement totals across events with member expenses
    int openSettlementCount = 0;
    int totalToReceive = 0;
    int totalToPay = 0;
    for (final trip in trips) {
      final eventTxs = txCtrl.allTransactions
          .where((tx) => tx.tripId == trip.id)
          .toList();
      if (eventTxs.isEmpty || trip.members.length <= 1) continue;
      final eventSpent = eventTxs.fold<int>(0, (s, tx) => s + tx.amount);
      final fairShare = (eventSpent / trip.members.length).round();
      final userPaid = eventTxs
          .where((tx) => (tx.paidByUserId ?? tx.userId) == user.id)
          .fold<int>(0, (s, tx) => s + tx.amount);
      final net = userPaid - fairShare;
      if (net != 0) {
        openSettlementCount++;
        if (net > 0) {
          totalToReceive += net;
        } else {
          totalToPay += net.abs();
        }
      }
    }

    final metrics = BbLayoutMetrics.fromWidth(MediaQuery.sizeOf(context).width);
    final dockInset =
        BbSpacing.dockHeight +
        BbSpacing.dockBottomMargin +
        MediaQuery.paddingOf(context).bottom +
        24;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 20;

    EditorialHeaderBlock title(BbHeaderPart part) => EditorialHeaderBlock(
      part: part,
      headline: 'Ngân sách sự kiện',
      subtitle: 'Lên kế hoạch, chi tiêu và tất toán cùng nhau.',
      userName: user.name,
      unreadCount: notifCtrl.unreadCount,
      onBack: () => Navigator.of(context).pop(),
      onNotificationsTap: () => NotificationsSheet.show(context),
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BbCanvasShell(
        recipe: BbPageRecipe.event,
        child: Stack(
          children: [
            Positioned.fill(
              child: BbPersistentPage(
                gutter: metrics.gutter,
                isDark: BbSurfaceTheme.isDark(context),
                bottomInset: dockInset,
                onRefresh: () => tripCtrl.load(user.id, force: true),
                appBar: title(BbHeaderPart.appBar),
                primary: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    title(BbHeaderPart.content),

                    const SizedBox(height: 18),

                    // Overview: Golden Horizon light sage-aqua signature material
                    LuminousSignatureCard(
                      recipe: BbPageRecipe.event,
                      padding: const EdgeInsets.all(20),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _AdaptiveBadgeRow(
                                  label: Text(
                                    'Ngân sách sự kiện đang mở',
                                    style: BbTypography.metadata(
                                      size: 12.5,
                                      color: BbColors.mutedStrong,
                                    ),
                                  ),
                                  badge: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: usedRatio >= 1.0
                                          ? BbColors.negative
                                          : BbColors.tagFill,
                                      borderRadius: BorderRadius.circular(
                                        BbRadii.pill,
                                      ),
                                    ),
                                    child: Text(
                                      usedRatio >= 1.0
                                          ? 'Vượt mức'
                                          : 'Đúng tiến độ',
                                      style: BbTypography.metadata(
                                        size: 11,
                                        color: usedRatio >= 1.0
                                            ? BbColors.white
                                            : BbColors.tagInk,
                                        weight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    Formatters.formatVND(totalBudget),
                                    style: BbTypography.heroAmount(
                                      size: 34,
                                      color: BbColors.brand,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Tổng đã chi: ${Formatters.formatVND(totalSpent)}',
                                  style: BbTypography.uiAmount(
                                    size: 13.5,
                                    color: BbColors.mutedStrong,
                                    weight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 14),
                          CircularProgressRing(
                            ratio: usedRatio,
                            size: 60,
                            strokeWidth: 5.5,
                            trackColor: BbColors.sageSoft,
                            textColor: BbColors.ink,
                            progressColor: usedRatio >= 1.0
                                ? BbColors.negativeBar
                                : BbColors.forest,
                            centerSubtitle: 'Đã dùng',
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: BbSpacing.sectionGap),

                    // Section Header + New Event button
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Sự kiện của bạn (${trips.length})',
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
                        InkWell(
                          onTap: () => AddTripSheet.show(context),
                          borderRadius: BorderRadius.circular(BbRadii.pill),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: BbColors.surface,
                              borderRadius: BorderRadius.circular(BbRadii.pill),
                              border: Border.all(color: BbColors.border),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    color: BbColors.forest,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Icon(
                                    Icons.add_rounded,
                                    color: BbColors.white,
                                    size: 16,
                                  ),
                                ),
                                const SizedBox(width: 7),
                                Text(
                                  'Tạo sự kiện',
                                  style: BbTypography.label(size: 13),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.symmetric(horizontal: metrics.gutter),
                    sliver: SliverList.list(
                      children: [
                        const SizedBox(height: 12),

                        if (tripCtrl.isLoading && trips.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 40),
                            child: Center(
                              child: CircularProgressIndicator(
                                color: BbColors.forest,
                              ),
                            ),
                          )
                        else if (trips.isEmpty)
                          IvoryPanel(
                            child: EmptyState(
                              icon: Icons.celebration_outlined,
                              title: 'Chưa có sự kiện nào',
                              subtitle: 'Lập ngân sách cho chuyến đi hoặc buổi tiệc để theo dõi chi tiêu nhóm.',
                              actionLabel: 'Tạo sự kiện đầu tiên',
                              onAction: () => AddTripSheet.show(context),
                            ),
                          )
                        else
                          for (int i = 0; i < trips.length; i++) ...[
                            _EventCoverCard(
                              trip: trips[i],
                              spent: spentByTrip[trips[i].id ?? -1] ?? 0,
                              imageAsset: _eventImageAsset(trips[i].name, i),
                              onTap: () {
                                final id = trips[i].id;
                                if (id == null) return;
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => TripDetailPage(tripId: id),
                                  ),
                                );
                              },
                            ),
                            const SizedBox(height: 12),
                          ],

                        const SizedBox(height: 10),

                        // Open settlements section
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Khoản cần tất toán',
                                style: BbTypography.sectionTitle(size: 22),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            TextButton(
                              onPressed: () {
                                if (trips.isNotEmpty &&
                                    trips.first.id != null) {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => TripDetailPage(
                                        tripId: trips.first.id!,
                                      ),
                                    ),
                                  );
                                }
                              },
                              child: const Text('Xem tất cả'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        _TactileSettlementLedger(
                          openSettlementCount: openSettlementCount,
                          totalToReceive: totalToReceive,
                          totalToPay: totalToPay,
                          trips: trips,
                          transactions: txCtrl.allTransactions,
                          currentUserId: user.id,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // Shared navigation dock (same widget as the app shell).
            if (!keyboardOpen)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: FloatingNavigationDock(
                  activeIndex: -1,
                  onSelectTab: _onDockTab,
                  onAddPressed: () => AddExpenseModeSheet.show(context),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Tactile paper-receipt settlement ledger with serrated bottom edge and one-tap stamp toggle.
class _TactileSettlementLedger extends StatefulWidget {
  final int openSettlementCount;
  final int totalToReceive;
  final int totalToPay;
  final List<Trip> trips;
  final List<Transaction> transactions;
  final int currentUserId;

  const _TactileSettlementLedger({
    required this.openSettlementCount,
    required this.totalToReceive,
    required this.totalToPay,
    required this.trips,
    required this.transactions,
    required this.currentUserId,
  });

  @override
  State<_TactileSettlementLedger> createState() =>
      _TactileSettlementLedgerState();
}

class _TactileSettlementLedgerState extends State<_TactileSettlementLedger> {
  final Set<int> _settledTripIds = {};

  @override
  Widget build(BuildContext context) {
    final rows = <(int tripId, String title, int net)>[];
    for (final trip in widget.trips) {
      if (trip.id == null || trip.members.length <= 1) continue;
      final txs = widget.transactions
          .where((tx) => tx.tripId == trip.id)
          .toList();
      if (txs.isEmpty) continue;
      final total = txs.fold<int>(0, (s, tx) => s + tx.amount);
      final fair = (total / trip.members.length).round();
      final paid = txs
          .where((tx) => (tx.paidByUserId ?? tx.userId) == widget.currentUserId)
          .fold<int>(0, (s, tx) => s + tx.amount);
      final net = paid - fair;
      if (net != 0) {
        rows.add((trip.id!, trip.name, net));
      }
    }

    // Golden Horizon warm pearl (page surface3) instead of the old lavender.
    final event = BbPageAtmosphere.of(BbPageRecipe.event)!;
    final pearlEnd = Color.lerp(event.surface1, event.surface3, 0.6)!;

    return Container(
      decoration: BoxDecoration(boxShadow: BbShadows.card),
      child: Column(
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [event.surface1, pearlEnd],
              ),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(BbRadii.card),
              ),
              border: Border.all(color: BbColors.white.withValues(alpha: 0.9)),
            ),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    PastelIconTile(
                      icon: Icons.receipt_long_outlined,
                      backgroundColor: event.surface3,
                      iconColor: BbColors.forest,
                      size: 40,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        widget.openSettlementCount > 0
                            ? '${widget.openSettlementCount} sự kiện có chênh lệch chia tiền'
                            : 'Mọi khoản chi nhóm đã cân bằng',
                        style: BbTypography.label(size: 14.5),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Sẽ nhận lại',
                            style: BbTypography.metadata(size: 11.5),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            Formatters.formatVND(widget.totalToReceive),
                            style: BbTypography.uiAmount(
                              size: 16,
                              color: BbColors.forest,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(width: 1, height: 30, color: BbColors.border),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Cần trả thêm',
                            style: BbTypography.metadata(size: 11.5),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            Formatters.formatVND(widget.totalToPay),
                            style: BbTypography.uiAmount(
                              size: 16,
                              color: BbColors.terracottaText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (rows.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Divider(height: 1),
                  const SizedBox(height: 8),
                  for (final r in rows)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              r.$2,
                              style: BbTypography.body(
                                size: 13.5,
                                weight: FontWeight.w500,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            r.$3 > 0
                                ? '+${Formatters.formatVND(r.$3)}'
                                : '−${Formatters.formatVND(r.$3.abs())}',
                            style: BbTypography.uiAmount(
                              size: 13.5,
                              color: r.$3 > 0
                                  ? BbColors.forest
                                  : BbColors.terracottaText,
                            ),
                          ),
                          const SizedBox(width: 8),
                          InkWell(
                            onTap: () {
                              setState(() {
                                if (_settledTripIds.contains(r.$1)) {
                                  _settledTripIds.remove(r.$1);
                                } else {
                                  _settledTripIds.add(r.$1);
                                }
                              });
                            },
                            borderRadius: BorderRadius.circular(BbRadii.pill),
                            child: AnimatedContainer(
                              duration: BbMotion.control,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: _settledTripIds.contains(r.$1)
                                    ? BbColors.forest
                                    : BbColors.surface,
                                borderRadius: BorderRadius.circular(
                                  BbRadii.pill,
                                ),
                                border: Border.all(
                                  color: _settledTripIds.contains(r.$1)
                                      ? BbColors.forest
                                      : BbColors.border,
                                ),
                              ),
                              child: Text(
                                _settledTripIds.contains(r.$1)
                                    ? 'Đã tất toán'
                                    : 'Xác nhận',
                                style: BbTypography.metadata(
                                  size: 11,
                                  color: _settledTripIds.contains(r.$1)
                                      ? BbColors.white
                                      : BbColors.ink,
                                  weight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ),
          SizedBox(
            height: 10,
            width: double.infinity,
            child: CustomPaint(painter: _ReceiptEdgePainter(pearlEnd)),
          ),
        ],
      ),
    );
  }
}

class _ReceiptEdgePainter extends CustomPainter {
  final Color color;
  const _ReceiptEdgePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..moveTo(0, 0);
    const toothWidth = 12.0;
    final count = (size.width / toothWidth).ceil();
    for (int i = 0; i < count; i++) {
      final x1 = i * toothWidth + toothWidth * 0.5;
      final x2 = (i + 1) * toothWidth;
      path.lineTo(x1, size.height);
      path.lineTo(x2, 0);
    }
    path.close();

    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _ReceiptEdgePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Golden Horizon cover tone (`#E0EEE8`): base surface and fade colour.
const Color _kCoverTone = Color(0xFFE0EEE8);

class _EventCoverCard extends StatelessWidget {
  final Trip trip;
  final int spent;
  final String? imageAsset;
  final VoidCallback onTap;

  const _EventCoverCard({
    required this.trip,
    required this.spent,
    required this.imageAsset,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final limit = trip.budgetLimit ?? 0;
    final ratio = limit > 0 ? (spent / limit) : 0.0;
    final pct = (ratio * 100).round();

    final String statusLabel;
    final Color statusBg;
    final Color statusFg;
    if (limit > 0 && spent > limit) {
      statusLabel = 'Vượt ngân sách';
      statusBg = BbColors.terracottaText;
      statusFg = BbColors.white;
    } else if (limit > 0 && ratio >= 0.8) {
      statusLabel = 'Gần hạn mức';
      statusBg = BbColors.peach;
      statusFg = BbColors.ink;
    } else {
      statusLabel = 'Đúng tiến độ';
      statusBg = BbColors.forest;
      statusFg = BbColors.white;
    }

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(BbRadii.card),
        boxShadow: BbShadows.card,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(BbRadii.card),
        child: Material(
          color: _kCoverTone,
          child: Stack(
            children: [
              // Cover photo, faded into the tonal sage-aqua surface with the
              // approved 90deg overlay (no hard seam). Missing/failed image
              // falls back to the plain tonal surface.
              if (imageAsset != null)
                Positioned.fill(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FractionallySizedBox(
                      widthFactor: 0.64,
                      heightFactor: 1,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.asset(
                            imageAsset!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) =>
                                const ColoredBox(color: _kCoverTone),
                          ),
                          const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.centerLeft,
                                end: Alignment.centerRight,
                                colors: [
                                  Color(0xFFE0EEE8),
                                  Color(0xF5E0EEE8),
                                  Color(0x78E0EEE8),
                                  Color(0x1CE0EEE8),
                                ],
                                stops: [0.0, 0.38, 0.72, 1.0],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(BbRadii.card),
                  border: Border.all(
                    color: BbColors.white.withValues(alpha: 0.85),
                    width: 1.2,
                  ),
                ),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            trip.name,
                            style: BbTypography.eventTitle(size: 24),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: statusBg,
                            borderRadius: BorderRadius.circular(BbRadii.pill),
                          ),
                          child: Text(
                            statusLabel,
                            style: BbTypography.metadata(
                              size: 11,
                              color: statusFg,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.calendar_today_outlined,
                              size: 13,
                              color: BbColors.muted,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${Formatters.formatDayMonth(trip.startDate)}'
                              '${trip.endDate != null ? ' – ${Formatters.formatDayMonth(trip.endDate!)}' : ''}',
                              style: BbTypography.metadata(size: 12),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.group_outlined,
                              size: 14,
                              color: BbColors.muted,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${trip.members.length} thành viên',
                              style: BbTypography.metadata(size: 12),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                limit > 0
                                    ? '${Formatters.formatVND(spent)} / ${Formatters.formatVND(limit)}'
                                    : '${Formatters.formatVND(spent)} đã chi',
                                style: BbTypography.secondaryAmount(size: 20),
                              ),
                              const SizedBox(height: 7),
                              BudgetProgressBar(percent: ratio, height: 7),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: BbColors.surface.withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(BbRadii.pill),
                          ),
                          child: Text(
                            limit > 0 ? '$pct%' : 'Chưa đặt',
                            style: BbTypography.uiAmount(
                              size: 12,
                              color: BbColors.forest,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              // State layer. It is the TOPMOST child so hover / pressed /
              // keyboard-focus ink paints over the cover image and the
              // content, covering the whole rounded card. (When the InkWell
              // was the Stack's parent, the ink painted on the Material
              // below the opaque photo and showed only over the left part.)
              Positioned.fill(
                child: Semantics(
                  button: true,
                  label:
                      '${trip.name}, $statusLabel, '
                      '${Formatters.formatVND(spent)}',
                  excludeSemantics: true,
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      onTap: onTap,
                      borderRadius: BorderRadius.circular(BbRadii.card),
                      hoverColor: BbColors.forest.withValues(alpha: 0.05),
                      focusColor: BbColors.forest.withValues(alpha: 0.09),
                      highlightColor: BbColors.forest.withValues(alpha: 0.08),
                      splashColor: BbColors.forest.withValues(alpha: 0.10),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Label + badge. Normal text scale: one row (label wraps, badge stays).
/// Large text scale (>= 1.3x): the badge drops under the label instead of
/// overflowing (P3-FINAL-06C.1).
class _AdaptiveBadgeRow extends StatelessWidget {
  final Widget label;
  final Widget badge;

  const _AdaptiveBadgeRow({required this.label, required this.badge});

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(100) / 100;
    if (scale >= 1.3) {
      return Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [label, badge],
      );
    }
    return Row(
      children: [
        Flexible(child: label),
        const SizedBox(width: 8),
        badge,
      ],
    );
  }
}
