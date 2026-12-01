import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/formatters.dart';
import '../../../../core/design/app_typography.dart';
import '../../../../core/design/design_tokens.dart';
import '../../../../core/utils/vnd_amount.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/bb_page_width.dart';
import '../../../../domain/entities/member_payment.dart';
import '../../../../domain/entities/wallet.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../wallets/presentation/controllers/wallet_controller.dart';
import '../controllers/payment_controller.dart';
import 'debts_page.dart';

/// Pays a debt ([debt] set, debtor only), manages its receiving wallet
/// (creditor only), or sends a direct transfer to a member by email ([debt]
/// null). The confirmation card shows exactly what will be sent and stays
/// separate from the status messages.
class PaymentPage extends StatefulWidget {
  final DebtBalance? debt;
  const PaymentPage({super.key, this.debt});

  @override
  State<PaymentPage> createState() => _PaymentPageState();
}

class _PaymentPageState extends State<PaymentPage> {
  final _amount = TextEditingController();
  final _email = TextEditingController();
  int? _fromWalletId;
  int? _receivingWalletId;
  late final PaymentController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = context.read<PaymentController>();
    _ctrl.forgetPreviousOutcome();
    final d = widget.debt;
    if (d != null && !d.isSettled) {
      _amount.text = d.remainingAmount.toString();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final user = context.read<AuthController>().user;
      if (user == null) return;
      if (_ctrl.currentUserId != user.id) _ctrl.loadAll(user.id);
      if (d != null) _ctrl.loadDebtPayments(d.id);
    });
  }

  @override
  void dispose() {
    // The reviewed payment never outlives this page.
    _ctrl.invalidatePreview();
    _amount.dispose();
    _email.dispose();
    super.dispose();
  }

  static DebtBalance? _liveDebt(PaymentController ctrl, DebtBalance? d) {
    if (d == null) return null;
    for (final x in ctrl.debts) {
      if (x.id == d.id) return x;
    }
    return d;
  }

  void _changed() => _ctrl.invalidatePreview();

  List<Wallet> _wallets(BuildContext c) => c
      .read<WalletController>()
      .wallets
      .where((w) => w.id != null && w.currency == 'VND')
      .toList();

  Future<void> _review() async {
    final wallets = _wallets(context);
    final from = wallets.where((w) => w.id == _fromWalletId).toList();
    if (from.isEmpty) {
      _snack('Hãy chọn ví nguồn.');
      return;
    }
    final parsed = VndAmount.parse(_amount.text);
    if (!parsed.isValid) {
      _snack(parsed.message!);
      return;
    }
    final d = widget.debt;
    if (d != null) {
      await _ctrl.prepareDebtPayment(
        debt: d,
        fromWalletId: from.first.id!,
        fromWalletName: from.first.name,
        amount: parsed.value!,
      );
    } else {
      await _ctrl.prepareDirectTransfer(
        email: _email.text,
        fromWalletId: from.first.id!,
        fromWalletName: from.first.name,
        amount: parsed.value!,
      );
    }
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthController>().user;
    final ctrl = context.watch<PaymentController>();
    final wallets = context
        .watch<WalletController>()
        .wallets
        .where((w) => w.id != null && w.currency == 'VND')
        .toList();
    final d = widget.debt;
    // Keep the live debt (versions change after payments / route changes).
    final DebtBalance? live = _liveDebt(ctrl, d);
    final isDebtor =
        live != null && user != null && live.debtorUserId == user.id;
    final isCreditor =
        live != null && user != null && live.creditorUserId == user.id;
    final preview = ctrl.preview;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          d == null ? 'Chuyển tiền cho thành viên' : 'Thanh toán khoản nợ',
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: BbPageWidth.padding(
            context,
            const EdgeInsets.fromLTRB(16, 12, 16, 32),
          ),
          children: [
            PendingPaymentsPanel(ctrl: ctrl),
            if (ctrl.lastReceipt != null)
              AppCard(
                key: const ValueKey('payment_receipt'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Thanh toán đã được ghi nhận',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(Formatters.formatVND(ctrl.lastReceipt!.amount)),
                  ],
                ),
              ),
            if (ctrl.refreshError != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  key: const ValueKey('payment_refresh_error'),
                  children: [
                    Expanded(child: Text(ctrl.refreshError!)),
                    TextButton(
                      onPressed: ctrl.refresh,
                      child: const Text('Tải lại'),
                    ),
                  ],
                ),
              ),
            if (live != null) ...[
              const SizedBox(height: 8),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Còn nợ ${Formatters.formatVND(live.remainingAmount)}',
                      style: BbTypography.sectionTitle(size: 20),
                    ),
                    Text(
                      'Gốc ${Formatters.formatVND(live.originalAmount)} • đã trả ${live.paymentCount}/${DebtBalance.maxInstallments} lần',
                    ),
                    if (live.paymentCount == DebtBalance.maxInstallments - 1 &&
                        !live.isSettled)
                      const Text(
                        'Lần trả tiếp theo là lần cuối và phải trả hết số còn nợ.',
                        key: ValueKey('final_installment_hint'),
                      ),
                  ],
                ),
              ),
              for (final r in ctrl.historyOf(live.id))
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text('Lần ${r.installmentNumber}'),
                  subtitle: Text(Formatters.formatDate(r.createdAt)),
                  trailing: Text(Formatters.formatVND(r.amount)),
                ),
              if (ctrl.historyError != null) Text(ctrl.historyError!),
            ],
            const SizedBox(height: 12),
            if (live == null || (isDebtor && !live.isSettled)) ...[
              if (live == null)
                TextField(
                  key: const ValueKey('recipient_email'),
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email người nhận (chính xác)',
                  ),
                  onChanged: (_) => _changed(),
                ),
              TextField(
                key: const ValueKey('payment_amount'),
                controller: _amount,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Số tiền (₫)'),
                onChanged: (_) => _changed(),
              ),
              DropdownButtonFormField<int>(
                key: const ValueKey('payment_source_wallet'),
                initialValue: _fromWalletId,
                decoration: const InputDecoration(labelText: 'Ví nguồn'),
                items: [
                  for (final w in wallets)
                    DropdownMenuItem(
                      value: w.id,
                      child: Text(
                        '${w.name} • ${Formatters.formatVND(w.balance)}',
                      ),
                    ),
                ],
                onChanged: (v) {
                  setState(() => _fromWalletId = v);
                  _changed();
                },
              ),
              const SizedBox(height: 12),
              FilledButton(
                key: const ValueKey('payment_review'),
                onPressed: ctrl.isBusy ? null : _review,
                child: const Text('Xem lại thanh toán'),
              ),
              if (preview != null) ...[
                const SizedBox(height: 12),
                _PreviewCard(
                  preview: preview,
                  busy: ctrl.isBusy,
                  onConfirm: ctrl.confirmPayment,
                ),
              ],
            ],
            if (live != null && isCreditor && !live.isSettled) ...[
              const SizedBox(height: 16),
              Text(
                'Ví nhận của khoản nợ',
                style: BbTypography.sectionTitle(size: 16),
              ),
              DropdownButtonFormField<int?>(
                key: const ValueKey('receiving_wallet'),
                initialValue: _receivingWalletId,
                decoration: const InputDecoration(
                  labelText: 'Ví nhận (để trống = ví mặc định)',
                ),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('Ví mặc định'),
                  ),
                  for (final w in wallets)
                    DropdownMenuItem<int?>(value: w.id, child: Text(w.name)),
                ],
                onChanged: (v) => setState(() => _receivingWalletId = v),
              ),
              TextButton(
                key: const ValueKey('receiving_wallet_save'),
                onPressed: ctrl.isBusy
                    ? null
                    : () => ctrl.setReceivingWallet(live, _receivingWalletId),
                child: const Text('Cập nhật ví nhận'),
              ),
            ],
            if (ctrl.error != null && ctrl.pending.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(ctrl.error!, key: const ValueKey('payment_status')),
              ),
            if (ctrl.notice != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  ctrl.notice!,
                  key: const ValueKey('payment_notice'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PreviewCard extends StatelessWidget {
  final PaymentPreview preview;
  final bool busy;
  final Future<bool> Function() onConfirm;
  const _PreviewCard({
    required this.preview,
    required this.busy,
    required this.onConfirm,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('payment_preview'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: BbColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: BbColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Xác nhận thanh toán',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text('Số tiền: ${Formatters.formatVND(preview.amount)}'),
          Text('Từ ví: ${preview.fromWalletName}'),
          Text('Người nhận: ${preview.recipientName}'),
          Text('Ví nhận: ${preview.toWalletName}'),
          if (preview.debtId == null)
            const Text(
              'Chuyển trực tiếp không làm giảm khoản nợ nào.',
              style: TextStyle(fontSize: 12),
            ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              key: const ValueKey('payment_confirm'),
              onPressed: busy ? null : onConfirm,
              child: const Text('Xác nhận thanh toán'),
            ),
          ),
        ],
      ),
    );
  }
}
