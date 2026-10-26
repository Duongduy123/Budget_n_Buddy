import 'package:flutter/foundation.dart';
import '../../../../domain/entities/notification_item.dart';
import '../../../../domain/repos/notification_repo.dart';

class NotificationController extends ChangeNotifier {
  final NotificationRepo _repo;

  NotificationController(this._repo);

  List<NotificationItem> _notifications = [];
  int _unreadCount = 0;
  bool _isLoading = false;

  List<NotificationItem> get notifications => _notifications;
  int get unreadCount => _unreadCount;
  bool get isLoading => _isLoading;

  Future<void> load(String userId) async {
    _isLoading = true;
    notifyListeners();
    _notifications = await _repo.getNotifications(userId);
    _unreadCount = await _repo.getUnreadCount(userId);
    _isLoading = false;
    notifyListeners();
  }

  Future<void> markAsRead(String notificationId) async {
    await _repo.markAsRead(notificationId);
    final idx = _notifications.indexWhere((n) => n.id == notificationId);
    if (idx != -1) {
      _notifications[idx] = _notifications[idx].copyWith(isRead: true);
      _unreadCount = _notifications.where((n) => !n.isRead).length;
      notifyListeners();
    }
  }

  Future<void> markAllAsRead(String userId) async {
    await _repo.markAllAsRead(userId);
    _notifications = _notifications.map((n) => n.copyWith(isRead: true)).toList();
    _unreadCount = 0;
    notifyListeners();
  }
}
