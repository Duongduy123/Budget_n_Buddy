import '../entities/notification_item.dart';

abstract class NotificationRepo {
  Future<List<NotificationItem>> getNotifications(int userId);
  Future<int> getUnreadCount(int userId);
  Future<void> markAsRead(int notificationId);
  Future<void> markAllAsRead(int userId);
  Future<void> addNotification(NotificationItem notification);
  void clearSession() {}
}
