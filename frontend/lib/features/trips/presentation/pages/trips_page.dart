import '../../../payments/presentation/controllers/payment_controller.dart';
import '../../../payments/presentation/pages/debts_page.dart';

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
import '../../../../domain/entities/trip.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../notifications/presentation/controllers/notification_controller.dart';
import '../../../notifications/presentation/pages/notifications_sheet.dart';
import '../../../transactions/presentation/pages/record_expense_page.dart';
import '../controllers/trip_controller.dart';
import '../widgets/add_trip_sheet.dart';
import '../widgets/event_cover.dart';
import '../../../../core/widgets/skeleton/skeleton.dart';
import 'trip_detail_page.dart';

/// First-load content of the Events overview card: same 20 dp padding and
/// label / hero amount / detail line / 60 dp ring rhythm as the loaded card.
class _EventsOverviewBones extends StatelessWidget {
  const _EventsOverviewBones();

  @override
  Widget build(BuildContext context) {
    return const SkeletonSection(
      semanticLabel: 'Đang tải ngân sách sự kiện',
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 22,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: SkeletonBone.line(width: 150, height: 12),
                  ),
                ),
                SizedBox(height: 8),
                SizedBox(
                  height: 41,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: SkeletonBone(width: 170, height: 32, radius: 10),
                  ),
                ),
                SizedBox(height: 8),
                SkeletonBone.line(width: 130, height: 14),
              ],
            ),
          ),
          SizedBox(width: 14),
          SkeletonBone.circle(60),
        ],
      ),
    );
  }
}

/// First-load placeholder for the Event list: two cover-card shaped bones
/// (BbRadii.card, card shadow, 16 dp padding), 12 dp apart like the real list.
class _EventCardsSkeleton extends StatelessWidget {
  const _EventCardsSkeleton();

  @override
  Widget build(BuildContext context) {
    Widget card() => Container(
      height: 150,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: BbColors.surface,
        borderRadius: BorderRadius.circular(BbRadii.card),
        boxShadow: BbShadows.card,
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SkeletonBone.line(width: 170, height: 18),
          SizedBox(height: 8),
          SkeletonBone.line(width: 120, height: 12),
          Spacer(),
          SkeletonBone.line(width: 110, height: 14),
          SizedBox(height: 10),
          SkeletonBone(height: 7, radius: 4),
        ],
      ),
    );
    return SkeletonSection(
      semanticLabel: 'Đang tải danh sách sự kiện',
      child: Column(children: [card(), const SizedBox(height: 12), card(), const SizedBox(height: 12)]),
    );
  }
}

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
        context.read<PaymentController>().loadAll(user.id);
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
    // Spending comes from the authoritative Event summary (every member's
    // expenses), never from the personal list. A missing summary is
    // "unavailable", not zero.
    final Map<int, int> spentByTrip = {};
    var summariesMissing = false;
    for (final t in trips) {
      final s = t.id == null ? null : tripCtrl.summaryOf(t.id!);
      if (s != null) {
        spentByTrip[t.id!] = s.totalSpent;
      } else {
        summariesMissing = true;
      }
    }
    if (summariesMissing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final c = context.read<TripController>();
        for (final t in c.trips) {
          c.loadSummary(t);
        }
      });
    }
    final totalSpent = spentByTrip.values.fold<int>(0, (s, v) => s + v);
    final usedRatio = totalBudget > 0 ? (totalSpent / totalBudget) : 0.0;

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
                      // First load: bones instead of a fake "0 ₫" budget total.
                      child: (tripCtrl.isLoading && trips.isEmpty)
                          ? const _EventsOverviewBones()
                          : Row(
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
                                  summariesMissing
                                      ? 'Đã chi (chưa đủ dữ liệu): ${Formatters.formatVND(totalSpent)}'
                                      : 'Tổng đã chi: ${Formatters.formatVND(totalSpent)}',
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
                          const _EventCardsSkeleton()
                        else if (trips.isEmpty &&
                            tripCtrl.errorMessage != null &&
                            !tripCtrl.isLoaded)
                          IvoryPanel(
                            child: EmptyState(
                              icon: Icons.cloud_off_outlined,
                              title: 'Không tải được danh sách sự kiện',
                              subtitle: tripCtrl.errorMessage!,
                              actionLabel: 'Tải lại',
                              onAction: () => tripCtrl.load(user.id, force: true),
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
                              spent: spentByTrip[trips[i].id ?? -1],
                              summaryFailed: tripCtrl.summaryFailed(
                                trips[i].id ?? -1,
                              ),
                              onRetrySummary: () =>
                                  tripCtrl.loadSummary(trips[i], force: true),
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
                                style: BbTypography.sectionTitle(
                                  size: 22,
                                  color: BbColors.primaryTextOn(
                                    Theme.of(context).brightness == Brightness.dark,
                                  ),
                                ),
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
                        _EventObligationsPanel(
                          trips: trips,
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
/// The actor's REAL obligations, from `GET /debts/mine` (the debt service), not
/// from an equal-share guess over the personal list. There is no local
/// "settled" toggle: a debt is settled only by a confirmed payment.
class _EventObligationsPanel extends StatelessWidget {
  final List<Trip> trips;
  final int currentUserId;

  const _EventObligationsPanel({
    required this.trips,
    required this.currentUserId,
  });

  @override
  Widget build(BuildContext context) {
    final pay = context.watch<PaymentController>();
    final event = BbPageAtmosphere.of(BbPageRecipe.event)!;
    final pearlEnd = Color.lerp(event.surface1, event.surface3, 0.6)!;

    final payable = <int?, int>{};
    final receivable = <int?, int>{};
    for (final d in pay.debts) {
      if (d.remainingAmount <= 0) continue;
      if (d.debtorUserId == currentUserId) {
        payable[d.eventId] = (payable[d.eventId] ?? 0) + d.remainingAmount;
      } else if (d.creditorUserId == currentUserId) {
        receivable[d.eventId] =
            (receivable[d.eventId] ?? 0) + d.remainingAmount;
      }
    }
    final totalPay = payable.values.fold<int>(0, (s, v) => s + v);
    final totalReceive = receivable.values.fold<int>(0, (s, v) => s + v);
    final failed = pay.debtsError != null;
    final loaded = pay.debtsLoaded;

    String title;
    if (!loaded && failed) {
      title = 'Chưa tải được công nợ';
    } else if (!loaded) {
      title = 'Đang tải công nợ...';
    } else if (totalPay + totalReceive > 0) {
      title = 'Công nợ chưa thanh toán của bạn';
    } else {
      title = 'Bạn không có khoản nợ chưa thanh toán';
    }
    String eventName(int? id) {
      if (id == null) return 'Sự kiện khác';
      for (final t in trips) {
        if (t.id == id) return t.name;
      }
      return 'Sự kiện khác';
    }

    final ids = {...payable.keys, ...receivable.keys};

    return Container(
      key: const ValueKey('event_obligations_panel'),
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
                      child: Text(title, style: BbTypography.label(size: 14.5)),
                    ),
                  ],
                ),
                ...[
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
                              loaded ? Formatters.formatVND(totalReceive) : '—',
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
                              loaded ? Formatters.formatVND(totalPay) : '—',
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
                  if (loaded && ids.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    const Divider(height: 1),
                    const SizedBox(height: 8),
                    for (final id in ids)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                eventName(id),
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
                              [
                                if ((receivable[id] ?? 0) > 0)
                                  '+${Formatters.formatVND(receivable[id]!)}',
                                if ((payable[id] ?? 0) > 0)
                                  '−${Formatters.formatVND(payable[id]!)}',
                              ].join('  '),
                              style: BbTypography.uiAmount(
                                size: 13.5,
                                color: (payable[id] ?? 0) > 0
                                    ? BbColors.terracottaText
                                    : BbColors.forest,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ],
                if (failed) ...[
                  const SizedBox(height: 8),
                  Text(
                    pay.debtsError!,
                    style: BbTypography.metadata(
                      size: 12,
                      color: BbColors.terracottaText,
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: pay.refresh,
                      child: const Text('Tải lại'),
                    ),
                  ),
                ],
                const SizedBox(height: 4),
                const Align(
                  alignment: Alignment.centerRight,
                  child: MyDebtsEntryButton(),
                ),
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

  /// Authoritative Event spending; null = not available (loading or failed).
  final int? spent;
  final bool summaryFailed;
  final VoidCallback? onRetrySummary;
  final String? imageAsset;
  final VoidCallback onTap;

  const _EventCoverCard({
    required this.trip,
    required this.spent,
    this.summaryFailed = false,
    this.onRetrySummary,
    required this.imageAsset,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final limit = trip.budgetLimit ?? 0;
    final known = spent;
    final ratio = (limit > 0 && known != null) ? (known / limit) : 0.0;
    final pct = (ratio * 100).round();
    final spentText = known == null
        ? (summaryFailed ? 'Chưa tải được' : 'Đang tải...')
        : Formatters.formatVND(known);

    final String statusLabel;
    final Color statusBg;
    final Color statusFg;
    if (known == null) {
      statusLabel = summaryFailed ? 'Chưa có số liệu' : 'Đang tải';
      statusBg = BbColors.surface;
      statusFg = BbColors.ink;
    } else if (limit > 0 && known > limit) {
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
                                    ? '$spentText / ${Formatters.formatVND(limit)}'
                                    : (known == null
                                          ? spentText
                                          : '$spentText đã chi'),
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
                  label: '${trip.name}, $statusLabel, $spentText',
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
