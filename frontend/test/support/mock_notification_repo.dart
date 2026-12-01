import 'mock_data.dart';
import 'package:budget_buddy/domain/entities/notification_item.dart';
import 'package:budget_buddy/domain/repos/notification_repo.dart';

/// Mock implementation of NotificationRepo.
/// [MOCK] In-app notifications only. No real push notifications.
class MockNotificationRepo implements NotificationRepo {
  late final List<NotificationItem> _notifications;
  int _nextId = 10;

  MockNotificationRepo() {
    _notifications = List.from(MockData.seedNotifications);
  }

  @override
  Future<List<NotificationItem>> getNotifications(int userId) async {
    return List.from(_notifications)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  @override
  Future<int> getUnreadCount(int userId) async {
    return _notifications.where((n) => !n.isRead).length;
  }

  @override
  Future<void> markAsRead(int notificationId) async {
    final idx = _notifications.indexWhere((n) => n.id == notificationId);
    if (idx != -1) {
      _notifications[idx] = _notifications[idx].copyWith(isRead: true);
    }
  }

  @override
  Future<void> markAllAsRead(int userId) async {
    for (int i = 0; i < _notifications.length; i++) {
      _notifications[i] = _notifications[i].copyWith(isRead: true);
    }
  }

  @override
  Future<void> addNotification(NotificationItem notification) async {
    final n = (notification.id == null || notification.id! <= 0)
        ? notification.copyWith(id: _nextId++)
        : notification;
    _notifications.insert(0, n);
  }

  @override
  void clearSession() {
    _notifications.clear();
  }
}
