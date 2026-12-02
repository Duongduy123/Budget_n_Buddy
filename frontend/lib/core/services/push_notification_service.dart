import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import '../config/firebase_config_options.dart';
import '../constants/api_constants.dart';
import '../services/api_client.dart';
import '../../domain/entities/notification_item.dart';

typedef NotificationNavigationHandler = void Function(String route, Map<String, dynamic> arguments);

/// Outcome of attempting to unregister an FCM device token.
enum UnregisterTokenStatus {
  /// Token could not be retrieved from cache or Firebase provider.
  tokenUnavailable,

  /// Token was resolved and remote backend DELETE succeeded.
  deleteSucceeded,

  /// Token was resolved, but remote backend DELETE returned an error or network failed.
  deleteFailed,

  /// Token was resolved, but remote backend DELETE timed out (unknown remote outcome).
  deleteUnknown,
}

/// Rich result preserving the resolved token and the precise revocation outcome.
class UnregisterDeviceResult {
  final String? token;
  final UnregisterTokenStatus status;

  const UnregisterDeviceResult({
    required this.token,
    required this.status,
  });

  bool get isRemoteSuccess => status == UnregisterTokenStatus.deleteSucceeded;

  @override
  bool operator ==(Object other) {
    if (other is bool) {
      return isRemoteSuccess == other;
    }
    return identical(this, other) ||
        (other is UnregisterDeviceResult &&
            other.token == token &&
            other.status == status);
  }

  @override
  int get hashCode => Object.hash(token, status);

  @override
  String toString() => 'UnregisterDeviceResult(token: $token, status: $status)';
}

/// Core service managing Firebase Cloud Messaging registration,
/// token synchronization with the Spring Boot backend, and foreground/background handling.
class PushNotificationService {
  final ApiClient _apiClient;
  final StreamController<NotificationItem> _foregroundMessageController =
      StreamController<NotificationItem>.broadcast();

  bool _isInitialized = false;
  bool _isAvailable = false;
  String? _lastRegisteredToken;
  String? _lastResolvedToken;
  int? _lastRegisteredUserId;
  NotificationNavigationHandler? onNavigate;

  PushNotificationService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient();

  Stream<NotificationItem> get onForegroundNotification =>
      _foregroundMessageController.stream;

  bool get isInitialized => _isInitialized;
  bool get isAvailable => _isAvailable;
  String? get currentToken => _lastRegisteredToken;
  String? get lastResolvedToken => _lastResolvedToken;

  @visibleForTesting
  void setAvailableForTesting(bool available) {
    _isAvailable = available;
    _isInitialized = true;
  }

  @visibleForTesting
  Future<String?> Function()? tokenAcquirerForTesting;

  @visibleForTesting
  Future<void> Function()? tokenDeleterForTesting;

  /// Whether current platform is supported by FlutterFire messaging
  bool get isPlatformSupported {
    return kIsWeb ||
        defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  /// Safe, non-blocking initialization of Firebase.
  /// Skips on unsupported platforms (Windows desktop, etc.) without throwing errors.
  Future<void> initialize() async {
    if (_isInitialized) return;

    if (!isPlatformSupported) {
      debugPrint('[FCM] Push notifications not supported on $defaultTargetPlatform. Skipping.');
      _isInitialized = true;
      _isAvailable = false;
      return;
    }

    if (!FirebaseConfigOptions.isConfigured) {
      debugPrint('[FCM] Firebase configuration is incomplete or missing. Push notifications disabled.');
      _isInitialized = true;
      _isAvailable = false;
      return;
    }

    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(options: FirebaseConfigOptions.currentPlatform);
      }
      _isAvailable = true;
      _isInitialized = true;

      // 1. Listen for foreground push messages
      FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

      // 2. Listen for notification click when app is opened from background
      FirebaseMessaging.onMessageOpenedApp.listen(_handleNotificationClick);

      // 3. Check if app was opened directly from a terminated notification
      final initialMessage = await FirebaseMessaging.instance.getInitialMessage();
      if (initialMessage != null) {
        _handleNotificationClick(initialMessage);
      }

      // 4. Token refresh listener
      // ignore: deprecated_member_use
      FirebaseMessaging.instance.onTokenRefresh.listen((newToken) {
        debugPrint('[FCM] Token refreshed by provider.');
        _lastRegisteredToken = null; // force re-sync
        if (_lastRegisteredUserId != null) {
          syncTokenWithBackend(userId: _lastRegisteredUserId!, tokenOverride: newToken);
        }
      });

      debugPrint('[FCM] Firebase Messaging initialized successfully.');
    } catch (e) {
      debugPrint('[FCM] Firebase initialization skipped or failed: $e');
      _isInitialized = true;
      _isAvailable = false;
    }
  }

  /// Explicit user-prompted permission request.
  /// Never call this automatically on cold start.
  Future<bool> requestPermissionAndRegister(int userId) async {
    if (!_isInitialized) {
      await initialize();
    }
    if (!_isAvailable) {
      debugPrint('[FCM] FCM service is unavailable.');
      return false;
    }

    try {
      final settings = await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );

      final isGranted = settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;

      if (isGranted) {
        debugPrint('[FCM] Push notification permission granted.');
        await syncTokenWithBackend(userId: userId);
        return true;
      } else {
        debugPrint('[FCM] Push notification permission denied.');
        return false;
      }
    } catch (e) {
      debugPrint('[FCM] Error requesting push permission: $e');
      return false;
    }
  }

  /// Internal helper to acquire FCM registration token.
  Future<String?> _acquireFcmToken() async {
    if (tokenAcquirerForTesting != null) {
      return await tokenAcquirerForTesting!();
    }
    String? swScriptPath;
    if (kIsWeb && FirebaseConfigOptions.isConfigured) {
      swScriptPath = 'firebase-messaging-sw.js?'
          'apiKey=${Uri.encodeQueryComponent(FirebaseConfigOptions.apiKey)}&'
          'projectId=${Uri.encodeQueryComponent(FirebaseConfigOptions.projectId)}&'
          'messagingSenderId=${Uri.encodeQueryComponent(FirebaseConfigOptions.messagingSenderId)}&'
          'appId=${Uri.encodeQueryComponent(FirebaseConfigOptions.appId)}';
    }

    // ignore: deprecated_member_use
    return await FirebaseMessaging.instance.getToken(
      vapidKey: FirebaseConfigOptions.vapidKey.isNotEmpty ? FirebaseConfigOptions.vapidKey : null,
      serviceWorkerScriptPath: swScriptPath,
    );
  }

  /// Internal helper to delete FCM registration token from client device.
  Future<void> _deleteFcmToken() async {
    if (tokenDeleterForTesting != null) {
      await tokenDeleterForTesting!();
      return;
    }
    // ignore: deprecated_member_use
    await FirebaseMessaging.instance.deleteToken().timeout(const Duration(seconds: 2));
  }

  /// Synchronize FCM token with Spring Boot backend via POST /api/push-subscriptions.
  /// Deduplicates calls to prevent unnecessary duplicate network registration.
  /// Automatically handles and recovers from HTTP 409 stale-token conflicts across accounts.
  Future<bool> syncTokenWithBackend({
    required int userId,
    String? tokenOverride,
  }) async {
    if (!_isAvailable) return false;
    if (_apiClient.authToken == null) {
      debugPrint('[FCM] Skipping token sync: user is not authenticated.');
      return false;
    }

    try {
      final token = tokenOverride ?? await _acquireFcmToken();

      if (token == null || token.isEmpty) {
        debugPrint('[FCM] Unable to retrieve FCM token.');
        return false;
      }
      _lastResolvedToken = token;

      // Avoid redundant registration if user and token haven't changed
      if (_lastRegisteredToken == token && _lastRegisteredUserId == userId) {
        debugPrint('[FCM] Device token is already synchronized for user $userId.');
        return true;
      }

      final deviceType = _resolveDeviceType();
      final body = {
        'token': token,
        'deviceType': deviceType,
        'userAgent': kIsWeb ? 'Flutter Web / Browser' : 'Flutter Mobile ($defaultTargetPlatform)',
      };

      try {
        await _apiClient.post(ApiConstants.pushSubscriptions, body: body);
        _lastRegisteredToken = token;
        _lastRegisteredUserId = userId;
        _lastResolvedToken = token;
        debugPrint('[FCM] Successfully registered device subscription with backend for user $userId.');
        return true;
      } catch (e) {
        // Recovery mechanism for HTTP 409 Conflict:
        // Occurs when this device still holds a token previously registered by another user.
        // Invalidate local token and re-acquire fresh token without taking over another's subscription.
        if (e.toString().contains('409') || e.toString().contains('already registered by another user')) {
          debugPrint('[FCM] Stale token conflict (HTTP 409). Deleting local token and acquiring fresh FCM token.');
          try {
            await _deleteFcmToken();
            final freshToken = await _acquireFcmToken();
            if (freshToken != null && freshToken.isNotEmpty && freshToken != token) {
              final retryBody = {
                'token': freshToken,
                'deviceType': deviceType,
                'userAgent': kIsWeb ? 'Flutter Web / Browser' : 'Flutter Mobile ($defaultTargetPlatform)',
              };
              await _apiClient.post(ApiConstants.pushSubscriptions, body: retryBody);
              _lastRegisteredToken = freshToken;
              _lastRegisteredUserId = userId;
              _lastResolvedToken = freshToken;
              debugPrint('[FCM] Successfully recovered with fresh token for user $userId.');
              return true;
            } else {
              debugPrint('[FCM] Token recovery aborted: acquired token is invalid or identical to conflicting token.');
              return false;
            }
          } catch (recoveryErr) {
            debugPrint('[FCM] Token recovery failed: $recoveryErr');
            return false;
          }
        }
        rethrow;
      }
    } catch (e) {
      debugPrint('[FCM] Failed to sync push subscription with backend: $e');
      return false;
    }
  }

  /// Unregisters the current device on logout or user opt-out.
  /// Explicitly handles network failures and token resolution without throwing unhandled errors.
  /// Resolves the actual token even when un-cached, and returns an UnregisterDeviceResult
  /// that distinguishes token unavailability, success, failure, and timeout (unknown outcome).
  /// Forcibly deletes the local FCM token to guarantee device disassociation across account switches.
  Future<UnregisterDeviceResult> unregisterCurrentDevice({int? userId}) async {
    String? token = _lastRegisteredToken ?? _lastResolvedToken;

    if (_apiClient.authToken != null) {
      if ((token == null || token.isEmpty) && _isAvailable) {
        try {
          token = await _acquireFcmToken();
        } catch (_) {}
      }
    }

    if (token != null && token.isNotEmpty) {
      _lastResolvedToken = token;
    }

    UnregisterTokenStatus status = UnregisterTokenStatus.tokenUnavailable;

    if (_apiClient.authToken != null && token != null && token.isNotEmpty) {
      try {
        final deleteUrl = '${ApiConstants.pushSubscriptions}?token=${Uri.encodeComponent(token)}';
        await _apiClient.delete(deleteUrl).timeout(const Duration(seconds: 3));
        status = UnregisterTokenStatus.deleteSucceeded;
        debugPrint('[FCM] Successfully unregistered device token from backend.');
      } on TimeoutException {
        debugPrint('[FCM] Timeout unregistering token from backend: unknown outcome.');
        status = UnregisterTokenStatus.deleteUnknown;
      } catch (e) {
        debugPrint('[FCM] Error unregistering token from backend: $e');
        status = UnregisterTokenStatus.deleteFailed;
      }
    }

    // Invalidate client token locally on logout
    if (_isAvailable) {
      try {
        await _deleteFcmToken();
        debugPrint('[FCM] Successfully deleted local FCM token from device storage.');
      } catch (e) {
        debugPrint('[FCM] Non-critical: Failed to delete local FCM token: $e');
      }
    }

    // Clear active registered token cache, while _lastResolvedToken remains available
    // for the immediate subsequent authenticated logout request
    _lastRegisteredToken = null;
    _lastRegisteredUserId = null;

    return UnregisterDeviceResult(token: token, status: status);
  }

  /// Clear in-memory token association on logout.
  void clearSession() {
    _lastRegisteredToken = null;
    _lastRegisteredUserId = null;
    _lastResolvedToken = null;
  }

  void _handleForegroundMessage(RemoteMessage message) {
    debugPrint('[FCM] Foreground push message received: ${message.messageId}');
    final item = parseRemoteMessage(message);
    _foregroundMessageController.add(item);
  }

  void _handleNotificationClick(RemoteMessage message) {
    debugPrint('[FCM] User clicked notification: ${message.messageId}');
    final data = message.data;

    if (onNavigate == null) return;

    if (data.containsKey('budgetId') && data['budgetId'] != null) {
      onNavigate!('/home', {'tab': 'budgets', 'budgetId': data['budgetId']});
    } else if ((data.containsKey('tripId') && data['tripId'] != null) ||
               (data.containsKey('groupBudgetId') && data['groupBudgetId'] != null)) {
      onNavigate!('/trips', {
        'tripId': data['tripId'],
        'groupBudgetId': data['groupBudgetId'],
      });
    } else if (data.containsKey('paymentId') && data['paymentId'] != null) {
      // Payment/settlement notification: opens the own debts and receipts.
      onNavigate!('/trips', {'paymentId': data['paymentId']});
    } else {
      onNavigate!('/notifications', {});
    }
  }

  /// Converts an incoming FCM [RemoteMessage] to a domain [NotificationItem].
  static NotificationItem parseRemoteMessage(RemoteMessage message) {
    final data = message.data;
    final notification = message.notification;

    final title = notification?.title ?? data['title'] ?? 'Budget Alert';
    final body = notification?.body ?? data['body'] ?? data['message'] ?? '';

    int? parseInt(dynamic val) {
      if (val == null) return null;
      if (val is num) return val.toInt();
      return int.tryParse(val.toString());
    }

    final id = parseInt(data['id']);
    final budgetId = parseInt(data['budgetId']);
    final groupBudgetId = parseInt(data['groupBudgetId']);
    final tripId = parseInt(data['tripId']);
    final paymentId = parseInt(data['paymentId']);
    final categoryId = parseInt(data['categoryId']);
    final observedAmount = parseInt(data['observedAmount']);
    final thresholdAmount = parseInt(data['thresholdAmount']);
    final rawType = data['notificationType'] ?? data['type'] ?? 'BUDGET_EXCEEDED';

    NotificationType determinedType = NotificationType.system;
    final typeUpper = rawType.toString().toUpperCase();
    if (typeUpper.contains('BUDGET') || typeUpper.contains('OVERRUN') || typeUpper.contains('ALERT')) {
      determinedType = NotificationType.budgetAlert;
    } else if (typeUpper.contains('MONTHLY')) {
      determinedType = NotificationType.monthlySummary;
    } else if (typeUpper.contains('TRIP')) {
      determinedType = NotificationType.tripUpdate;
    }

    DateTime created;
    try {
      final rawCreated = data['createdAt'];
      created = rawCreated != null ? DateTime.parse(rawCreated.toString()).toLocal() : DateTime.now();
    } catch (_) {
      created = DateTime.now();
    }

    return NotificationItem(
      id: id,
      title: title,
      message: body,
      createdAt: created,
      isRead: false,
      type: determinedType,
      budgetId: budgetId,
      groupBudgetId: groupBudgetId,
      tripId: tripId,
      paymentId: paymentId,
      categoryId: categoryId,
      observedAmount: observedAmount,
      thresholdAmount: thresholdAmount,
      rawType: rawType.toString(),
    );
  }

  String _resolveDeviceType() {
    if (kIsWeb) return 'WEB';
    if (defaultTargetPlatform == TargetPlatform.android) return 'ANDROID';
    if (defaultTargetPlatform == TargetPlatform.iOS) return 'IOS';
    return 'WEB';
  }

  void dispose() {
    _foregroundMessageController.close();
  }
}
