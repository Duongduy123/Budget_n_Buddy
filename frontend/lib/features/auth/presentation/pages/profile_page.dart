import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/services/api_client.dart';
import '../../../../core/constants/app_routes.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../controllers/auth_controller.dart';
import '../../../categories/presentation/pages/categories_page.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final authCtrl = context.watch<AuthController>();
    final user = authCtrl.user;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Thông tin cá nhân')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // User Avatar Card
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 40,
                    backgroundColor: AppColors.primary,
                    child: Text(
                      (user?.name.isNotEmpty ?? false)
                          ? user!.name.substring(0, 1).toUpperCase()
                          : 'U',
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    user?.name ?? 'Người dùng',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    user?.email ?? 'user@budgetbuddy.vn',
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () async {
                          if (user == null) return;
                          final nameCtrl = TextEditingController(
                            text: user.name,
                          );
                          String currency = user.currency;
                          final saved = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => StatefulBuilder(
                              builder: (ctx, setDlg) => AlertDialog(
                                title: const Text('Chỉnh sửa hồ sơ'),
                                content: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    TextField(
                                      controller: nameCtrl,
                                      decoration: const InputDecoration(
                                        labelText: 'Họ và tên',
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    DropdownButtonFormField<String>(
                                      initialValue: currency,
                                      decoration: const InputDecoration(
                                        labelText: 'Tiền tệ',
                                      ),
                                      items: const [
                                        DropdownMenuItem(
                                          value: 'VND',
                                          child: Text('VND (₫)'),
                                        ),
                                        DropdownMenuItem(
                                          value: 'USD',
                                          child: Text('USD (\$)'),
                                        ),
                                      ],
                                      onChanged: (v) =>
                                          setDlg(() => currency = v ?? 'VND'),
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
                                    child: const Text('Lưu'),
                                  ),
                                ],
                              ),
                            ),
                          );
                          if (saved == true &&
                              nameCtrl.text.trim().isNotEmpty) {
                            await authCtrl.updateProfile(
                              user.copyWith(
                                name: nameCtrl.text.trim(),
                                currency: currency,
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        label: const Text('Chỉnh sửa hồ sơ'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Settings & Preferences
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(
                      Icons.category_outlined,
                      color: AppColors.primary,
                    ),
                    title: const Text('Danh mục chi tiêu'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const CategoriesPage(),
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(
                      Icons.currency_exchange,
                      color: AppColors.primary,
                    ),
                    title: const Text('Đơn vị tiền tệ'),
                    trailing: const Text(
                      'VND (₫)',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    secondary: const Icon(
                      Icons.notifications_outlined,
                      color: AppColors.primary,
                    ),
                    title: const Text('Thông báo chi tiêu'),
                    value: user?.notificationsEnabled ?? true,
                    activeThumbColor: AppColors.primary,
                    onChanged: (val) {
                      if (user != null) {
                        authCtrl.updateProfile(
                          user.copyWith(notificationsEnabled: val),
                        );
                      }
                    },
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    secondary: const Icon(
                      Icons.warning_amber_outlined,
                      color: AppColors.warning,
                    ),
                    title: const Text('Cảnh báo vượt ngân sách'),
                    value: user?.budgetAlertsEnabled ?? true,
                    activeThumbColor: AppColors.primary,
                    onChanged: (val) {
                      if (user != null) {
                        authCtrl.updateProfile(
                          user.copyWith(budgetAlertsEnabled: val),
                        );
                      }
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Wallets & Event Budgets
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.account_balance_wallet_rounded,
                        color: AppColors.primary,
                        size: 22,
                      ),
                    ),
                    title: const Text(
                      'Ví & Tích hợp ví',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    subtitle: const Text(
                      'Quản lý tiền mặt, ngân hàng, MoMo, ZaloPay & chuyển khoản',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    trailing: const Icon(
                      Icons.arrow_forward_ios,
                      size: 14,
                      color: AppColors.textHint,
                    ),
                    onTap: () {
                      Navigator.of(context).pushNamed(AppRoutes.wallets);
                    },
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF6366F1).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.celebration_rounded,
                        color: Color(0xFF6366F1),
                        size: 22,
                      ),
                    ),
                    title: const Text(
                      'Event Budget',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    subtitle: const Text(
                      'Quản lý ngân sách sự kiện & chi tiêu từng thành viên',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    trailing: const Icon(
                      Icons.arrow_forward_ios,
                      size: 14,
                      color: AppColors.textHint,
                    ),
                    onTap: () {
                      Navigator.of(context).pushNamed(AppRoutes.trips);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // App info card
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Về Budget&Buddy',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Budget&Buddy là trợ lý tài chính cá nhân thông minh, hỗ trợ nhận diện chi tiêu bằng ngôn ngữ tự nhiên tiếng Việt.',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Phiên bản',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const Text(
                        '1.0.0 (MVP)',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            TextButton(
              onPressed: user == null
                  ? null
                  : () async {
                      final client = context.read<ApiClient>();
                      final identity = user.id;
                      try {
                        final check = await client.get(
                          '${ApiConstants.baseUrl}/auth/users/$identity/closure-eligibility',
                        ) as Map;
                        if (!context.mounted || authCtrl.user?.id != identity) {
                          return;
                        }
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Đóng tài khoản'),
                            content: Text(
                              check['eligible'] == true
                                  ? 'Tài khoản sẽ ngừng sử dụng. Lịch sử tài chính và số dư được giữ lại. Thao tác không có khôi phục.'
                                  : 'Cần chuyển quyền nhóm và tất toán mọi khoản phải trả / phải nhận trước khi đóng.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: const Text('Hủy'),
                              ),
                              if (check['eligible'] == true)
                                FilledButton(
                                  onPressed: () => Navigator.pop(ctx, true),
                                  child: const Text('Đóng tài khoản'),
                                ),
                            ],
                          ),
                        );
                        if (confirmed != true ||
                            !context.mounted ||
                            authCtrl.user?.id != identity) {
                          return;
                        }
                        await client.delete(
                          '${ApiConstants.baseUrl}/auth/users/$identity',
                        );
                        await authCtrl.logout();
                        if (context.mounted) {
                          Navigator.of(context).pushNamedAndRemoveUntil(
                            AppRoutes.login,
                            (r) => false,
                          );
                        }
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Không thể đóng tài khoản: $e'),
                            ),
                          );
                        }
                      }
                    },
              child: const Text('Đóng tài khoản (giữ lịch sử)'),
            ),
            // Logout Button
            AppButton(
              label: 'Đăng xuất',
              isOutlined: true,
              color: AppColors.error,
              icon: Icons.logout,
              onPressed: () async {
                await authCtrl.logout();
                if (context.mounted) {
                  Navigator.of(
                    context,
                  ).pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);
                }
              },
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
