import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/formatters.dart';
import '../../../../core/utils/vnd_amount.dart';
import '../../../../core/design/app_typography.dart';
import '../../../../core/design/design_tokens.dart';
import '../../../../core/widgets/amount_text.dart';
import '../../../../core/widgets/brand_header.dart';
import '../../../../core/constants/app_routes.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/floating_dock.dart';
import '../../../../core/widgets/luminous_surfaces.dart';
import '../../../../domain/entities/wallet.dart';
import '../../../../domain/entities/wallet_transfer_operation.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../notifications/presentation/controllers/notification_controller.dart';
import '../../../transactions/presentation/pages/record_expense_page.dart';
import '../../../notifications/presentation/pages/notifications_sheet.dart';
import '../../../../core/widgets/skeleton/skeleton.dart';
import '../controllers/wallet_controller.dart';
import '../widgets/wallet_card_stack.dart';

/// First-load placeholder for the wallet deck: one card slot with the deck's
/// exact geometry (width factor, aspect, stage extra) plus the pagination row,
/// so the real deck replaces it without a layout shift. No amounts, no names.
class _WalletDeckSkeleton extends StatelessWidget {
  const _WalletDeckSkeleton();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final stageW = constraints.maxWidth;
        final cardW = stageW * kWalletDeckWidthFactor;
        final cardH = cardW / kWalletDeckAspect;
        return SkeletonSection(
          semanticLabel: 'Đang tải danh sách ví',
          child: Column(
            children: [
              SizedBox(
                height: cardH + kWalletDeckStageExtra,
                child: Center(
                  child: SkeletonBone(width: cardW, height: cardH, radius: 22),
                ),
              ),
              const SizedBox(height: 4),
              const SkeletonBone.line(width: 150, height: 12),
              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }
}

class WalletsPage extends StatefulWidget {
  const WalletsPage({super.key});

  @override
  State<WalletsPage> createState() => _WalletsPageState();
}

class _WalletsPageState extends State<WalletsPage> {
  int _focusedIndex = 0;

  /// Selection is tracked by wallet ID so it survives add/edit/delete/refresh.
  int? _selectedId;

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
            'Bạn đã đạt tối đa $kMaxWalletStackCards ví. Hãy xóa một ví để thêm ví mới.',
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
    String? balanceError; // inline validation message; the typed text is kept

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
                  // Existing balances are backend-owned: shown, not editable.
                  enabled: existing == null,
                  decoration: InputDecoration(
                    labelText: existing == null
                        ? 'Số dư hiện tại (₫)'
                        : 'Số dư (do hệ thống quản lý, không chỉnh sửa)',
                    errorText: balanceError,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: accountCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Số tài khoản / SĐT (tùy chọn)',
                  ),
                ),
                // Bank linking / sync is not available: shown disabled, never sent
                // as success, so a wallet is never presented as bank-synchronized.
                const SwitchListTile(
                  key: ValueKey('wallet_link_unavailable'),
                  contentPadding: EdgeInsets.zero,
                  title: Text('Liên kết ngân hàng / đồng bộ'),
                  subtitle: Text('Chưa khả dụng trong phiên bản này'),
                  value: false,
                  onChanged: null,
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
              onPressed: () {
                // Opening balance (creation only): plain digits, zero allowed, safe bound.
                final r = existing == null
                    ? VndAmount.parse(balanceCtrl.text, allowZero: true)
                    : const VndAmountResult.ok(0);
                if (!r.isValid) {
                  setDialogState(() => balanceError = r.message);
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !mounted) return;
    // Already validated by the dialog; re-parsed from the original text.
    final balanceResult = existing == null
        ? VndAmount.parse(balanceCtrl.text, allowZero: true)
        : VndAmountResult.ok(existing.balance);
    if (!balanceResult.isValid) return;
    final parsedBalance = balanceResult.value!;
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
    final ok = existing == null
        ? await ctrl.createWallet(wallet)
        : await ctrl.updateWallet(wallet);
    _reportFailure(ok, ctrl);
  }

  /// Surfaces backend/API errors (including server-side wallet limit
  /// enforcement) instead of silently ignoring a failed operation.
  void _reportFailure(bool ok, WalletController ctrl) {
    if (ok || !mounted) return;
    final msg = ctrl.error;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          (msg == null || msg.isEmpty) ? 'Thao tác không thành công.' : msg,
        ),
      ),
    );
  }

  Future<void> _confirmDelete(Wallet wallet, int userId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: BbColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text('Xóa ví?', style: BbTypography.sectionTitle(size: 22)),
        content: Text(
          'Bạn có chắc muốn xóa ví "${wallet.name}"? Hành động này không thể hoàn tác.',
        ),
        actions: [
          TextButton(
            key: const ValueKey('wallet_delete_cancel'),
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            key: const ValueKey('wallet_delete_confirm'),
            style: FilledButton.styleFrom(
              backgroundColor: BbColors.terracottaText,
              foregroundColor: BbColors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || wallet.id == null) return;
    final ctrl = context.read<WalletController>();
    _reportFailure(await ctrl.deleteWallet(userId, wallet.id!), ctrl);
  }

  /// Shared dock navigation. Wallets is not a dock tab, so no tab is active;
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

  Future<void> _showTransferDialog(
    List<Wallet> wallets,
    Wallet selected,
  ) async {
    if (wallets.length < 2) return;
    // An unresolved transfer must be resolved ('Xác nhận lại') before a new one.
    if (context.read<WalletController>().pendingTransfer != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Có một lần chuyển tiền chưa xác định. Hãy xác nhận lại lần đó trước.',
          ),
        ),
      );
      return;
    }
    final user = context.read<AuthController>().user;
    if (user == null) return;

    // Source defaults to the selected wallet; destination to the first other.
    int fromId = selected.id ?? wallets.first.id!;
    int toId = wallets.firstWhere((w) => w.id != fromId).id!;
    final amountCtrl = TextEditingController();
    String? amountError;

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
                decoration: InputDecoration(
                  labelText: 'Số tiền chuyển (₫)',
                  errorText: amountError,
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
              onPressed: () {
                final r = VndAmount.parse(amountCtrl.text); // positive, safe
                if (!r.isValid) {
                  setDialogState(() => amountError = r.message);
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: const Text('Chuyển'),
            ),
          ],
        ),
      ),
    );

    if (ok != true || !mounted) return;
    final amountResult = VndAmount.parse(amountCtrl.text);
    if (!amountResult.isValid || fromId == toId) return;
    final amount = amountResult.value!;
    final ctrl = context.read<WalletController>();
    _reportFailure(
      await ctrl.transfer(
        userId: user.id,
        fromWalletId: fromId,
        toWalletId: toId,
        amount: amount,
      ),
      ctrl,
    );
  }

  /// Resolves the focused index from the selected wallet ID. When that wallet
  /// no longer exists (deleted) the previous index is clamped instead.
  int _resolveFocus(List<Wallet> wallets) {
    if (wallets.isEmpty) return 0;
    final id = _selectedId;
    if (id != null) {
      final byId = wallets.indexWhere((w) => w.id == id);
      if (byId >= 0) return byId;
    }
    return math.min(_focusedIndex, wallets.length - 1);
  }

  void _onFocusChanged(List<Wallet> wallets, int idx) {
    if (!mounted || idx < 0 || idx >= wallets.length) return;
    setState(() {
      _focusedIndex = idx;
      _selectedId = wallets[idx].id;
    });
  }

  @override
  Widget build(BuildContext context) {
    final walletCtrl = context.watch<WalletController>();
    final notifCtrl = context.watch<NotificationController>();
    final user = context.read<AuthController>().user;
    // Header text sits directly on the canvas (no card), so it must follow the
    // theme polarity; the light-mode tokens are unchanged.
    final isDark = BbSurfaceTheme.isDark(context);

    // Never silently truncate: an API response above the limit is surfaced.
    final stackWallets = walletCtrl.wallets;
    final atCapacity = stackWallets.length >= kMaxWalletStackCards;
    final overCapacity = stackWallets.length > kMaxWalletStackCards;
    final dockInset =
        BbSpacing.dockHeight +
        BbSpacing.dockBottomMargin +
        MediaQuery.paddingOf(context).bottom +
        24;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 20;
    final safeFocus = _resolveFocus(stackWallets);
    final focusedWallet = stackWallets.isNotEmpty
        ? stackWallets[safeFocus]
        : null;

    final metrics = BbLayoutMetrics.fromWidth(MediaQuery.sizeOf(context).width);
    // The deck stage is edge-to-edge (neighbor peeks reach the screen edge);
    // all other sections keep the responsive page gutter.
    final gutter = EdgeInsets.symmetric(horizontal: metrics.gutter);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BbCanvasShell(
        recipe: BbPageRecipe.wallet,
        child: Stack(
          children: [
            Positioned.fill(
              child: SafeArea(
                bottom: false,
                child: RefreshIndicator(
                  color: BbColors.forest,
                  onRefresh: () async {
                    if (user != null) await walletCtrl.loadWallets(user.id);
                  },
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(0, 12, 0, dockInset),
                    children: [
                      Padding(
                        padding: gutter,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            EditorialHeaderBlock(
                              headline: 'Ví & Thẻ',
                              subtitle: 'Mọi tài sản, trong một không gian.',
                              userName: user?.name,
                              unreadCount: notifCtrl.unreadCount,
                              onBack: () => Navigator.of(context).pop(),
                              onNotificationsTap: () =>
                                  NotificationsSheet.show(context),
                            ),
                            const SizedBox(height: 18),

                            // Design 3: total sits directly on the Aurora Aqua canvas.
                            Center(
                              child: SkeletonWhen(
                                // First load: no authoritative wallets yet, so
                                // no "0 ₫" total and no "0/8 ví" pill.
                                loading:
                                    walletCtrl.isLoading && stackWallets.isEmpty,
                                label: 'Đang tải tổng tài sản',
                                child: Column(
                                children: [
                                  Text(
                                    'Tổng tài sản các ví',
                                    style: BbTypography.metadata(
                                      size: 12.5,
                                      color: isDark
                                          ? BbColors.mutedTextOn(true)
                                          : BbColors.mutedStrong,
                                      weight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  if (walletCtrl.isLoading &&
                                      stackWallets.isEmpty) ...[
                                    const SizedBox(
                                      height: 41,
                                      child: Center(
                                        child: SkeletonBone(
                                          width: 190,
                                          height: 32,
                                          radius: 10,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    const SkeletonBone(
                                      width: 64,
                                      height: 26,
                                      radius: BbRadii.pill,
                                    ),
                                  ] else ...[
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: AmountText(
                                      amount: walletCtrl.totalBalance,
                                      style: BbTypography.heroAmount(
                                        size: 34,
                                        color: BbColors.heroAmountOn(isDark),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  UtilityGlassSurface(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 5,
                                    ),
                                    child: Text(
                                      '${stackWallets.length}/$kMaxWalletStackCards ví',
                                      key: const ValueKey('wallet_count_pill'),
                                      style: BbTypography.metadata(
                                        size: 11.5,
                                        color: overCapacity
                                            ? BbColors.terracottaText
                                            : BbColors.mutedStrong,
                                        weight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  ],
                                  if (overCapacity) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      'Dữ liệu có ${stackWallets.length} ví, vượt giới hạn $kMaxWalletStackCards ví. Vui lòng liên hệ hỗ trợ.',
                                      key: const ValueKey(
                                        'wallet_over_capacity',
                                      ),
                                      textAlign: TextAlign.center,
                                      style: BbTypography.metadata(
                                        size: 11.5,
                                        color: BbColors.terracottaText,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              ),
                            ),
                            const SizedBox(height: 18),
                            if (walletCtrl.pendingTransfer != null ||
                                walletCtrl.transferStorageUnreadable) ...[
                              _PendingTransferPanel(ctrl: walletCtrl),
                              const SizedBox(height: 12),
                            ],

                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Ví của bạn',
                                    style: BbTypography.sectionTitle(
                                      size: 18,
                                      color: BbColors.primaryTextOn(isDark),
                                    ),
                                  ),
                                ),
                                Semantics(
                                  button: true,
                                  label: 'Thêm ví mới',
                                  child: Material(
                                    color: atCapacity
                                        ? BbColors.emeraldActive.withValues(
                                            alpha: 0.45,
                                          )
                                        : BbColors.emeraldActive,
                                    shape: const StadiumBorder(),
                                    child: InkWell(
                                      customBorder: const StadiumBorder(),
                                      onTap: () => _showWalletDialog(),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 9,
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.add_rounded,
                                              color: BbColors.white,
                                              size: 18,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              'Thêm ví',
                                              style: BbTypography.label(
                                                size: 13,
                                                color: BbColors.white,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                          ],
                        ),
                      ),

                      if (walletCtrl.isLoading && stackWallets.isEmpty)
                        const _WalletDeckSkeleton()
                      else if (stackWallets.isEmpty &&
                          walletCtrl.error != null &&
                          user != null)
                        Padding(
                          padding: gutter,
                          child: SupportingGlassSurface(
                            recipe: BbPageRecipe.wallet,
                            child: EmptyState(
                              icon: Icons.cloud_off_outlined,
                              title: 'Không tải được danh sách ví',
                              subtitle: walletCtrl.error!,
                              actionLabel: 'Tải lại',
                              onAction: () => walletCtrl.loadWallets(user.id),
                            ),
                          ),
                        )
                      else if (stackWallets.isEmpty)
                        Padding(
                          padding: gutter,
                          child: SupportingGlassSurface(
                            recipe: BbPageRecipe.wallet,
                            child: EmptyState(
                              icon: Icons.account_balance_wallet_outlined,
                              title: 'Chưa có ví nào',
                              subtitle: 'Thêm ví tiền mặt, ví điện tử hoặc thẻ ngân hàng để bắt đầu.',
                              actionLabel: 'Thêm thẻ đầu tiên',
                              onAction: () => _showWalletDialog(),
                            ),
                          ),
                        )
                      else ...[
                        BbStageGlow(
                          recipe: BbPageRecipe.wallet,
                          child: WalletCardStack(
                            wallets: stackWallets,
                            focusedIndex: safeFocus,
                            onFocusedIndexChanged: (idx) =>
                                _onFocusChanged(stackWallets, idx),
                            onFocusedCardTap: (w) =>
                                _showWalletDialog(existing: w),
                          ),
                        ),
                        Padding(
                          padding: gutter,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Center(
                                child: Text(
                                  stackWallets.length > 1
                                      ? '${safeFocus + 1} / ${stackWallets.length} ví · Vuốt ngang để chuyển'
                                      : '1 ví',
                                  style: BbTypography.metadata(
                                    size: 11.5,
                                    color: BbColors.mutedStrong,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                              const SizedBox(height: 12),

                              // Selected-wallet management panel (Transfer first).
                              if (focusedWallet != null)
                                _SelectedWalletPanel(
                                  wallet: focusedWallet,
                                  canTransfer: stackWallets.length >= 2,
                                  canSync: false, // bank sync is unavailable
                                  canDelete:
                                      focusedWallet.id != null && user != null,
                                  onTransfer: () => _showTransferDialog(
                                    stackWallets,
                                    focusedWallet,
                                  ),
                                  onSync: () => walletCtrl.syncWallet(
                                    user!.id,
                                    focusedWallet.id!,
                                  ),
                                  onEdit: () => _showWalletDialog(
                                    existing: focusedWallet,
                                  ),
                                  onDelete: () =>
                                      _confirmDelete(focusedWallet, user!.id),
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

/// Design 3 management panel: 130deg `#F9FCFED4` to a mix of the Wallet
/// recipe's surface3 (53%) and `#F7FBFD`, radius 24. Actions share the row
/// equally (Transfer first, Sync only when supported, then Edit, Delete).
class _SelectedWalletPanel extends StatelessWidget {
  final Wallet wallet;
  final bool canTransfer;
  final bool canSync;
  final bool canDelete;
  final VoidCallback onTransfer;
  final VoidCallback onSync;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _SelectedWalletPanel({
    required this.wallet,
    required this.canTransfer,
    required this.canSync,
    required this.canDelete,
    required this.onTransfer,
    required this.onSync,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final surface3 = BbPageAtmosphere.of(BbPageRecipe.wallet)!.surface3;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          // CSS 130deg: (sin, -cos) = (0.766, 0.643)
          begin: const Alignment(-0.766, -0.643),
          end: const Alignment(0.766, 0.643),
          colors: [
            const Color(0xD4F9FCFE),
            Color.lerp(const Color(0xFFF7FBFD), surface3, 0.53)!,
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: BbColors.white.withValues(alpha: 0.86)),
        boxShadow: BbShadows.supporting,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'QUẢN LÝ VÍ',
              style: BbTypography.metadata(
                size: 10.5,
                color: BbColors.mutedStrong,
                weight: FontWeight.w600,
              ).copyWith(letterSpacing: 1.0),
            ),
            const SizedBox(height: 2),
            Text(
              wallet.name,
              key: const ValueKey('wallet_panel_title'),
              style: BbTypography.label(size: 16, weight: FontWeight.w700),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (canTransfer)
                  Expanded(
                    child: _WalletActionTile(
                      icon: Icons.swap_horiz_rounded,
                      label: 'Chuyển tiền',
                      primary: true,
                      onTap: onTransfer,
                    ),
                  ),
                if (canSync)
                  Expanded(
                    child: _WalletActionTile(
                      icon: Icons.sync_rounded,
                      label: 'Đồng bộ',
                      onTap: onSync,
                    ),
                  ),
                Expanded(
                  child: _WalletActionTile(
                    icon: Icons.edit_outlined,
                    label: 'Chỉnh sửa',
                    onTap: onEdit,
                  ),
                ),
                if (canDelete)
                  Expanded(
                    child: _WalletActionTile(
                      icon: Icons.delete_outline_rounded,
                      label: 'Xóa',
                      destructive: true,
                      onTap: onDelete,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _WalletActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool primary;
  final bool destructive;

  const _WalletActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.primary = false,
    this.destructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final Color bg = primary
        ? BbColors.emeraldActive
        : destructive
        ? const Color(0xFFFBE8E6)
        : BbColors.white.withValues(alpha: 0.85);
    final Color fg = primary
        ? BbColors.white
        : destructive
        ? BbColors.terracottaText
        : BbColors.brand;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: primary
                        ? Colors.transparent
                        : BbColors.glassBorderSubtle,
                  ),
                ),
                child: Icon(icon, color: fg, size: 21),
              ),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: BbTypography.metadata(
                  size: 11.5,
                  color: destructive ? BbColors.terracottaText : BbColors.ink,
                  weight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Minimal state for an unresolved own-wallet transfer. Recovery ("Xác nhận
/// lại") resends the original request; it is distinct from starting a new
/// transfer. Internal operation identifiers are never shown.
class _PendingTransferPanel extends StatelessWidget {
  final WalletController ctrl;
  const _PendingTransferPanel({required this.ctrl});

  @override
  Widget build(BuildContext context) {
    final op = ctrl.pendingTransfer;
    final String title;
    final String body;
    Widget? action;
    if (op == null) {
      title = 'Không đọc được dữ liệu chuyển tiền đã lưu';
      body = 'Để tránh chuyển trùng, ứng dụng chưa cho tạo lần chuyển mới và không ghi đè dữ liệu đó. Hãy liên hệ hỗ trợ.';
    } else {
      final from = ctrl.findById(op.fromWalletId)?.name ?? 'ví nguồn';
      final to = ctrl.findById(op.toWalletId)?.name ?? 'ví đích';
      final summary = '${Formatters.formatVND(op.amount)} từ $from đến $to. ';
      final busy = ctrl.isTransferBusy;
      switch (op.state) {
        case TransferOpState.conflict:
          title = 'Yêu cầu chuyển tiền bị trùng khóa';
          body =
              '$summary Không tự gửi lại. Số dư không chứng minh lần chuyển đã hay chưa được thực hiện; '
              'nếu cần, hãy liên hệ hỗ trợ trước khi gỡ cảnh báo này.';
          action = TextButton(
            onPressed: ctrl.acknowledgeTransferConflict,
            child: const Text('Gỡ cảnh báo'),
          );
        case TransferOpState.confirmed:
          title = 'Chuyển tiền đã thành công';
          body =
              '$summary Chỉ còn dọn bản ghi lưu trên thiết bị; không cần chuyển lại.';
          action = FilledButton(
            onPressed: ctrl.retryTransferCleanup,
            child: const Text('Dọn bản ghi'),
          );
        case TransferOpState.unresolved:
          title = 'Lần chuyển tiền chưa xác định';
          body =
              '$summary Chưa biết lần chuyển đã được thực hiện hay chưa. '
              'Xác nhận lại sẽ gửi đúng yêu cầu cũ, không chuyển thêm một lần mới.';
          action = FilledButton(
            onPressed: busy ? null : ctrl.recoverTransfer,
            child: const Text('Xác nhận lại'),
          );
      }
    }
    return Container(
      key: const ValueKey('pending_transfer_panel'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: BbColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: BbColors.terracotta.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(body),
          if (action != null) ...[
            const SizedBox(height: 10),
            Align(alignment: Alignment.centerRight, child: action),
          ],
        ],
      ),
    );
  }
}
