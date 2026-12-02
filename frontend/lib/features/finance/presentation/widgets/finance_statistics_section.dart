import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_routes.dart';
import '../../../../core/constants/formatters.dart';
import '../../../../core/design/app_typography.dart';
import '../../../../core/design/design_tokens.dart';
import '../../../../core/widgets/data_status_line.dart';
import '../../../../core/widgets/luminous_surfaces.dart';
import '../../../../core/widgets/skeleton/skeleton.dart';
import '../../../../domain/entities/finance_statistics.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../controllers/finance_statistics_controller.dart';

/// Personal Finance statistics for one month, bound to the authoritative
/// backend values. Wording rules (D1-A):
///  * "Chi tiêu đã ghi nhận" is the GROSS recorded expense (budget basis), not
///    wallet cash flow;
///  * receivables/payables are the CURRENT outstanding snapshot;
///  * confirmed repayments are money movements, never income or expense.
/// A missing / failed read shows an explicit message, never a zero.
class FinanceStatisticsSection extends StatefulWidget {
  const FinanceStatisticsSection({super.key});

  @override
  State<FinanceStatisticsSection> createState() =>
      _FinanceStatisticsSectionState();
}

class _FinanceStatisticsSectionState extends State<FinanceStatisticsSection> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final user = context.read<AuthController>().user;
      if (user != null) {
        // Joins/skips a read attempted moments ago (layout re-mounts).
        context.read<FinanceStatisticsController>().loadIfNeeded(user.id);
      }
    });
  }

  void _retry() {
    final user = context.read<AuthController>().user;
    if (user != null) context.read<FinanceStatisticsController>().load(user.id);
  }

  void _openDebts() =>
      Navigator.of(context).pushNamed(AppRoutes.debts, arguments: {'eventId': null});

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<FinanceStatisticsController>();
    final isDark = BbSurfaceTheme.isDark(context);
    final stats = ctrl.statistics;
    final m = ctrl.month;

    final title = BbTypography.sectionTitle(
      size: 22,
      color: BbColors.primaryTextOn(isDark),
    );

    return Column(
      key: const ValueKey('finance_statistics_section'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Công nợ và hoàn trả',
          style: title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        Row(
          children: [
            IconButton(
              key: const ValueKey('stats_prev_month'),
              tooltip: 'Tháng trước',
              icon: Icon(
                Icons.chevron_left_rounded,
                color: BbColors.primaryTextOn(isDark),
              ),
              onPressed: ctrl.previousMonth,
            ),
            Expanded(
              child: Text(
                'Tháng ${m.month}/${m.year}',
                key: const ValueKey('stats_month_label'),
                textAlign: TextAlign.center,
                style: BbTypography.label(
                  size: 13,
                  color: BbColors.primaryTextOn(isDark),
                ),
              ),
            ),
            IconButton(
              key: const ValueKey('stats_next_month'),
              tooltip: 'Tháng sau',
              icon: Icon(
                Icons.chevron_right_rounded,
                color: BbColors.primaryTextOn(isDark),
              ),
              onPressed: ctrl.canGoNext ? ctrl.nextMonth : null,
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (stats == null) _placeholder(ctrl) else ..._content(ctrl, stats, isDark),
      ],
    );
  }

  Widget _placeholder(FinanceStatisticsController ctrl) {
    final loading = ctrl.state == StatisticsLoadState.loading ||
        ctrl.state == StatisticsLoadState.initial;
    // First load: card-shaped bones with the loaded layout (one wide card and
    // a 2x2 grid), never a spinner row or a zero.
    if (loading) {
      return const _StatsSkeleton(key: ValueKey('stats_loading'));
    }
    return SupportingGlassSurface(
      recipe: BbPageRecipe.finance,
      borderRadius: BbRadii.card,
      padding: const EdgeInsets.all(18),
      child: Column(
              key: const ValueKey('stats_error'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Chưa tải được số liệu công nợ',
                  style: BbTypography.label(size: 15),
                ),
                const SizedBox(height: 4),
                Text(
                  'Các số liệu này chưa được hiển thị để tránh nhầm với số 0. Hãy thử tải lại.',
                  style: BbTypography.body(size: 13.5, color: BbColors.muted),
                ),
                const SizedBox(height: 8),
                TextButton(onPressed: _retry, child: const Text('Tải lại')),
              ],
            ),
    );
  }

  List<Widget> _content(
    FinanceStatisticsController ctrl,
    FinanceStatistics s,
    bool isDark,
  ) {
    final stale = ctrl.state == StatisticsLoadState.error;
    return [
      DataStatusLine(failed: stale, onRetry: _retry),
      _StatCard(
        key: const ValueKey('stat_recorded_expenses'),
        icon: Icons.north_east_rounded,
        label: 'Chi tiêu đã ghi nhận trong tháng',
        amount: s.grossRecordedExpenses,
        caption:
            'Tổng các khoản chi bạn đã ghi nhận (${s.recordedTransactionCount} giao dịch), '
            'gồm cả khoản chi nhóm bạn đã trả. Không phải dòng tiền thực của ví.',
      ),
      const SizedBox(height: 12),
      LayoutBuilder(
        builder: (context, c) {
          final narrow = c.maxWidth < 330;
          final recv = _StatCard(
            key: const ValueKey('stat_receivables'),
            icon: Icons.call_received_rounded,
            label: 'Chờ nhận',
            amount: s.receivables,
            caption: 'Bạn đang được nợ (${s.receivableCount} khoản). Số dư hiện tại, không theo tháng.',
          );
          final pay = _StatCard(
            key: const ValueKey('stat_payables'),
            icon: Icons.call_made_rounded,
            label: 'Còn nợ',
            amount: s.payables,
            caption: 'Bạn đang nợ (${s.payableCount} khoản). Số dư hiện tại, không theo tháng.',
          );
          return narrow
              ? Column(children: [recv, const SizedBox(height: 12), pay])
              : IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: recv),
                      const SizedBox(width: 12),
                      Expanded(child: pay),
                    ],
                  ),
                );
        },
      ),
      const SizedBox(height: 12),
      LayoutBuilder(
        builder: (context, c) {
          final narrow = c.maxWidth < 330;
          final got = _StatCard(
            key: const ValueKey('stat_repayments_received'),
            icon: Icons.south_west_rounded,
            label: 'Đã nhận hoàn trả',
            amount: s.repaymentsReceived,
            caption: '${s.repaymentsReceivedCount} lần xác nhận trong tháng',
          );
          final sent = _StatCard(
            key: const ValueKey('stat_repayments_sent'),
            icon: Icons.north_east_rounded,
            label: 'Đã trả nợ',
            amount: s.repaymentsSent,
            caption: '${s.repaymentsSentCount} lần xác nhận trong tháng',
          );
          return narrow
              ? Column(children: [got, const SizedBox(height: 12), sent])
              : IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: got),
                      const SizedBox(width: 12),
                      Expanded(child: sent),
                    ],
                  ),
                );
        },
      ),
      const SizedBox(height: 6),
      Text(
        'Hoàn trả là tiền chuyển giữa các thành viên: không phải thu nhập và không phải chi tiêu mới.',
        key: const ValueKey('stat_repayment_note'),
        style: BbTypography.metadata(
          size: 12,
          color: BbColors.mutedTextOn(isDark),
        ),
      ),
      const SizedBox(height: 14),
      _PeopleList(
        key: const ValueKey('stat_owing_me'),
        title: 'Người nợ bạn',
        emptyText: 'Hiện không ai nợ bạn.',
        rows: [
          for (final p in s.owingMe) (p.label, p.receivable, p.debtCount),
        ],
        onTap: _openDebts,
      ),
      const SizedBox(height: 12),
      _PeopleList(
        key: const ValueKey('stat_i_owe'),
        title: 'Bạn nợ',
        emptyText: 'Hiện bạn không nợ ai.',
        rows: [for (final p in s.iOwe) (p.label, p.payable, p.debtCount)],
        onTap: _openDebts,
      ),
      const SizedBox(height: 8),
      Text(
        'Cập nhật lúc ${Formatters.formatTime(s.asOf.toLocal())} '
        '${Formatters.formatDate(s.asOf.toLocal())}',
        key: const ValueKey('stat_as_of'),
        style: BbTypography.metadata(
          size: 11.5,
          color: BbColors.mutedTextOn(isDark),
        ),
      ),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton.icon(
          key: const ValueKey('stat_open_debts'),
          onPressed: _openDebts,
          icon: const Icon(Icons.receipt_long_outlined, size: 18),
          label: const Text('Chi tiết khoản nợ'),
        ),
      ),
    ];
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final int amount;
  final String caption;

  const _StatCard({
    super.key,
    required this.icon,
    required this.label,
    required this.amount,
    required this.caption,
  });

  @override
  Widget build(BuildContext context) {
    return SupportingGlassSurface(
      recipe: BbPageRecipe.finance,
      borderRadius: BbRadii.card,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: BbColors.brand),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: BbTypography.metadata(
                    size: 12.5,
                    color: BbColors.mutedStrong,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              Formatters.formatVND(amount),
              style: BbTypography.secondaryAmount(
                size: 22,
                color: BbColors.brand,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            caption,
            style: BbTypography.metadata(size: 11.5, color: BbColors.muted),
          ),
        ],
      ),
    );
  }
}

class _PeopleList extends StatelessWidget {
  final String title;
  final String emptyText;
  final List<(String, int, int)> rows;
  final VoidCallback onTap;

  const _PeopleList({
    super.key,
    required this.title,
    required this.emptyText,
    required this.rows,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SupportingGlassSurface(
      recipe: BbPageRecipe.finance,
      borderRadius: BbRadii.card,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: BbTypography.label(size: 15)),
          const SizedBox(height: 6),
          if (rows.isEmpty)
            Text(
              emptyText,
              style: BbTypography.body(size: 13.5, color: BbColors.muted),
            )
          else
            for (final r in rows)
              InkWell(
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          r.$1,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: BbTypography.label(size: 14),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            Formatters.formatVND(r.$2),
                            style: BbTypography.uiAmount(size: 13.5),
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

/// Initial-load placeholder for the statistics block: the same glass card chrome
/// and rhythm as the loaded block (1 wide card, then a 2x2 grid, 12 dp gaps).
class _StatsSkeleton extends StatelessWidget {
  const _StatsSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    Widget card({required double height, bool wide = false}) =>
        SupportingGlassSurface(
          recipe: BbPageRecipe.finance,
          borderRadius: BbRadii.card,
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            height: height,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SkeletonBone.line(width: 130, height: 13),
                const SizedBox(height: 10),
                const SkeletonBone(width: 120, height: 24, radius: 8),
                const Spacer(),
                const SkeletonBone.line(height: 11),
                if (wide) ...[
                  const SizedBox(height: 6),
                  const SkeletonBone.line(width: 180, height: 11),
                ],
              ],
            ),
          ),
        );
    return SkeletonSection(
      semanticLabel: 'Đang tải số liệu công nợ',
      child: Column(
        children: [
          card(height: 112, wide: true),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: card(height: 104)),
              const SizedBox(width: 12),
              Expanded(child: card(height: 104)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: card(height: 104)),
              const SizedBox(width: 12),
              Expanded(child: card(height: 104)),
            ],
          ),
        ],
      ),
    );
  }
}
