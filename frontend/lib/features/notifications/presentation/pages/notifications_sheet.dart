import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_routes.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/formatters.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/skeleton/skeleton.dart';
import '../../../../domain/entities/notification_item.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../controllers/notification_controller.dart';
import '../notification_target.dart';

/// Inbox first-load placeholder: tiles with the real tile geometry (4 dp
/// horizontal / 8 dp vertical padding, 44 dp icon tile, title + message + date).
class _NotificationSkeleton extends StatelessWidget {
  const _NotificationSkeleton();

  @override
  Widget build(BuildContext context) {
    Widget tile() => const Padding(
      padding: EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      child: Row(
        children: [
          SkeletonBone(width: 44, height: 44, radius: 12),
          SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBone.line(width: 160, height: 14),
                SizedBox(height: 8),
                SkeletonBone.line(height: 12),
                SizedBox(height: 6),
                SkeletonBone.line(width: 80, height: 10),
              ],
            ),
          ),
        ],
      ),
    );
    return SkeletonSection(
      semanticLabel: 'Đang tải thông báo',
      child: Column(
        children: [
          for (var i = 0; i < 5; i++) ...[
            tile(),
            if (i < 4) const Divider(height: 1),
          ],
        ],
      ),
    );
  }
}

class NotificationsSheet extends StatelessWidget {
  const NotificationsSheet({super.key});

  static Future<void> show(BuildContext context) {
    // Opening the inbox reads fresh history once (coalesced), not only what push
    // delivered while the app was open.
    final user = context.read<AuthController>().user;
    if (user != null) {
      context.read<NotificationController>().refresh(user.id);
    }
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
    final user = authCtrl.user;
    if (user == null) {
      return Material(
        color: AppColors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        clipBehavior: Clip.antiAlias,
        child: const Padding(
          padding: EdgeInsets.all(24),
          child: Center(
            child: Text(
              'Vui lòng đăng nhập để xem thông báo',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
            ),
          ),
        ),
      );
    }
    final userId = user.id;

    return Material(
      color: AppColors.surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: Container(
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

          // Permission banner if push notification is not enabled
          Consumer<NotificationController>(
            builder: (context, ctrl, _) {
              if (ctrl.isPushPermissionGranted) return const SizedBox.shrink();
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.notifications_active_outlined, color: AppColors.primary, size: 22),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Bật thông báo đẩy',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            'Nhận cảnh báo chi tiêu tức thì trên trình duyệt.',
                            style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: () => ctrl.requestPushPermission(userId),
                      child: const Text('Bật', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
              );
            },
          ),

          Expanded(
            child: Consumer<NotificationController>(
              builder: (context, ctrl, _) {
                if (ctrl.isLoading && ctrl.notifications.isEmpty) {
                  return const _NotificationSkeleton();
                }
                if (ctrl.errorMessage != null && ctrl.notifications.isEmpty) {
                  return EmptyState(
                    icon: Icons.cloud_off_outlined,
                    title: 'Không tải được thông báo',
                    subtitle: 'Kiểm tra kết nối rồi thử lại.',
                    actionLabel: 'Tải lại',
                    onAction: () => ctrl.refresh(userId),
                  );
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
                    return _NotificationTile(
                      item: item,
                      onRead: () {
                        if (item.id != null) ctrl.markAsRead(item.id!);
                        if ((item.rawType ?? '').startsWith('FRIEND_GROUP')) {
                          // Friend groups have no id column in a notification:
                          // open the groups list (navigation only).
                          final root = Navigator.of(context, rootNavigator: true);
                          Navigator.of(context).pop();
                          root.pushNamed(AppRoutes.trips);
                          return;
                        }
                        if (item.budgetId != null ||
                            item.groupBudgetId != null ||
                            item.paymentId != null ||
                            item.offsetProposalId != null ||
                            item.tripId != null) {
                          // Resolve the REAL target for the current account
                          // (navigation only; never replays a mutation).
                          final root = Navigator.of(context, rootNavigator: true);
                          final target = root.context;
                          Navigator.of(context).pop();
                          openNotificationTarget(
                            target,
                            tripId: item.tripId,
                            groupBudgetId: item.groupBudgetId,
                            budgetId: item.budgetId,
                            paymentId: item.paymentId,
                            offsetProposalId: item.offsetProposalId,
                          );
                        }
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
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
