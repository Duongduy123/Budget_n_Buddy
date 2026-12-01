import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../features/budgets/presentation/controllers/budget_controller.dart';
import '../../features/dashboard/presentation/controllers/dashboard_controller.dart';
import '../../features/finance/presentation/controllers/finance_statistics_controller.dart';
import '../../features/notifications/presentation/controllers/notification_controller.dart';
import '../../features/payments/presentation/controllers/payment_controller.dart';
import '../../features/trips/presentation/controllers/trip_controller.dart';
import '../../features/wallets/presentation/controllers/wallet_controller.dart';

/// Re-reads (GET only) every current-account source a CONFIRMED expense change
/// can affect: the month summary / chart, wallet balances, the budget progress
/// and the notification badge. Each source is read exactly once per change.
///
/// A failed read never undoes or re-opens the confirmed write: [afterExpenseChange]
/// only reports whether every read succeeded, so the caller can say "saved,
/// but the numbers could not be refreshed" and offer a READ-ONLY retry (call it
/// again). It never sends a write.
class FinancialRefresh {
  FinancialRefresh._();

  static T? _maybe<T>(BuildContext context) {
    try {
      return Provider.of<T>(context, listen: false);
    } catch (_) {
      return null;
    }
  }

  /// True when every refresh read succeeded.
  static Future<bool> afterExpenseChange(
    BuildContext context,
    int userId,
  ) async {
    final dash = _maybe<DashboardController>(context);
    final wallets = _maybe<WalletController>(context);
    final budgets = _maybe<BudgetController>(context);
    final notifs = _maybe<NotificationController>(context);
    final trips = _maybe<TripController>(context);
    final pay = _maybe<PaymentController>(context);
    final stats = _maybe<FinanceStatisticsController>(context);
    // Event spending summaries are re-read lazily where visible; debts (which an
    // Event expense creates or changes) only if the debts were already loaded.
    trips?.invalidateSummaries();
    await Future.wait<void>([
      if (pay != null && pay.debtsLoaded) pay.refresh(),
      // Gross recorded expenses / debts changed: no-op until the statistics
      // were loaded for this account (the page loads them when opened).
      if (stats != null && stats.currentUserId == userId) stats.refresh(),
      if (dash != null) dash.load(userId),
      if (wallets != null) wallets.loadWallets(userId),
      if (budgets != null) budgets.refreshProgress(userId),
      if (notifs != null) notifs.refreshUnreadCount(userId),
    ]);
    return (dash == null || dash.state != LoadState.error) &&
        (wallets == null || wallets.error == null) &&
        (budgets == null || budgets.errorMessage == null);
  }

  /// Snack bar for a confirmed write whose follow-up reads failed. "Tải lại"
  /// repeats the reads only.
  static void showRefreshWarning(
    BuildContext context,
    int userId, {
    String saved = 'Đã lưu',
  }) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      SnackBar(
        content: Text('$saved, nhưng chưa làm mới được số liệu.'),
        action: SnackBarAction(
          label: 'Tải lại',
          onPressed: () => afterExpenseChange(context, userId),
        ),
      ),
    );
  }
}
