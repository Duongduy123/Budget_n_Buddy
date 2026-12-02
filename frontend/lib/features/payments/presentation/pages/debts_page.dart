import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_routes.dart';
import '../../../../core/constants/formatters.dart';
import '../../../../core/design/app_typography.dart';
import '../../../../core/design/design_tokens.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/bb_page_width.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../domain/entities/member_payment.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../groups/presentation/controllers/group_budget_controller.dart';
import '../../../trips/presentation/controllers/trip_controller.dart';
import '../../../../core/widgets/skeleton/skeleton.dart';
import '../controllers/payment_controller.dart';
import 'payment_page.dart';

/// Opens the debts page (all of the actor's debts, or only those of [eventId]
/// or of the canonical group [groupBudgetId]).
/// The page works for a former member too: it only uses the actor's own
/// debts/receipts, never a cached membership.
class MyDebtsEntryButton extends StatelessWidget {
  final int? eventId;
  final int? groupBudgetId;
  final String label;
  const MyDebtsEntryButton({
    super.key,
    this.eventId,
    this.groupBudgetId,
    this.label = 'Khoản nợ của tôi',
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      key: const ValueKey('my_debts_entry'),
      onPressed: () =>
          Navigator.of(context).pushNamed(
            AppRoutes.debts,
            arguments: {'eventId': eventId, 'groupBudgetId': groupBudgetId},
          ),
      icon: const Icon(Icons.receipt_long_outlined),
      label: Text(label),
    );
  }
}

class DebtsPage extends StatefulWidget {
  final int? eventId;

  /// Canonical group scope (standalone groups have no Event id).
  final int? groupBudgetId;
  const DebtsPage({super.key, this.eventId, this.groupBudgetId});

  @override
  State<DebtsPage> createState() => _DebtsPageState();
}

class _DebtsPageState extends State<DebtsPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final user = context.read<AuthController>().user;
      if (user != null) context.read<PaymentController>().loadAll(user.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthController>().user;
    final ctrl = context.watch<PaymentController>();
    final trips = context.watch<TripController>();
    // Optional: the debts screen works without the group list (the name falls
    // back to a generic label).
    final groups = context.watch<GroupBudgetController?>();
    if (user == null) {
      return const Scaffold(
        body: SafeArea(
          child: Center(child: Text('Vui lòng đăng nhập để xem công nợ.')),
        ),
      );
    }
    final all = ctrl.debts
        .where(
          (d) =>
              (widget.eventId == null || d.eventId == widget.eventId) &&
              (widget.groupBudgetId == null ||
                  d.groupBudgetId == widget.groupBudgetId),
        )
        .toList();
    final pay = all
        .where((d) => d.debtorUserId == user.id && !d.isSettled)
        .toList();
    final collect = all
        .where((d) => d.creditorUserId == user.id && !d.isSettled)
        .toList();
    final settled = all.where((d) => d.isSettled).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.groupBudgetId != null
              ? 'Công nợ nhóm'
              : widget.eventId == null
              ? 'Khoản nợ của tôi'
              : 'Công nợ sự kiện',
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: ctrl.refresh,
          child: ListView(
            padding: BbPageWidth.padding(
              context,
              const EdgeInsets.fromLTRB(16, 12, 16, 32),
            ),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              PendingPaymentsPanel(ctrl: ctrl),
              if (ctrl.refreshError != null)
                _Banner(
                  key: const ValueKey('payment_refresh_error'),
                  text: ctrl.refreshError!,
                  actionLabel: 'Tải lại',
                  onAction: ctrl.refresh,
                ),
              if (ctrl.lastReceipt != null) _ReceiptCard(ctrl.lastReceipt!),
              if (ctrl.debtsError != null)
                _Banner(
                  key: const ValueKey('debts_error'),
                  text: ctrl.debtsError!,
                  actionLabel: 'Thử lại',
                  onAction: ctrl.refresh,
                ),
              if (ctrl.isLoadingDebts && !ctrl.debtsLoaded)
                const SkeletonRows(
                  count: 3,
                  semanticLabel: 'Đang tải khoản nợ',
                )
              else if (ctrl.debtsLoaded && all.isEmpty)
                const EmptyState(
                  icon: Icons.verified_outlined,
                  title: 'Chưa có khoản nợ nào',
                  subtitle: 'Các khoản chia chi tiêu trong nhóm hoặc sự kiện sẽ xuất hiện ở đây.',
                ),
              if (pay.isNotEmpty) ...[
                _title('Tôi cần trả'),
                for (final d in pay)
                  _DebtTile(
                    debt: d,
                    mine: true,
                    eventName: _eventName(trips, groups, d),
                  ),
              ],
              if (collect.isNotEmpty) ...[
                _title('Tôi được nhận'),
                for (final d in collect)
                  _DebtTile(
                    debt: d,
                    mine: false,
                    eventName: _eventName(trips, groups, d),
                  ),
              ],
              if (settled.isNotEmpty) ...[
                _title('Đã tất toán'),
                for (final d in settled)
                  _DebtTile(
                    debt: d,
                    mine: d.debtorUserId == user.id,
                    eventName: _eventName(trips, groups, d),
                  ),
              ],
              const SizedBox(height: 18),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  key: const ValueKey('direct_transfer_entry'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const PaymentPage()),
                  ),
                  icon: const Icon(Icons.send_outlined),
                  label: const Text('Chuyển tiền cho thành viên'),
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'Chuyển tiền trực tiếp không làm giảm khoản nợ nào.',
                  style: TextStyle(fontSize: 12),
                ),
              ),
              _title('Biên nhận gần đây (tối đa 100)'),
              if (ctrl.receiptsError != null)
                _Banner(
                  text: ctrl.receiptsError!,
                  actionLabel: 'Thử lại',
                  onAction: ctrl.refresh,
                ),
              if (ctrl.receiptsLoaded && ctrl.receipts.isEmpty)
                const Text('Chưa có biên nhận.'),
              for (final r in ctrl.receipts) _ReceiptRow(r, user.id),
            ],
          ),
        ),
      ),
    );
  }

  static String _eventName(
    TripController trips,
    GroupBudgetController? groups,
    DebtBalance d,
  ) {
    final id = d.eventId;
    if (id == null) {
      // Standalone group debt: the canonical group id names it.
      return groups?.findById(d.groupBudgetId)?.name ?? 'Nhóm chi tiêu';
    }
    final trip = trips.findById(id);
    return trip?.name ?? 'Sự kiện';
  }

  Widget _title(String t) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 8),
    child: Text(t, style: BbTypography.sectionTitle(size: 18)),
  );
}

class _DebtTile extends StatelessWidget {
  final DebtBalance debt;
  final bool mine; // actor is the debtor
  final String eventName;
  const _DebtTile({
    required this.debt,
    required this.mine,
    required this.eventName,
  });

  @override
  Widget build(BuildContext context) {
    final status = switch (debt.status) {
      'SETTLED' => 'Đã tất toán',
      'PARTIALLY_SETTLED' => 'Đã trả một phần',
      _ => 'Chưa trả',
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => PaymentPage(debt: debt))),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    eventName,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$status • đã trả ${debt.paymentCount}/${DebtBalance.maxInstallments} lần',
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  Formatters.formatVND(debt.remainingAmount),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  debt.isSettled
                      ? 'Gốc ${Formatters.formatVND(debt.originalAmount)}'
                      : (mine ? 'còn nợ' : 'còn được nhận'),
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ReceiptRow extends StatelessWidget {
  final PaymentReceipt r;
  final int me;
  const _ReceiptRow(this.r, this.me);

  @override
  Widget build(BuildContext context) {
    final sent = r.senderUserId == me;
    final kind = r.isDebtPayment
        ? 'Trả nợ lần ${r.installmentNumber}'
        : 'Chuyển tiền';
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(sent ? Icons.north_east_rounded : Icons.south_west_rounded),
      title: Text('${sent ? 'Đã gửi' : 'Đã nhận'} • $kind'),
      subtitle: Text(Formatters.formatDate(r.createdAt)),
      trailing: Text(Formatters.formatVND(r.amount)),
    );
  }
}

class _ReceiptCard extends StatelessWidget {
  final PaymentReceipt r;
  const _ReceiptCard(this.r);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        key: const ValueKey('payment_receipt'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Thanh toán đã được ghi nhận',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              '${Formatters.formatVND(r.amount)}'
              '${r.isDebtPayment ? ' • lần trả ${r.installmentNumber}/${DebtBalance.maxInstallments}' : ' • chuyển trực tiếp'}',
            ),
          ],
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  final String text;
  final String actionLabel;
  final VoidCallback onAction;
  const _Banner({
    super.key,
    required this.text,
    required this.actionLabel,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: BbColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: BbColors.terracotta.withValues(alpha: 0.6)),
      ),
      child: Row(
        children: [
          Expanded(child: Text(text)),
          TextButton(onPressed: onAction, child: Text(actionLabel)),
        ],
      ),
    );
  }
}

/// Unresolved / conflicting / confirmed-but-not-cleaned payments of the
/// account, with explicit recovery actions. Internal keys are never shown.
class PendingPaymentsPanel extends StatelessWidget {
  final PaymentController ctrl;
  const PendingPaymentsPanel({super.key, required this.ctrl});

  @override
  Widget build(BuildContext context) {
    if (ctrl.pending.isEmpty && !ctrl.storageUnreadable) {
      return const SizedBox.shrink();
    }
    return Column(
      key: const ValueKey('pending_payments_panel'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (ctrl.storageUnreadable)
          Container(
            key: const ValueKey('payment_storage_unreadable'),
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: _box(),
            child: const Text(
              'Không đọc được dữ liệu thanh toán đã lưu. Để tránh thanh toán trùng, ứng dụng chưa cho tạo thanh toán mới và không ghi đè dữ liệu đó. Hãy liên hệ hỗ trợ.',
            ),
          ),
        for (final op in ctrl.pending)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: _box(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(switch (op.state) {
                  PaymentOpState.unresolved => 'Khoản thanh toán chưa xác định',
                  PaymentOpState.conflict => 'Yêu cầu thanh toán bị trùng khóa',
                  PaymentOpState.confirmed => 'Thanh toán đã thành công',
                }, style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(
                  '${Formatters.formatVND(op.amount)} từ ${op.fromWalletName} '
                  'đến ${op.recipientName} (${op.toWalletName}).'
                  '${op.state == PaymentOpState.unresolved ? ' Chưa biết khoản này đã được ghi nhận hay chưa. Xác nhận lại sẽ gửi đúng yêu cầu cũ, không trả thêm lần mới.' : ''}'
                  '${op.state == PaymentOpState.confirmed ? ' Chỉ còn dọn bản ghi trên thiết bị.' : ''}'
                  '${op.state == PaymentOpState.conflict ? ' Số dư không chứng minh khoản này đã hay chưa được thực hiện.' : ''}',
                ),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  children: [
                    if (op.state == PaymentOpState.unresolved) ...[
                      TextButton(
                        onPressed: ctrl.isBusy
                            ? null
                            : () => ctrl.lookupPayment(op.key),
                        child: const Text('Kiểm tra biên nhận'),
                      ),
                      FilledButton(
                        onPressed: ctrl.isBusy
                            ? null
                            : () => ctrl.recoverPayment(op.key),
                        child: const Text('Xác nhận lại'),
                      ),
                    ],
                    if (op.state == PaymentOpState.conflict)
                      TextButton(
                        onPressed: () => ctrl.acknowledgeConflict(op.key),
                        child: const Text('Gỡ cảnh báo'),
                      ),
                    if (op.state == PaymentOpState.confirmed)
                      FilledButton(
                        onPressed: () => ctrl.retryCleanup(op.key),
                        child: const Text('Dọn bản ghi'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        if (ctrl.error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              ctrl.error!,
              key: const ValueKey('payment_status'),
              style: const TextStyle(fontSize: 12),
            ),
          ),
      ],
    );
  }

  BoxDecoration _box() => BoxDecoration(
    color: BbColors.surface,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(color: BbColors.terracotta.withValues(alpha: 0.6)),
  );
}
