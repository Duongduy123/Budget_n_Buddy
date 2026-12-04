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
  /// Optional build-time override, e.g.
  /// `--dart-define=API_BASE_URL=http://127.0.0.1:53784/api`.
  static const String _baseUrlOverride = String.fromEnvironment('API_BASE_URL');

  static String get baseUrl => _baseUrlOverride.isNotEmpty
      ? _baseUrlOverride.replaceAll(RegExp(r'/+$'), '')
      : 'http://$defaultHost:$port/api';

  /// Why a distributable (release-mode) native build must not start, or null when the
  /// configuration is acceptable. A release build must carry an explicit
  /// `--dart-define=API_BASE_URL=https://...`: the development fallback (plain HTTP to
  /// 10.0.2.2/localhost) is never shipped. Debug/profile builds are not restricted.
  static String? get releaseConfigurationProblem {
    final url = _baseUrlOverride.trim();
    if (url.isEmpty) {
      return 'API_BASE_URL was not provided at build time (--dart-define=API_BASE_URL=https://<host>/api).';
    }
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      return 'API_BASE_URL must be an https:// URL for a release build.';
    }
    return null;
  }

  /// Endpoints
  static String get health => '$baseUrl/health';
  /// Friend groups: a group of people that holds many events.
  static String get friendGroups => '$baseUrl/groups';
  static String get authLogin => '$baseUrl/auth/login';
  static String get authRegister => '$baseUrl/auth/register';
  static String get authLogout => '$baseUrl/auth/logout';
  static String get authMe => '$baseUrl/auth/me';

  /// Current-user avatar (`POST` multipart part `file`, `DELETE` to remove).
  static String get authMeAvatar => '$baseUrl/auth/me/avatar';
  static String get transactions => '$baseUrl/transactions';
  static String get transactionsAnalytics => '$baseUrl/transactions/analytics';
  static String get budgets => '$baseUrl/budgets';
  static String get categories => '$baseUrl/categories';
  static String get trips => '$baseUrl/trips';
  static String get events => '$baseUrl/events';
  static String eventMemberSummary(int id) =>
      '$baseUrl/events/$id/members/summary';
  static String eventTransactions(int id) => '$baseUrl/events/$id/transactions';
  /// Canonical GroupBudget API (standalone groups and Event groups).
  static String get groupBudgets => '$baseUrl/group-budgets';
  static String groupBudget(int id) => '$baseUrl/group-budgets/$id';
  static String groupBudgetMembers(int id) =>
      '$baseUrl/group-budgets/$id/members';
  static String groupBudgetMember(int id, int userId) =>
      '$baseUrl/group-budgets/$id/members/$userId';
  static String groupBudgetLeave(int id) => '$baseUrl/group-budgets/$id/leave';
  static String groupBudgetTransfer(int id) =>
      '$baseUrl/group-budgets/$id/transfer-ownership';
  static String groupBudgetLimit(int id) => '$baseUrl/group-budgets/$id/budget';
  static String groupBudgetCategories(int id) =>
      '$baseUrl/group-budgets/$id/budget/categories';
  static String groupBudgetTransactions(int id) =>
      '$baseUrl/group-budgets/$id/transactions';
  static String groupBudgetMemberSummary(int id) =>
      '$baseUrl/group-budgets/$id/members/summary';
  static String groupBudgetSummary(int groupBudgetId) =>
      '$baseUrl/group-budgets/$groupBudgetId/summary';
  static String groupTransactionSplits(int groupBudgetId, int transactionId) =>
      '$baseUrl/group-budgets/$groupBudgetId/transactions/$transactionId/splits';
  static String eventSettle(int id) => '$baseUrl/events/$id/settle';
  static String get wallets => '$baseUrl/wallets';
  static String wallet(int id) => '$baseUrl/wallets/$id';
  static String walletSync(int id) => '$baseUrl/wallets/$id/sync';
  static String get walletTransfer => '$baseUrl/wallets/transfer';

  /// Debts, member payments and receipts (actor = authenticated user).
  static String get debtsMine => '$baseUrl/debts/mine';

  /// Personal finance statistics (`?year=YYYY&month=M`, actor = authenticated user).
  static String get financeStatistics => '$baseUrl/finance/statistics';
  static String debtPayments(int id) => '$baseUrl/debts/$id/payments';
  static String debtReceivingWallet(int id) =>
      '$baseUrl/debts/$id/receiving-wallet';
  static String get walletTransfers => '$baseUrl/wallet-transfers';
  static String get walletTransferRecipient =>
      '$baseUrl/wallet-transfers/recipient';
  static String walletTransferByKey(String key) =>
      '$baseUrl/wallet-transfers/by-request-key/${Uri.encodeComponent(key)}';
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
  static String get aiBuddyRecommendActivities =>
      '$baseUrl/ai/buddy/recommend-activities';
  static String get aiBuddyExecuteAction => '$baseUrl/ai/buddy/execute-action';
  static String get aiBuddyPlans => '$baseUrl/ai/buddy/plans';

  /// Network timeout
  static const Duration timeout = Duration(seconds: 5);
}
