import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/formatters.dart';
import '../../../../core/design/app_typography.dart';
import '../../../../core/design/design_tokens.dart';
import '../../../../core/widgets/amount_text.dart';
import '../../../../core/widgets/brand_header.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/luminous_surfaces.dart';
import '../../../../domain/entities/wallet.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../notifications/presentation/controllers/notification_controller.dart';
import '../../../notifications/presentation/pages/notifications_sheet.dart';
import '../controllers/wallet_controller.dart';
import '../widgets/wallet_card_stack.dart';

class WalletsPage extends StatefulWidget {
  const WalletsPage({super.key});

  @override
  State<WalletsPage> createState() => _WalletsPageState();
}

class _WalletsPageState extends State<WalletsPage> {
  int _focusedIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final user = context.read<AuthController>().user;
      if (user != null) {
        context.read<WalletController>().loadWallets(user.id);
      }
    });
  }

  Future<void> _showWalletDialog({Wallet? existing}) async {
    final user = context.read<AuthController>().user;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng đăng nhập để thêm hoặc chỉnh sửa ví.'),
        ),
      );
      return;
    }
    final ctrl = context.read<WalletController>();

    if (existing == null && ctrl.wallets.length >= kMaxWalletStackCards) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Đã đạt giới hạn tối đa $kMaxWalletStackCards thẻ trong ngăn xếp.',
          ),
        ),
      );
      return;
    }

    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final balanceCtrl = TextEditingController(
      text: existing != null ? existing.balance.toString() : '0',
    );
    final accountCtrl = TextEditingController(
      text: existing?.maskedAccount ?? '',
    );
    String walletType = existing?.walletType ?? 'E_WALLET';
    String provider = existing?.provider ?? 'MOMO';
    bool linked = existing?.linked ?? false;
    bool isDefault = existing?.defaultWallet ?? false;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: BbColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: Text(
            existing == null ? 'Thêm / Tích hợp ví' : 'Cập nhật ví',
            style: BbTypography.sectionTitle(size: 22),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Tên ví (VD: Ví MoMo, Tiền mặt)',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: walletType,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Loại ví'),
                  items: const [
                    DropdownMenuItem(value: 'CASH', child: Text('Tiền mặt')),
                    DropdownMenuItem(
                      value: 'E_WALLET',
                      child: Text(
                        'Ví điện tử (MoMo/ZaloPay/VNPay)',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    DropdownMenuItem(
                      value: 'BANK',
                      child: Text('Tài khoản ngân hàng'),
                    ),
                    DropdownMenuItem(
                      value: 'CREDIT_CARD',
                      child: Text('Thẻ tín dụng'),
                    ),
                  ],
                  onChanged: (v) =>
                      setDialogState(() => walletType = v ?? 'CASH'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: provider,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Nhà cung cấp tích hợp',
                  ),
                  items: const [
                    DropdownMenuItem(value: 'MANUAL', child: Text('Thủ công')),
                    DropdownMenuItem(value: 'MOMO', child: Text('MoMo')),
                    DropdownMenuItem(value: 'ZALOPAY', child: Text('ZaloPay')),
                    DropdownMenuItem(value: 'VNPAY', child: Text('VNPay')),
                    DropdownMenuItem(
                      value: 'TECHCOMBANK',
                      child: Text('Techcombank'),
                    ),
                    DropdownMenuItem(
                      value: 'VIETCOMBANK',
                      child: Text('Vietcombank'),
                    ),
                    DropdownMenuItem(value: 'MBBANK', child: Text('MB Bank')),
                  ],
                  onChanged: (v) =>
                      setDialogState(() => provider = v ?? 'MANUAL'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: balanceCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Số dư hiện tại (₫)',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: accountCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Số tài khoản / SĐT (tùy chọn)',
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Bật liên kết đồng bộ'),
                  value: linked,
                  onChanged: (v) => setDialogState(() => linked = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Đặt làm ví mặc định'),
                  value: isDefault,
                  onChanged: (v) => setDialogState(() => isDefault = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !mounted) return;
    final parsedBalance =
        int.tryParse(balanceCtrl.text.replaceAll(RegExp(r'[^0-9-]'), '')) ?? 0;
    final wallet = Wallet(
      id: existing?.id,
      userId: user.id,
      name: nameCtrl.text.trim().isEmpty ? 'Ví mới' : nameCtrl.text.trim(),
      walletType: walletType,
      provider: provider,
      balance: parsedBalance,
      linked: linked,
      maskedAccount: accountCtrl.text.trim().isEmpty
          ? null
          : accountCtrl.text.trim(),
      defaultWallet: isDefault,
    );
    if (existing == null) {
      await ctrl.createWallet(wallet);
    } else {
      await ctrl.updateWallet(wallet);
    }
  }

  Future<void> _showTransferDialog(List<Wallet> wallets) async {
    if (wallets.length < 2) return;
    final user = context.read<AuthController>().user;
    if (user == null) return;

    int fromId = wallets.first.id!;
    int toId = wallets[1].id!;
    final amountCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: BbColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: Text(
            'Chuyển tiền giữa các ví',
            style: BbTypography.sectionTitle(size: 22),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                initialValue: fromId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Từ ví'),
                items: wallets
                    .map(
                      (w) => DropdownMenuItem(
                        value: w.id,
                        child: Text(
                          '${w.name} (${Formatters.formatVND(w.balance)})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setDialogState(() => fromId = v ?? fromId),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: toId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Đến ví'),
                items: wallets
                    .map(
                      (w) => DropdownMenuItem(
                        value: w.id,
                        child: Text(
                          '${w.name} (${Formatters.formatVND(w.balance)})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setDialogState(() => toId = v ?? toId),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: amountCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Số tiền chuyển (₫)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Chuyển'),
            ),
          ],
        ),
      ),
    );

    if (ok != true || !mounted) return;
    final amount =
        int.tryParse(amountCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
    if (amount <= 0 || fromId == toId) return;
    await context.read<WalletController>().transfer(
      userId: user.id,
      fromWalletId: fromId,
      toWalletId: toId,
      amount: amount,
    );
  }

  @override
  Widget build(BuildContext context) {
    final walletCtrl = context.watch<WalletController>();
    final notifCtrl = context.watch<NotificationController>();
    final user = context.read<AuthController>().user;

    final stackWallets = walletCtrl.wallets
        .take(kMaxWalletStackCards)
        .toList(growable: false);
    final safeFocus = stackWallets.isEmpty
        ? 0
        : math.min(_focusedIndex, stackWallets.length - 1);
    final focusedWallet = stackWallets.isNotEmpty
        ? stackWallets[safeFocus]
        : null;

    final metrics = BbLayoutMetrics.fromWidth(MediaQuery.sizeOf(context).width);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BbCanvasShell(
        child: SafeArea(
          child: RefreshIndicator(
            color: BbColors.forest,
            onRefresh: () async {
              if (user != null) await walletCtrl.loadWallets(user.id);
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                metrics.gutter,
                12,
                metrics.gutter,
                32,
              ),
              children: [
                EditorialHeaderBlock(
                  headline: 'Ví & Thẻ',
                  subtitle:
                      'Kéo dọc hoặc chạm vào thẻ để đưa lên vị trí chính.',
                  userName: user?.name,
                  unreadCount: notifCtrl.unreadCount,
                  onBack: () => Navigator.of(context).pop(),
                  onNotificationsTap: () => NotificationsSheet.show(context),
                ),
                const SizedBox(height: 14),

                // Total balance summary luminous card (aqua-mint base + lavender accent)
                LuminousSignatureCard(
                  ambientAccent: BbAmbientAccent.lavender,
                  padding: const EdgeInsets.fromLTRB(18, 17, 18, 17),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Tổng tài sản các ví',
                              style: BbTypography.metadata(
                                size: 12.5,
                                color: BbColors.mutedStrong,
                                weight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 4),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: AmountText(
                                amount: walletCtrl.totalBalance,
                                style: BbTypography.heroAmount(
                                  size: 30,
                                  color: BbColors.brand,
                                ),
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              '${stackWallets.length}/$kMaxWalletStackCards thẻ trong ngăn xếp',
                              style: BbTypography.metadata(
                                size: 11.5,
                                color: BbColors.mutedStrong,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Semantics(
                        button: true,
                        label: 'Thêm ví mới',
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: BbShadows.ui,
                          ),
                          child: Material(
                            color: BbColors.emeraldActive,
                            shape: const CircleBorder(),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () => _showWalletDialog(),
                              child: const SizedBox(
                                width: 44,
                                height: 44,
                                child: Icon(
                                  Icons.add_rounded,
                                  color: BbColors.white,
                                  size: 24,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                if (walletCtrl.isLoading && stackWallets.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(
                      child: CircularProgressIndicator(color: BbColors.forest),
                    ),
                  )
                else if (stackWallets.isEmpty)
                  SupportingGlassSurface(
                    child: EmptyState(
                      icon: Icons.account_balance_wallet_outlined,
                      title: 'Chưa có ví nào',
                      subtitle: 'Thêm ví tiền mặt, ví điện tử hoặc thẻ ngân hàng để bắt đầu.',
                      actionLabel: 'Thêm thẻ đầu tiên',
                      onAction: () => _showWalletDialog(),
                    ),
                  )
                else ...[
                  // Interactive Apple-Wallet-style stacked cards
                  WalletCardStack(
                    wallets: stackWallets,
                    focusedIndex: safeFocus,
                    onFocusedIndexChanged: (idx) {
                      if (mounted) {
                        setState(() => _focusedIndex = idx);
                      }
                    },
                    onFocusedCardTap: (w) => _showWalletDialog(existing: w),
                  ),
                  const SizedBox(height: 10),

                  // Focused Card Contextual Actions
                  if (focusedWallet != null)
                    SupportingGlassSurface(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Đang chọn: ${focusedWallet.name}',
                                  style: BbTypography.label(size: 14),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Text(
                                '${safeFocus + 1}/${stackWallets.length}',
                                style: BbTypography.metadata(size: 12),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (focusedWallet.linked &&
                                  focusedWallet.id != null &&
                                  user != null)
                                OutlinedButton.icon(
                                  onPressed: () => walletCtrl.syncWallet(
                                    user.id,
                                    focusedWallet.id!,
                                  ),
                                  icon: const Icon(
                                    Icons.sync_rounded,
                                    size: 17,
                                  ),
                                  label: const Text('Đồng bộ'),
                                ),
                              OutlinedButton.icon(
                                onPressed: () =>
                                    _showWalletDialog(existing: focusedWallet),
                                icon: const Icon(Icons.edit_outlined, size: 17),
                                label: const Text('Chỉnh sửa'),
                              ),
                              if (stackWallets.length >= 2)
                                OutlinedButton.icon(
                                  onPressed: () =>
                                      _showTransferDialog(stackWallets),
                                  icon: const Icon(
                                    Icons.swap_horiz_rounded,
                                    size: 17,
                                  ),
                                  label: const Text('Chuyển tiền'),
                                ),
                              if (focusedWallet.id != null && user != null)
                                OutlinedButton.icon(
                                  onPressed: () => walletCtrl.deleteWallet(
                                    user.id,
                                    focusedWallet.id!,
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: BbColors.terracottaText,
                                  ),
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 17,
                                  ),
                                  label: const Text('Xóa'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
