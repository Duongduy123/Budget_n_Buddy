import '../entities/notification_item.dart';

abstract class NotificationRepo {
  Future<List<NotificationItem>> getNotifications(String userId);
  Future<int> getUnreadCount(String userId);
  Future<void> markAsRead(String notificationId);
  Future<void> markAllAsRead(String userId);
  Future<void> addNotification(NotificationItem notification);
}
