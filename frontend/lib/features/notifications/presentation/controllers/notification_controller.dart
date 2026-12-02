import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../../core/services/push_notification_service.dart';
import '../../../../domain/entities/notification_item.dart';
import '../../../../domain/repos/notification_repo.dart';

class NotificationController extends ChangeNotifier {
  final NotificationRepo _repo;
  final PushNotificationService? _pushService;

  StreamSubscription<NotificationItem>? _pushSubscription;

  NotificationController(this._repo, [this._pushService]) {
    _initPushListener();
  }

  List<NotificationItem> _notifications = [];
  int _unreadCount = 0;
  bool _isLoading = false;
  bool _isLoaded = false;
  String? _errorMessage;
  int? _currentUserId;
  bool _isPushPermissionGranted = false;

  /// Race-condition guard: increments on every new fetch or clear request.
  /// Asynchronous responses with an outdated requestId are discarded immediately.
  int _activeRequestId = 0;

  /// Completes when the read in flight finishes (any outcome). A non-forced
  /// [load] for the same account joins it instead of sending a second read.
  Completer<void>? _readDone;

  List<NotificationItem> get notifications => List.unmodifiable(_notifications);
  int get unreadCount => _unreadCount;
  bool get isLoading => _isLoading;
  bool get isLoaded => _isLoaded;

  /// First read for this account: nothing authoritative is known yet.
  bool get isInitialLoading => _isLoading && !_isLoaded;

  /// Background refresh: authoritative data is already shown and stays visible
  /// (never replaced by a loading state, never another account's data).
  bool get isRefreshing => _isLoading && _isLoaded;

  /// The last read failed. With [isLoaded] true the previous authoritative list
  /// is still displayed; with it false there is nothing to show but the error.
  bool get hasLoadError => _errorMessage != null;
  String? get errorMessage => _errorMessage;
  int? get currentUserId => _currentUserId;
  bool get isPushPermissionGranted => _isPushPermissionGranted;

  void _initPushListener() {
    _pushSubscription = _pushService?.onForegroundNotification.listen((item) {
      addForegroundNotification(item);
    });
  }

  /// Load notification history and unread count from repository.
  /// Discards stale asynchronous responses if user switched or logged out in the interim.
  Future<void> load(int userId, {bool force = false}) async {
    // If already loaded for this user and not currently loading, skip redundant
    // reload (an explicit refresh passes [force]).
    if (!force && _currentUserId == userId && _isLoaded && !_isLoading) {
      return;
    }
    // One fresh read at a time for the same account (coalesced).
    if (force && _currentUserId == userId && _isLoading) return;
    // A non-forced caller (e.g. the Home page asking again at start-up) joins
    // the read already in flight for this account: no duplicate request.
    if (!force && _currentUserId == userId && _isLoading) {
      final running = _readDone;
      if (running != null) return running.future;
    }

    // Account switch or initial load: wipe immediately to prevent old data visibility
    if (_currentUserId != userId) {
      _notifications = [];
      _unreadCount = 0;
      _isLoaded = false;
    }

    _currentUserId = userId;
    _isLoading = true;
    _errorMessage = null;
    final int requestId = ++_activeRequestId;
    final done = Completer<void>();
    _readDone = done;
    notifyListeners();

    try {
      // The list and the unread count are independent reads: send both at once.
      final itemsRead = _repo.getNotifications(userId);
      final countRead = _repo
          .getUnreadCount(userId)
          .then<int?>((c) => c, onError: (Object _) => null);
      final items = await itemsRead;
      // The inbox list is the complete history, so if only the count request
      // fails the unread number is derived from that list (not guessed).
      final int? serverCount = await countRead;
      final count = serverCount ?? items.where((n) => !n.isRead).length;

      // Discard stale response if user switched accounts or logged out
      if (_activeRequestId != requestId || _currentUserId != userId) {
        return;
      }

      // Merge any foreground notifications that arrived during the in-flight request
      final Set<int> fetchedIds = items.where((n) => n.id != null).map((n) => n.id!).toSet();
      final List<NotificationItem> pendingForeground = _notifications
          .where((n) => n.id == null || !fetchedIds.contains(n.id))
          .toList();

      _notifications = [...pendingForeground, ...items];
      _notifications.sort((a, b) => b.createdAt.compareTo(a.createdAt));

      // Calculate authoritative unread count (backend count + uncounted pending foreground items)
      final int pendingUnread = pendingForeground.where((n) => !n.isRead).length;
      _unreadCount = count + pendingUnread;
      _isLoaded = true;
    } catch (e) {
      if (_activeRequestId == requestId && _currentUserId == userId) {
        // No raw exception/response text (it may carry server internals).
        _errorMessage = 'Không thể tải thông báo. Vui lòng thử lại.';
      }
    } finally {
      if (_activeRequestId == requestId && _currentUserId == userId) {
        _isLoading = false;
        notifyListeners();
      }
      if (!done.isCompleted) done.complete();
    }
  }

  /// Bounded fresh fetch of the inbox history and unread count: used when the
  /// inbox opens and on an explicit refresh. Push is only a prompt to refresh,
  /// not the only source of history.
  Future<void> refresh(int userId) => load(userId, force: true);

  /// Refresh unread count independently (e.g. after transaction mutation).
  /// Safe against race conditions and account switches.
  Future<void> refreshUnreadCount(int userId) async {
    if (_currentUserId != userId) return;
    final int requestId = _activeRequestId;

    try {
      final count = await _repo.getUnreadCount(userId);
      if (_activeRequestId != requestId || _currentUserId != userId) {
        return;
      }

      final int pendingUnread = _notifications
          .where((n) => n.id == null && !n.isRead)
          .length;
      _unreadCount = count + pendingUnread;
      notifyListeners();
    } catch (_) {
      // Non-critical, ignore silent failures
    }
  }

  /// Mark a single notification as read.
  Future<void> markAsRead(int notificationId) async {
    final actor = _currentUserId;
    if (actor == null) return; // no current account: no mutation
    final generation = _activeRequestId;
    try {
      await _repo.markAsRead(notificationId);
      if (_currentUserId != actor || _activeRequestId != generation) return;
      final idx = _notifications.indexWhere((n) => n.id == notificationId);
      if (idx != -1) {
        _notifications[idx] = _notifications[idx].copyWith(isRead: true);
        _unreadCount = _notifications.where((n) => !n.isRead).length;
        notifyListeners();
      }
    } catch (e) {
      if (_currentUserId != actor || _activeRequestId != generation) return;
      _errorMessage = 'Không thể đánh dấu đã đọc. Vui lòng thử lại.';
      notifyListeners();
    }
  }

  /// Mark all notifications as read for current user.
  Future<void> markAllAsRead(int userId) async {
    if (_currentUserId != userId) return;
    final generation = _activeRequestId;
    try {
      await _repo.markAllAsRead(userId);
      if (_currentUserId != userId || _activeRequestId != generation) return;
      _notifications = _notifications.map((n) => n.copyWith(isRead: true)).toList();
      _unreadCount = 0;
      notifyListeners();
    } catch (e) {
      if (_currentUserId != userId || _activeRequestId != generation) return;
      _errorMessage = 'Không thể đánh dấu tất cả. Vui lòng thử lại.';
      notifyListeners();
    }
  }

  /// Adds a notification received via foreground push stream.
  /// Scoped to the currently active authenticated user and deduplicated by persisted ID.
  void addForegroundNotification(NotificationItem item) {
    if (_currentUserId == null) {
      return;
    }

    // Deduplicate by persisted notification ID
    if (item.id != null && _notifications.any((n) => n.id == item.id)) {
      return;
    }

    _notifications.insert(0, item);
    if (!item.isRead) {
      _unreadCount++;
    }
    notifyListeners();
  }

  /// Request browser/OS push permission and register device with backend.
  Future<bool> requestPushPermission(int userId) async {
    if (_pushService == null) return false;
    final granted = await _pushService.requestPermissionAndRegister(userId);
    _isPushPermissionGranted = granted;
    notifyListeners();
    return granted;
  }

  /// Wipes all notification state immediately on logout or account switch.
  /// Increments [_activeRequestId] so pending in-flight requests are discarded.
  void clear() {
    _activeRequestId++;
    _currentUserId = null;
    _notifications = [];
    _unreadCount = 0;
    _isLoading = false;
    _isLoaded = false;
    _errorMessage = null;
    _isPushPermissionGranted = false;
    _repo.clearSession();
    notifyListeners();
  }

  @override
  void dispose() {
    _pushSubscription?.cancel();
    super.dispose();
  }
}
