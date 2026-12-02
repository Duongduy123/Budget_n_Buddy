import '../../core/constants/api_constants.dart';
import '../../core/services/api_client.dart';
import '../../core/utils/api_fields.dart';
import '../../domain/entities/notification_item.dart';
import '../../domain/repos/notification_repo.dart';

/// Real REST API implementation of [NotificationRepo] communicating
/// with the Spring Boot backend notifications endpoints.
class ApiNotificationRepo implements NotificationRepo {
  final ApiClient _client;
  int? _activeUserId;
  final Map<int, List<NotificationItem>> _userForegroundNotifications = {};

  ApiNotificationRepo({ApiClient? client}) : _client = client ?? ApiClient();

  @override
  void clearSession() {
    _activeUserId = null;
    _userForegroundNotifications.clear();
  }

  @override
  Future<List<NotificationItem>> getNotifications(int userId) async {
    _activeUserId = userId;
    try {
      final dynamic response = await _client.get(ApiConstants.notifications);
      if (response == null || response is! List) {
        final locals = _userForegroundNotifications[userId] ?? [];
        return List.unmodifiable(locals);
      }

      final List<NotificationItem> items = response
          .map((item) => NotificationItem.fromJson(item as Map<String, dynamic>))
          .toList();

      // Merge optimistic foreground notifications for this specific user
      final userLocals = _userForegroundNotifications[userId] ?? [];
      for (final local in userLocals) {
        if (!items.any((n) => n.id != null && n.id == local.id)) {
          items.insert(0, local);
        }
      }

      // Sort descending by creation date
      items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return items;
    } catch (e) {
      final userLocals = _userForegroundNotifications[userId] ?? [];
      if (userLocals.isNotEmpty) {
        return List.unmodifiable(userLocals);
      }
      rethrow;
    }
  }

  @override
  Future<int> getUnreadCount(int userId) async {
    final dynamic response = await _client.get(ApiConstants.notificationsUnreadCount);
    if (response is Map<String, dynamic>) {
      final count = response['unreadCount'];
      if (count is int && count >= 0) return count;
      if (count is num && count >= 0 && count == count.truncate()) {
        return count.toInt();
      }
    }
    // An unreadable count is an error, never a fabricated zero.
    throw const ApiDataException('unread count: expected {"unreadCount": n}');
  }

  @override
  Future<void> markAsRead(int notificationId) async {
    await _client.patch(ApiConstants.notificationRead(notificationId));

    // Also update local list if present
    if (_activeUserId != null) {
      final userLocals = _userForegroundNotifications[_activeUserId!] ?? [];
      final idx = userLocals.indexWhere((n) => n.id == notificationId);
      if (idx != -1) {
        userLocals[idx] = userLocals[idx].copyWith(isRead: true);
      }
    }
  }

  @override
  Future<void> markAllAsRead(int userId) async {
    await _client.patch(ApiConstants.notificationsReadAll);

    final userLocals = _userForegroundNotifications[userId] ?? [];
    for (int i = 0; i < userLocals.length; i++) {
      userLocals[i] = userLocals[i].copyWith(isRead: true);
    }
  }

  @override
  Future<void> addNotification(NotificationItem notification) async {
    final targetUser = _activeUserId;
    if (targetUser != null) {
      _userForegroundNotifications.putIfAbsent(targetUser, () => []).insert(0, notification);
    }
  }
}
