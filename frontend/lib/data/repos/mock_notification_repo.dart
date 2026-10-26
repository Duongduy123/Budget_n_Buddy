import 'package:uuid/uuid.dart';
import '../../core/mock_data.dart';
import '../../domain/entities/notification_item.dart';
import '../../domain/repos/notification_repo.dart';

/// Mock implementation of NotificationRepo.
/// [MOCK] In-app notifications only. No real push notifications.
class MockNotificationRepo implements NotificationRepo {
  static const _uuid = Uuid();

  late final List<NotificationItem> _notifications;

  MockNotificationRepo() {
    _notifications = List.from(MockData.seedNotifications);
  }

  @override
  Future<List<NotificationItem>> getNotifications(String userId) async {
    return List.from(_notifications)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  @override
  Future<int> getUnreadCount(String userId) async {
    return _notifications.where((n) => !n.isRead).length;
  }

  @override
  Future<void> markAsRead(String notificationId) async {
    final idx = _notifications.indexWhere((n) => n.id == notificationId);
    if (idx != -1) {
      _notifications[idx] = _notifications[idx].copyWith(isRead: true);
    }
  }

  @override
  Future<void> markAllAsRead(String userId) async {
    for (int i = 0; i < _notifications.length; i++) {
      _notifications[i] = _notifications[i].copyWith(isRead: true);
    }
  }

  @override
  Future<void> addNotification(NotificationItem notification) async {
    final n = notification.id.isEmpty
        ? notification.copyWith(id: _uuid.v4())
        : notification;
    _notifications.insert(0, n);
  }
}
