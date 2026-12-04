import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/formatters.dart';
import '../../../../core/design/app_typography.dart';
import '../../../../core/design/design_tokens.dart';
import '../../../../core/utils/vnd_amount.dart';
import '../../../../core/widgets/brand_header.dart';
import '../../../../core/widgets/budget_progress_bar.dart';
import '../../../../core/widgets/luminous_surfaces.dart';
import '../../../../domain/entities/member_payment.dart';
import '../../../../domain/entities/wallet.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../notifications/presentation/controllers/notification_controller.dart';
import '../../../notifications/presentation/pages/notifications_sheet.dart';
import '../../../wallets/presentation/controllers/wallet_controller.dart';
import '../controllers/payment_controller.dart';
import 'debts_page.dart';

/// Pays a debt ([debt] set, debtor only), manages its receiving wallet
/// (creditor only), or sends a direct transfer to a member by email ([debt]
/// null). The confirmation card shows exactly what will be sent and stays
/// separate from the status messages.
///
/// Presentation follows the app page system (finance canvas, editorial header,
/// glass sections). Payment logic, keys and the preview/confirm flow are unchanged.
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

  void _setAmount(int value) {
    _amount.text = value.toString();
    _changed();
    setState(() {});
  }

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
    final notif = context.watch<NotificationController?>();
    final isDark = BbSurfaceTheme.isDark(context);
    final ink = BbColors.primaryTextOn(isDark);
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
    final history = live == null ? const <PaymentReceipt>[] : ctrl.historyOf(live.id);

    Widget sectionTitle(String t) => Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 10),
      child: Text(t, style: BbTypography.sectionTitle(size: 18, color: ink)),
    );

    Widget help(String t) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(t, style: BbTypography.body(size: 12, color: BbColors.muted)),
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BbCanvasShell(
        recipe: BbPageRecipe.finance,
        child: SafeArea(
          child: ListView(
            // The canvas shell confines the page to the app column: plain gutter only.
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              EditorialHeaderBlock(
                headline: d == null ? 'Chuyển tiền cho thành viên' : 'Thanh toán khoản nợ',
                subtitle: d == null
                    ? 'Gửi tiền từ ví của bạn tới ví của một thành viên.'
                    : (isCreditor
                          ? 'Người khác đang nợ bạn khoản này.'
                          : 'Trả khoản nợ từ ví của bạn tới ví nhận của người cho bạn mượn.'),
                userName: user?.name,
                unreadCount: notif?.unreadCount ?? 0,
                showActions: notif != null,
                onBack: () => Navigator.of(context).maybePop(),
                onNotificationsTap: () => NotificationsSheet.show(context),
              ),
              const SizedBox(height: 14),
              PendingPaymentsPanel(ctrl: ctrl),
              if (ctrl.lastReceipt != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: SupportingGlassSurface(
                    key: const ValueKey('payment_receipt'),
                    recipe: BbPageRecipe.finance,
                    borderRadius: 16,
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        const Icon(Icons.check_circle_rounded, color: BbColors.forest),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Thanh toán đã được ghi nhận',
                            style: BbTypography.label(size: 14, color: ink),
                          ),
                        ),
                        Text(
                          Formatters.formatVND(ctrl.lastReceipt!.amount),
                          style: BbTypography.label(size: 14, color: BbColors.forest),
                        ),
                      ],
                    ),
                  ),
                ),
              if (ctrl.refreshError != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    key: const ValueKey('payment_refresh_error'),
                    children: [
                      Expanded(
                        child: Text(
                          ctrl.refreshError!,
                          style: BbTypography.body(size: 13, color: BbColors.negative),
                        ),
                      ),
                      TextButton(onPressed: ctrl.refresh, child: const Text('Tải lại')),
                    ],
                  ),
                ),
              if (live != null) ...[
                _DebtSummaryCard(debt: live, iOwe: isDebtor),
                sectionTitle('Lịch sử trả nợ'),
                SupportingGlassSurface(
                  recipe: BbPageRecipe.finance,
                  borderRadius: 16,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  child: history.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            ctrl.historyError ?? 'Chưa có lần trả nào.',
                            style: BbTypography.body(size: 13, color: BbColors.muted),
                          ),
                        )
                      : Column(
                          children: [
                            for (final r in history)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Lần ${r.installmentNumber} · ${Formatters.formatDate(r.createdAt)}',
                                        style: BbTypography.body(size: 13, color: ink),
                                      ),
                                    ),
                                    Text(
                                      Formatters.formatVND(r.amount),
                                      style: BbTypography.label(size: 13.5, color: ink),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                ),
              ],
              if (live == null || (isDebtor && !live.isSettled)) ...[
                sectionTitle(live == null ? 'Thông tin chuyển tiền' : 'Trả nợ'),
                SupportingGlassSurface(
                  recipe: BbPageRecipe.finance,
                  borderRadius: 16,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (live == null) ...[
                        TextField(
                          key: const ValueKey('recipient_email'),
                          controller: _email,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'Email người nhận (chính xác)',
                            prefixIcon: Icon(Icons.alternate_email_rounded),
                          ),
                          onChanged: (_) => _changed(),
                        ),
                        const SizedBox(height: 10),
                      ],
                      TextField(
                        key: const ValueKey('payment_amount'),
                        controller: _amount,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Số tiền (₫)',
                          prefixIcon: Icon(Icons.payments_outlined),
                        ),
                        onChanged: (_) => _changed(),
                      ),
                      if (live != null) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            ActionChip(
                              key: const ValueKey('payment_amount_full'),
                              label: Text('Trả hết ${Formatters.formatVND(live.remainingAmount)}'),
                              onPressed: () => _setAmount(live.remainingAmount),
                            ),
                            if (live.paymentCount < DebtBalance.maxInstallments - 1 &&
                                live.remainingAmount >= 2)
                              ActionChip(
                                key: const ValueKey('payment_amount_half'),
                                label: const Text('Trả một nửa'),
                                onPressed: () => _setAmount(live.remainingAmount ~/ 2),
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 10),
                      DropdownButtonFormField<int>(
                        key: const ValueKey('payment_source_wallet'),
                        initialValue: _fromWalletId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Ví nguồn',
                          prefixIcon: Icon(Icons.account_balance_wallet_outlined),
                        ),
                        items: [
                          for (final w in wallets)
                            DropdownMenuItem(
                              value: w.id,
                              child: Text(
                                '${w.name} · ${Formatters.formatVND(w.balance)}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (v) {
                          setState(() => _fromWalletId = v);
                          _changed();
                        },
                      ),
                      if (wallets.isEmpty)
                        help('Bạn chưa có ví VND nào. Hãy tạo ví ở trang Ví trước khi thanh toán.'),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        key: const ValueKey('payment_review'),
                        style: FilledButton.styleFrom(
                          backgroundColor: BbColors.forest,
                          minimumSize: const Size.fromHeight(46),
                        ),
                        onPressed: ctrl.isBusy ? null : _review,
                        icon: const Icon(Icons.visibility_outlined, size: 18),
                        label: const Text('Xem lại thanh toán'),
                      ),
                      help(
                        live == null
                            ? 'Chuyển tiền trực tiếp không làm giảm khoản nợ nào.'
                            : 'Bạn sẽ thấy lại đầy đủ số tiền, ví nguồn và ví nhận trước khi xác nhận. '
                                  'Mỗi khoản nợ được trả tối đa ${DebtBalance.maxInstallments} lần.',
                      ),
                    ],
                  ),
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
                sectionTitle('Ví nhận của khoản nợ'),
                SupportingGlassSurface(
                  recipe: BbPageRecipe.finance,
                  borderRadius: 16,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<int?>(
                        key: const ValueKey('receiving_wallet'),
                        initialValue: _receivingWalletId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Ví nhận (để trống = ví mặc định)',
                          prefixIcon: Icon(Icons.account_balance_wallet_outlined),
                        ),
                        items: [
                          const DropdownMenuItem<int?>(value: null, child: Text('Ví mặc định')),
                          for (final w in wallets)
                            DropdownMenuItem<int?>(value: w.id, child: Text(w.name)),
                        ],
                        onChanged: (v) => setState(() => _receivingWalletId = v),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton(
                        key: const ValueKey('receiving_wallet_save'),
                        onPressed: ctrl.isBusy
                            ? null
                            : () => ctrl.setReceivingWallet(live, _receivingWalletId),
                        child: const Text('Cập nhật ví nhận'),
                      ),
                      help('Người nợ sẽ chuyển tiền vào ví này khi trả nợ.'),
                    ],
                  ),
                ),
              ],
              if (live != null && live.isSettled)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(
                    'Khoản nợ này đã được tất toán.',
                    style: BbTypography.label(size: 14, color: BbColors.forest),
                  ),
                ),
              if (ctrl.error != null && ctrl.pending.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    ctrl.error!,
                    key: const ValueKey('payment_status'),
                    style: BbTypography.body(size: 13, color: BbColors.negative),
                  ),
                ),
              if (ctrl.notice != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    ctrl.notice!,
                    key: const ValueKey('payment_notice'),
                    style: BbTypography.body(size: 13, color: ink),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Outstanding / original amount, progress and the installment rule, stated plainly.
class _DebtSummaryCard extends StatelessWidget {
  final DebtBalance debt;
  final bool iOwe;
  const _DebtSummaryCard({required this.debt, required this.iOwe});

  @override
  Widget build(BuildContext context) {
    final isDark = BbSurfaceTheme.isDark(context);
    final ink = BbColors.primaryTextOn(isDark);
    final done = debt.originalAmount - debt.remainingAmount;
    final ratio = debt.originalAmount <= 0 ? 0.0 : done / debt.originalAmount;
    final lastInstallment =
        debt.paymentCount == DebtBalance.maxInstallments - 1 && !debt.isSettled;
    return LuminousSignatureCard(
      key: const ValueKey('payment_debt_summary'),
      recipe: BbPageRecipe.finance,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            debt.isSettled ? 'Đã tất toán' : (iOwe ? 'Bạn còn nợ' : 'Còn được nhận'),
            style: BbTypography.metadata(size: 12.5, color: BbColors.mutedStrong),
          ),
          const SizedBox(height: 4),
          Text(
            'Còn nợ ${Formatters.formatVND(debt.remainingAmount)}',
            style: BbTypography.sectionTitle(size: 22, color: ink),
          ),
          const SizedBox(height: 10),
          BudgetProgressBar(percent: ratio),
          const SizedBox(height: 8),
          Text(
            'Gốc ${Formatters.formatVND(debt.originalAmount)} · đã xong ${Formatters.formatVND(done)} · '
            'đã trả ${debt.paymentCount}/${DebtBalance.maxInstallments} lần',
            style: BbTypography.body(size: 12, color: BbColors.muted),
          ),
          if (lastInstallment) ...[
            const SizedBox(height: 8),
            Text(
              'Lần trả tiếp theo là lần cuối và phải trả hết số còn nợ.',
              key: const ValueKey('final_installment_hint'),
              style: BbTypography.label(size: 12.5, color: BbColors.negative),
            ),
          ],
        ],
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
    final isDark = BbSurfaceTheme.isDark(context);
    final ink = BbColors.primaryTextOn(isDark);
    Widget line(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: 92,
            child: Text(label, style: BbTypography.body(size: 12.5, color: BbColors.muted)),
          ),
          Expanded(child: Text(value, style: BbTypography.label(size: 13.5, color: ink))),
        ],
      ),
    );
    return SupportingGlassSurface(
      key: const ValueKey('payment_preview'),
      recipe: BbPageRecipe.finance,
      borderRadius: 16,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Xác nhận thanh toán', style: BbTypography.sectionTitle(size: 17, color: ink)),
          const SizedBox(height: 8),
          line('Số tiền', Formatters.formatVND(preview.amount)),
          line('Từ ví', preview.fromWalletName),
          line('Người nhận', preview.recipientName),
          line('Ví nhận', preview.toWalletName),
          if (preview.debtId == null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Chuyển trực tiếp không làm giảm khoản nợ nào.',
                style: BbTypography.body(size: 12, color: BbColors.muted),
              ),
            ),
          const SizedBox(height: 12),
          FilledButton(
            key: const ValueKey('payment_confirm'),
            style: FilledButton.styleFrom(
              backgroundColor: BbColors.forest,
              minimumSize: const Size.fromHeight(46),
            ),
            onPressed: busy ? null : onConfirm,
            child: const Text('Xác nhận thanh toán'),
          ),
        ],
      ),
    );
  }
}
