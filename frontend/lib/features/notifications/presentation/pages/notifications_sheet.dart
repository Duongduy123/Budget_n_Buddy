import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/formatters.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../domain/entities/notification_item.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../controllers/notification_controller.dart';

class NotificationsSheet extends StatelessWidget {
  const NotificationsSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const NotificationsSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authCtrl = context.read<AuthController>();
    final userId = authCtrl.user?.id ?? 'demo_user_001';

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Grab handle
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.divider,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.notifications_active_outlined, color: AppColors.primary, size: 22),
                  SizedBox(width: 8),
                  Text(
                    'Thông báo',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              Consumer<NotificationController>(
                builder: (context, ctrl, _) {
                  if (ctrl.unreadCount == 0) return const SizedBox.shrink();
                  return TextButton(
                    onPressed: () => ctrl.markAllAsRead(userId),
                    child: const Text('Đọc tất cả', style: TextStyle(fontSize: 13)),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 12),

          Expanded(
            child: Consumer<NotificationController>(
              builder: (context, ctrl, _) {
                if (ctrl.isLoading) {
                  return const Center(child: CircularProgressIndicator(color: AppColors.primary));
                }

                if (ctrl.notifications.isEmpty) {
                  return const EmptyState(
                    icon: Icons.notifications_none,
                    title: 'Chưa có thông báo nào',
                    subtitle: 'Các cảnh báo ngân sách và lời nhắc sẽ hiển thị ở đây.',
                  );
                }

                return ListView.separated(
                  itemCount: ctrl.notifications.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final item = ctrl.notifications[index];
                    return _NotificationTile(item: item, onRead: () => ctrl.markAsRead(item.id));
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final NotificationItem item;
  final VoidCallback onRead;

  const _NotificationTile({required this.item, required this.onRead});

  @override
  Widget build(BuildContext context) {
    IconData icon;
    Color iconColor;
    Color iconBg;

    switch (item.type) {
      case NotificationType.budgetAlert:
        icon = Icons.warning_amber_rounded;
        iconColor = AppColors.warning;
        iconBg = const Color(0xFFFFF7ED);
        break;
      case NotificationType.monthlySummary:
        icon = Icons.insights_rounded;
        iconColor = AppColors.primary;
        iconBg = AppColors.primaryLight;
        break;
      case NotificationType.system:
      default:
        icon = Icons.info_outline;
        iconColor = const Color(0xFF3B82F6);
        iconBg = const Color(0xFFEFF6FF);
        break;
    }

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      leading: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          if (!item.isRead)
            Positioned(
              top: -2,
              right: -2,
              child: Container(
                width: 10,
                height: 10,
                decoration: const BoxDecoration(
                  color: AppColors.error,
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
      ),
      title: Text(
        item.title,
        style: TextStyle(
          fontSize: 14,
          fontWeight: item.isRead ? FontWeight.w500 : FontWeight.w700,
          color: AppColors.textPrimary,
        ),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 2),
          Text(
            item.message,
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 4),
          Text(
            Formatters.formatFullDate(item.createdAt),
            style: const TextStyle(fontSize: 10, color: AppColors.textHint),
          ),
        ],
      ),
      onTap: onRead,
    );
  }
}
