import '../../../../core/utils/vnd_amount.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/formatters.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../domain/entities/wallet.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../controllers/wallet_controller.dart';
import '../../../payments/payment_page.dart';

class WalletsPage extends StatefulWidget {
  const WalletsPage({super.key});

  @override
  State<WalletsPage> createState() => _WalletsPageState();
}

class _WalletsPageState extends State<WalletsPage> {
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

  IconData _walletIcon(String type) {
    switch (type) {
      case 'BANK':
        return Icons.account_balance_rounded;
      case 'E_WALLET':
        return Icons.account_balance_wallet_rounded;
      case 'CREDIT_CARD':
        return Icons.credit_card_rounded;
      default:
        return Icons.payments_rounded;
    }
  }

  String _walletTypeLabel(String type) {
    switch (type) {
      case 'BANK':
        return 'Ngân hàng';
      case 'E_WALLET':
        return 'Ví điện tử';
      case 'CREDIT_CARD':
        return 'Thẻ tín dụng';
      default:
        return 'Tiền mặt';
    }
  }

  Future<void> _showWalletDialog({Wallet? existing}) async {
    final user = context.read<AuthController>().user;
    if (user == null) return;

    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final balanceCtrl = TextEditingController(
      text: existing != null ? existing.balance.toString() : '0',
    );
    final accountCtrl = TextEditingController(
      text: existing?.maskedAccount ?? '',
    );
    String walletType = existing?.walletType ?? 'E_WALLET';
    String provider = existing?.provider ?? 'MOMO';
    const bool linked = false;
    bool isDefault = existing?.defaultWallet ?? false;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Thêm / Tích hợp ví' : 'Cập nhật ví'),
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
                  decoration: const InputDecoration(labelText: 'Loại ví'),
                  items: const [
                    DropdownMenuItem(value: 'CASH', child: Text('Tiền mặt')),
                    DropdownMenuItem(
                      value: 'E_WALLET',
                      child: Text('Ví điện tử (MoMo/ZaloPay/VNPay)'),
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
                  enabled: existing == null,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Số dư hiện tại (VND)',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: accountCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Số tài khoản / SĐT liên kết (tùy chọn)',
                  ),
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
    final ctrl = context.read<WalletController>();
    final parsedBalance = tryParseVnd(balanceCtrl.text);
    if (parsedBalance == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Invalid VND amount')));
      return;
    }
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
          title: const Text('Chuyển tiền giữa các ví'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                initialValue: fromId,
                decoration: const InputDecoration(labelText: 'Từ ví'),
                items: wallets
                    .map(
                      (w) => DropdownMenuItem(
                        value: w.id,
                        child: Text(
                          '${w.name} (${(w.currency == 'VND' ? Formatters.formatVND(w.balance) : '${w.balance} ${w.currency}')})',
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setDialogState(() => fromId = v ?? fromId),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: toId,
                decoration: const InputDecoration(labelText: 'Đến ví'),
                items: wallets
                    .map(
                      (w) => DropdownMenuItem(
                        value: w.id,
                        child: Text(
                          '${w.name} (${(w.currency == 'VND' ? Formatters.formatVND(w.balance) : '${w.balance} ${w.currency}')})',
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
                  labelText: 'Số tiền chuyển (VND)',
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
    final amount = tryParseVnd(amountCtrl.text) ?? 0;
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
    final user = context.read<AuthController>().user;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Ví & Tích hợp ví'),
        actions: [
          IconButton(
            icon: const Icon(Icons.send),
            tooltip: 'Member transfer',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const PaymentPage()),
            ),
          ),
          if (walletCtrl.wallets.length >= 2)
            IconButton(
              icon: const Icon(Icons.swap_horiz_rounded),
              tooltip: 'Chuyển tiền giữa các ví',
              onPressed: () => _showTransferDialog(walletCtrl.wallets),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showWalletDialog(),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Thêm ví'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          if (user != null) await walletCtrl.loadWallets(user.id);
        },
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            AppCard(
              color: AppColors.primary,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Tổng tài sản các ví',
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    Formatters.formatVND(walletCtrl.totalBalance),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${walletCtrl.wallets.length} ví đang quản lý',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            if (walletCtrl.isLoading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (walletCtrl.wallets.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text('Chưa có ví nào. Nhấn "Thêm ví" để bắt đầu!'),
                ),
              )
            else
              ...walletCtrl.wallets.map(
                (w) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: AppCard(
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.primaryLight,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            _walletIcon(w.walletType),
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    w.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15,
                                    ),
                                  ),
                                  if (w.defaultWallet) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.primaryLight,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: const Text(
                                        'Mặc định',
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: AppColors.primaryDark,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${_walletTypeLabel(w.walletType)}${w.provider != null ? ' • ${w.provider}' : ''}${w.maskedAccount != null ? ' (${w.maskedAccount})' : ''}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                (w.currency == 'VND'
                                    ? Formatters.formatVND(w.balance)
                                    : '${w.balance} ${w.currency}'),
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primaryDark,
                                ),
                              ),
                            ],
                          ),
                        ),

                        PopupMenuButton<String>(
                          onSelected: (action) {
                            if (action == 'edit') {
                              _showWalletDialog(existing: w);
                            } else if (action == 'delete' &&
                                w.id != null &&
                                user != null) {
                              walletCtrl.deleteWallet(user.id, w.id!);
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'edit',
                              child: Text('Chỉnh sửa'),
                            ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text('Xóa ví'),
                            ),
                          ],
                        ),
                      ],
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
