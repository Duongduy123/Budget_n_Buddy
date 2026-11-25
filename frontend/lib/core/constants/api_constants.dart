import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;

class ApiConstants {
  ApiConstants._();

  /// Default port for Spring Boot backend
  static const int port = 8081;

  /// Determine host based on running platform
  static String get defaultHost {
    if (kIsWeb) {
      return 'localhost';
    }
    try {
      if (Platform.isAndroid) {
        // Android emulator maps 10.0.2.2 to host's 127.0.0.1
        return '10.0.2.2';
      }
    } catch (_) {
      // Fallback if platform check is unsupported
    }
    return 'localhost';
  }

  /// Base URL of the Budget&Buddy Java Backend API
  static String get baseUrl => 'http://$defaultHost:$port/api';

  /// Endpoints
  static String get health => '$baseUrl/health';
  static String get authLogin => '$baseUrl/auth/login';
  static String get authRegister => '$baseUrl/auth/register';
  static String get authLogout => '$baseUrl/auth/logout';
  static String get authMe => '$baseUrl/auth/me';
  static String get transactions => '$baseUrl/transactions';
  static String get budgets => '$baseUrl/budgets';
  static String get categories => '$baseUrl/categories';
  static String get trips => '$baseUrl/trips';
  static String get templates => '$baseUrl/templates';
  static String get parseExpenses => '$baseUrl/expenses/parse';
  static String get parseExpenseImage => '$baseUrl/expenses/parse-image';

  /// Notification endpoints (Slice 4E.1 & 4E.3)
  static String get notifications => '$baseUrl/notifications';
  static String get notificationsUnreadCount =>
      '$baseUrl/notifications/unread-count';
  static String notificationRead(int id) => '$baseUrl/notifications/$id/read';
  static String get notificationsReadAll => '$baseUrl/notifications/read-all';

  /// Push Subscription endpoints (Slice 4E.2 & 4E.2C)
  static String get pushSubscriptions => '$baseUrl/push-subscriptions';
  static String pushSubscription(int id) => '$baseUrl/push-subscriptions/$id';

  /// AI Mascot Buddy Endpoints
  static String get aiBuddyChat => '$baseUrl/ai/buddy/chat';
  static String get aiBuddyExecuteAction => '$baseUrl/ai/buddy/execute-action';
  static String get aiBuddyPlans => '$baseUrl/ai/buddy/plans';

  /// Network timeout
  static const Duration timeout = Duration(seconds: 5);
}
