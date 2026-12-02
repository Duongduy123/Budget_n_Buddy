import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_routes.dart';
import '../../../../core/design/app_typography.dart';
import '../../../../core/design/design_tokens.dart';
import '../../../../core/design/theme_controller.dart';
import '../../../../core/widgets/brand_header.dart';
import '../../../../core/widgets/ivory_panel.dart';
import '../../../../core/widgets/luminous_surfaces.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../widgets/avatar_sheet.dart';
import '../../../budgets/presentation/controllers/budget_controller.dart';
import '../../../budgets/presentation/pages/budgets_page.dart';
import '../../../notifications/presentation/controllers/notification_controller.dart';
import '../../../notifications/presentation/pages/notifications_sheet.dart';
import '../../../wallets/presentation/controllers/wallet_controller.dart';
import '../controllers/auth_controller.dart';
import '../../../../core/widgets/persistent_page_layout.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  void _showEditProfileDialog(BuildContext context, AuthController authCtrl) {
    final user = authCtrl.user;
    if (user == null) return;
    final nameCtrl = TextEditingController(text: user.name);
    String currency = user.currency;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          backgroundColor: BbColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: Text(
            'Chỉnh sửa hồ sơ',
            style: BbTypography.sectionTitle(size: 22),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Họ và tên'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: currency,
                decoration: const InputDecoration(labelText: 'Đơn vị tiền tệ'),
                items: const [
                  DropdownMenuItem(value: 'VND', child: Text('VND (₫)')),
                  DropdownMenuItem(value: 'USD', child: Text('USD (\$)')),
                ],
                onChanged: (v) => setDlg(() => currency = v ?? 'VND'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Hủy'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                Navigator.pop(ctx);
                await authCtrl.updateProfile(
                  user.copyWith(name: nameCtrl.text.trim(), currency: currency),
                );
              },
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
  }

  void _showBuddyPlusDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: BbColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text('Buddy Plus', style: BbTypography.sectionTitle(size: 23)),
        content: Text(
          'Gói thành viên mở rộng hiện chưa kết nối cổng thanh toán. Tất cả tính năng cốt lõi đang được mở miễn phí cho phiên bản hiện tại.',
          style: BbTypography.body(size: 14, color: BbColors.muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Đã hiểu'),
          ),
        ],
      ),
    );
  }

  void _showSecurityDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: BbColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          'Bảo mật tài khoản',
          style: BbTypography.sectionTitle(size: 22),
        ),
        content: Text(
          'Phiên đăng nhập được quản lý qua cookie / token xác thực với máy chủ. Face ID dùng xác thực sinh trắc học cục bộ của thiết bị.',
          style: BbTypography.body(size: 14, color: BbColors.muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authCtrl = context.watch<AuthController>();
    final budgetCtrl = context.watch<BudgetController>();
    final walletCtrl = context.watch<WalletController>();
    final notifCtrl = context.watch<NotificationController>();
    final themeCtrl = context.watch<ThemeController>();
    final user = authCtrl.user;

    final progress = budgetCtrl.currentProgress;
    final hasBudget = progress != null && progress.budget.totalLimit > 0;
    final disciplineScore = hasBudget
        ? (100 - (progress.percentUsed - 80).clamp(0, 100)).clamp(0, 100)
        : null;

    final metrics = BbLayoutMetrics.fromWidth(MediaQuery.sizeOf(context).width);
    final bottomPad =
        BbSpacing.dockHeight +
        BbSpacing.dockBottomMargin +
        MediaQuery.paddingOf(context).bottom +
        metrics.bottomPad;

    EditorialHeaderBlock title(BbHeaderPart part) => EditorialHeaderBlock(
      part: part,
      headline: 'Hồ sơ cá nhân',
      subtitle: 'Tùy chỉnh tài khoản, ngân sách và không gian trải nghiệm.',
      userName: user?.name,
      unreadCount: notifCtrl.unreadCount,
      onNotificationsTap: () => NotificationsSheet.show(context),
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BbCanvasShell(
        recipe: BbPageRecipe.profile,
        child: BbPersistentPage(
          gutter: metrics.gutter,
          isDark: BbSurfaceTheme.isDark(context),
          bottomInset: bottomPad,
          appBar: title(BbHeaderPart.appBar),
          primary: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              title(BbHeaderPart.content),

              const SizedBox(height: 18),

              // Avatar + Name + Edit Profile row
              _ProfileSurface(
                kind: _ProfileSurfaceKind.hero,
                child: Row(
                  children: [
                    Semantics(
                      button: user != null && authCtrl.canManageAvatar,
                      label: 'Đổi ảnh đại diện',
                      child: GestureDetector(
                        key: const ValueKey('profile_avatar'),
                        behavior: HitTestBehavior.opaque,
                        onTap: (user == null || !authCtrl.canManageAvatar)
                            ? null
                            : () => AvatarSheet.show(context),
                        child: SizedBox(
                          width: 68,
                          height: 68,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              UserAvatar(
                                avatarUrl: user?.avatarUrl,
                                size: 68,
                                fallback: UserInitialCircle(
                                  name: user?.name ?? '',
                                  size: 68,
                                ),
                              ),
                              if (user != null && authCtrl.canManageAvatar)
                                Positioned(
                                  right: -2,
                                  bottom: -2,
                                  child: Container(
                                    width: 24,
                                    height: 24,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: BbColors.sage,
                                      border: Border.all(
                                        color: BbColors.white,
                                        width: 1.5,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.photo_camera_rounded,
                                      size: 13,
                                      color: BbColors.white,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user?.name ?? 'Người dùng',
                            style: BbTypography.sectionTitle(
                              size: 25,
                              color: BbColors.primaryTextOn(
                                BbSurfaceTheme.isDark(context),
                              ),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            user?.email ?? 'Chưa có email',
                            style: BbTypography.metadata(size: 12.5),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton(
                            onPressed: user == null
                                ? null
                                : () =>
                                      _showEditProfileDialog(context, authCtrl),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 36),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 6,
                              ),
                              side: const BorderSide(color: BbColors.sage),
                              backgroundColor: BbColors.sageSoft.withValues(
                                alpha: 0.4,
                              ),
                            ),
                            child: const Text('Chỉnh sửa hồ sơ'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          slivers: [
            SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: metrics.gutter),
              sliver: SliverList.list(
                children: [
                  const SizedBox(height: 14),

                  // Buddy Plus Insight Banner (Cool Luminous lavender-aqua wash)
                  InsightSurface(
                    recipe: BbPageRecipe.profile,
                    useLavender: true,
                    borderRadius: BbRadii.card,
                    padding: const EdgeInsets.all(16),
                    onTap: () => _showBuddyPlusDialog(context),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color:
                                Theme.of(context).brightness == Brightness.dark
                                ? BbColors.sourceTagFill
                                : _profileIconBg(context),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: BbColors.white.withValues(alpha: 0.72),
                              width: 1,
                            ),
                          ),
                          child: const Icon(
                            Icons.workspace_premium_rounded,
                            color: BbColors.emeraldActive,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Buddy Plus',
                                style: BbTypography.sectionTitle(
                                  size: 19,
                                  color: BbColors.brand,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Trợ lý AI không giới hạn & chia sẻ sự kiện nâng cao.',
                                style: BbTypography.metadata(
                                  size: 12,
                                  color: BbColors.mutedStrong,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton(
                          onPressed: () => _showBuddyPlusDialog(context),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: BbColors.emeraldActive,
                            foregroundColor: BbColors.white,
                            minimumSize: const Size(0, 38),
                            padding: const EdgeInsets.symmetric(horizontal: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(BbRadii.pill),
                            ),
                          ),
                          child: Text(
                            'Quản lý gói',
                            style: BbTypography.label(
                              size: 12.5,
                              color: BbColors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Financial Wellness Panel
                  _ProfileSurface(
                    kind: _ProfileSurfaceKind.support,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Sức khỏe tài chính',
                                style: BbTypography.sectionTitle(size: 22),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: BbColors.sageSoft,
                                borderRadius: BorderRadius.circular(
                                  BbRadii.pill,
                                ),
                              ),
                              child: Text(
                                'Tháng này',
                                style: BbTypography.metadata(
                                  size: 11.5,
                                  color: BbColors.forest,
                                  weight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: _WellnessMetric(
                                icon: Icons.verified_outlined,
                                tileBg: _profileIconBg(context),
                                label: 'Kỷ luật ngân sách',
                                value: disciplineScore != null
                                    ? '$disciplineScore%'
                                    : 'Chưa đặt',
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 48,
                              color: BbColors.border,
                              margin: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                            ),
                            Expanded(
                              child: _WellnessMetric(
                                icon: Icons.account_balance_wallet_outlined,
                                tileBg: _profileIconBg(context),
                                label: 'Ví đang quản lý',
                                value: '${walletCtrl.wallets.length} ví',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Settings Grid (1 col within <=430 mobile frame to keep labels untruncated)
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final textScale = MediaQuery.textScalerOf(context)
                          .scale(1);
                      final cols =
                          (constraints.maxWidth < 460 || textScale > 1.25)
                          ? 1
                          : 2;
                      final tiles = [
                        _SettingGridTile(
                          icon: Icons.account_balance_wallet_outlined,
                          title: 'Tài khoản & Ví',
                          subtitle: '${walletCtrl.wallets.length} ví đang dùng',
                          onTap: () =>
                              Navigator.of(context)
                                  .pushNamed(AppRoutes.wallets),
                        ),
                        _SettingGridTile(
                          icon: Icons.receipt_long_outlined,
                          title: 'Khoản nợ của tôi',
                          subtitle: 'Công nợ & biên nhận thanh toán',
                          onTap: () =>
                              Navigator.of(context).pushNamed(AppRoutes.debts),
                        ),
                        _SettingGridTile(
                          icon: Icons.tune_rounded,
                          title: 'Hạn mức ngân sách',
                          subtitle: hasBudget
                              ? 'Đã dùng ${progress.percentUsed}%'
                              : 'Thiết lập theo tháng',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const BudgetsPage(),
                            ),
                          ),
                        ),
                        _SettingGridTile(
                          icon: Icons.notifications_none_rounded,
                          title: 'Thông báo',
                          subtitle: (user?.notificationsEnabled ?? true)
                              ? 'Đang bật'
                              : 'Đang tắt',
                          onTap: () => NotificationsSheet.show(context),
                        ),
                        _SettingGridTile(
                          icon: Icons.celebration_outlined,
                          title: 'Sự kiện chia sẻ',
                          subtitle: 'Ngân sách nhóm & tất toán',
                          onTap: () =>
                              Navigator.of(context).pushNamed(AppRoutes.trips),
                        ),
                        _SettingGridTile(
                          icon: Icons.shield_outlined,
                          title: 'Bảo mật',
                          subtitle: 'Phiên & sinh trắc học',
                          onTap: () => _showSecurityDialog(context),
                        ),
                        _SettingGridTile(
                          icon: Icons.palette_outlined,
                          title: 'Giao diện',
                          subtitle: switch (themeCtrl.themeMode) {
                            ThemeMode.dark => 'Tối',
                            ThemeMode.system => 'Hệ thống',
                            ThemeMode.light => 'Sáng Luminous',
                          },
                          onTap: () => _cycleTheme(themeCtrl),
                        ),
                      ];

                      return GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: tiles.length,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: cols,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          mainAxisExtent: 76,
                        ),
                        itemBuilder: (context, index) => tiles[index],
                      );
                    },
                  ),

                  const SizedBox(height: 16),

                  // Theme Mode Segmented Pill
                  _ProfileSurface(
                    kind: _ProfileSurfaceKind.utility,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        Text(
                          'Chế độ hiển thị',
                          style: BbTypography.label(
                            size: 14.5,
                            color: BbColors.primaryTextOn(
                              Theme.of(context).brightness == Brightness.dark,
                            ),
                          ),
                        ),
                        _ThemeModePill(
                          current: themeCtrl.themeMode,
                          onSelected: themeCtrl.setThemeMode,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Log Out Card (soft blush/terracotta tint — no lime!)
                  IvoryPanel(
                    color: const Color(0xFFFDF0EC),
                    borderSide: BorderSide(
                      color: BbColors.terracotta.withValues(alpha: 0.35),
                    ),
                    onTap: () async {
                      await authCtrl.logout();
                      if (context.mounted) {
                        Navigator.of(context).pushNamedAndRemoveUntil(
                          AppRoutes.login,
                          (route) => false,
                        );
                      }
                    },
                    child: Row(
                      children: [
                        const Icon(
                          Icons.logout_rounded,
                          color: BbColors.terracottaText,
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Text(
                          'Đăng xuất',
                          style: BbTypography.label(
                            size: 15,
                            color: BbColors.terracottaText,
                            weight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                        const Icon(
                          Icons.arrow_forward_rounded,
                          color: BbColors.terracottaText,
                          size: 18,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _cycleTheme(ThemeController themeCtrl) {
    final next = switch (themeCtrl.themeMode) {
      ThemeMode.light => ThemeMode.dark,
      ThemeMode.dark => ThemeMode.system,
      ThemeMode.system => ThemeMode.light,
    };
    themeCtrl.setThemeMode(next);
  }
}

class _WellnessMetric extends StatelessWidget {
  final IconData icon;
  final Color tileBg;
  final String label;
  final String value;

  const _WellnessMetric({
    required this.icon,
    required this.tileBg,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        PastelIconTile(
          icon: icon,
          backgroundColor: tileBg,
          size: 34,
          iconSize: 18,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: BbTypography.metadata(size: 11.5).copyWith(height: 1.2),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  maxLines: 1,
                  style: BbTypography.secondaryAmount(size: 20),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SettingGridTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _SettingGridTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return _ProfileSurface(
      kind: _ProfileSurfaceKind.utility,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      borderRadius: 18,
      onTap: onTap,
      child: Row(
        children: [
          PastelIconTile(
            icon: icon,
            backgroundColor: _profileIconBg(context),
            size: 38,
            iconSize: 19,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: BbTypography.label(
                    size: 13.5,
                    color: BbColors.primaryTextOn(
                      Theme.of(context).brightness == Brightness.dark,
                    ),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: BbTypography.metadata(size: 11.5),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const Icon(
            Icons.chevron_right_rounded,
            size: 18,
            color: BbColors.muted,
          ),
        ],
      ),
    );
  }
}

class _ThemeModePill extends StatelessWidget {
  final ThemeMode current;
  final ValueChanged<ThemeMode> onSelected;

  const _ThemeModePill({required this.current, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    final options = [
      (ThemeMode.light, 'Sáng'),
      (ThemeMode.dark, 'Tối'),
      (ThemeMode.system, 'Hệ thống'),
    ];
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: BbColors.canvas,
        borderRadius: BorderRadius.circular(BbRadii.pill),
        border: Border.all(color: BbColors.border),
      ),
      // Wrap: at large text scales the options flow onto a second line
      // instead of overflowing (P3-FINAL-06C.1); one line at normal scale.
      child: Wrap(
        alignment: WrapAlignment.center,
        children: [
          for (final opt in options)
            GestureDetector(
              onTap: () => onSelected(opt.$1),
              child: AnimatedContainer(
                duration: BbMotion.control,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: current == opt.$1
                      ? BbColors.forest
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(BbRadii.pill),
                ),
                child: Text(
                  opt.$2,
                  style: BbTypography.metadata(
                    size: 11.5,
                    color: current == opt.$1 ? BbColors.white : BbColors.muted,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Sage Porcelain icon-tile background (`icon` override); sage-soft in dark.
Color _profileIconBg(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? BbColors.sageSoft
    : BbPageAtmosphere.of(BbPageRecipe.profile)!.overrides!.icon;

enum _ProfileSurfaceKind { hero, support, utility }

/// Profile surface: Sage Porcelain recipe material in light mode, the original
/// dark-aware [IvoryPanel] in dark mode (dark behavior preserved).
class _ProfileSurface extends StatelessWidget {
  final _ProfileSurfaceKind kind;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final VoidCallback? onTap;

  const _ProfileSurface({
    required this.kind,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.borderRadius = BbRadii.card,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    if (Theme.of(context).brightness == Brightness.dark) {
      return IvoryPanel(
        padding: padding,
        borderRadius: borderRadius,
        onTap: onTap,
        child: child,
      );
    }
    return switch (kind) {
      _ProfileSurfaceKind.hero => RecipeHeroSurface(
        recipe: BbPageRecipe.profile,
        borderRadius: borderRadius,
        padding: padding,
        onTap: onTap,
        child: child,
      ),
      _ProfileSurfaceKind.support => SupportingGlassSurface(
        recipe: BbPageRecipe.profile,
        borderRadius: borderRadius,
        padding: padding,
        onTap: onTap,
        child: child,
      ),
      _ProfileSurfaceKind.utility => UtilityGlassSurface(
        recipe: BbPageRecipe.profile,
        borderRadius: borderRadius,
        padding: padding,
        onTap: onTap,
        child: child,
      ),
    };
  }
}
