import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../auth/presentation/controllers/auth_controller.dart';
import '../../budgets/presentation/controllers/budget_controller.dart';
import '../../budgets/presentation/pages/budgets_page.dart';
import '../../groups/presentation/controllers/group_budget_controller.dart';
import '../../payments/presentation/controllers/payment_controller.dart';
import '../../payments/presentation/pages/debts_page.dart';
import '../../trips/presentation/controllers/trip_controller.dart';
import '../../trips/presentation/pages/trip_detail_page.dart';

/// Opens the REAL resource a notification points at, resolved against the
/// current account's credentials and data. It only navigates: opening a target
/// never sends or replays a mutation.
///
/// * `tripId` is an Event id and opens that Event (the page itself reports a
///   forbidden or missing Event).
/// * `groupBudgetId` is a DIFFERENT id namespace: it is never used as an Event
///   id. It resolves only through a confirmed association (an Event of this
///   account carrying that groupBudgetId, or an own debt in that group);
///   otherwise the target is shown as unavailable.
/// * `paymentId` opens the own debts and receipts screen.
/// * `budgetId` opens the budget screen on that budget's month when this
///   account's budget list contains it; otherwise unavailable.
Future<void> openNotificationTarget(
  BuildContext context, {
  int? tripId,
  int? groupBudgetId,
  int? budgetId,
  int? paymentId,
  int? offsetProposalId,
}) async {
  final nav = Navigator.of(context);
  final user = context.read<AuthController>().user;
  if (user == null) return;

  Future<void> unavailable(String why) => nav.push(
    MaterialPageRoute(builder: (_) => NotificationTargetUnavailablePage(why)),
  );

  if (tripId != null && tripId > 0) {
    await nav.push(
      MaterialPageRoute(builder: (_) => TripDetailPage(tripId: tripId)),
    );
    return;
  }
  if ((paymentId != null && paymentId > 0) ||
      (offsetProposalId != null && offsetProposalId > 0)) {
    // A payment or debt-offset notification opens the own debts/receipts
    // screen (the lists are loaded from the server there); no id is guessed.
    await nav.push(MaterialPageRoute(builder: (_) => const DebtsPage()));
    return;
  }
  // A load below may complete after the account changed: never open (or
  // report on) another account's resources.
  bool sameAccount() =>
      context.mounted && context.read<AuthController>().user?.id == user.id;

  if (groupBudgetId != null && groupBudgetId > 0) {
    // A cold start (push click before the lists were read) must not look like
    // "unavailable": read the account's Event and group lists first.
    final tripCtrl = context.read<TripController>();
    if (!tripCtrl.isLoaded) await tripCtrl.load(user.id);
    if (!context.mounted || !sameAccount()) return;
    final trips = tripCtrl.trips;
    for (final t in trips) {
      if (t.groupBudgetId == groupBudgetId && t.id != null) {
        await nav.push(
          MaterialPageRoute(builder: (_) => TripDetailPage(tripId: t.id!)),
        );
        return;
      }
    }
    // A standalone group of this account opens its own workspace (by the
    // canonical group id; never as an Event).
    GroupBudgetController? groups;
    try {
      groups = Provider.of<GroupBudgetController>(context, listen: false);
    } catch (_) {
      groups = null;
    }
    if (groups != null && !groups.isLoaded) await groups.load(user.id);
    if (!context.mounted || !sameAccount()) return;
    final standalone = groups?.findById(groupBudgetId);
    if (standalone != null && standalone.isStandalone) {
      await nav.push(
        MaterialPageRoute(
          builder: (_) => GroupDetailPage(groupBudgetId: standalone.id),
        ),
      );
      return;
    }
    if (!context.mounted) return;
    final pay = context.read<PaymentController>();
    if (!pay.debtsLoaded) await pay.loadAll(user.id);
    if (!context.mounted || !sameAccount()) return;
    if (pay.debts.any((d) => d.groupBudgetId == groupBudgetId)) {
      await nav.push(MaterialPageRoute(builder: (_) => const DebtsPage()));
      return;
    }
    // Archived groups leave every active list and a former member loses access:
    // both look the same from here, so the wording covers both.
    await unavailable(
      'Nhóm trong thông báo này không còn khả dụng: có thể đã được lưu trữ hoặc bạn không còn là thành viên.',
    );
    return;
  }
  if (budgetId != null && budgetId > 0) {
    final budgets = context.read<BudgetController>();
    if (budgets.budgets.isEmpty) await budgets.load(user.id);
    if (!sameAccount()) return;
    for (final b in budgets.budgets) {
      if (b.id == budgetId) {
        final sel = budgets.selectedMonth;
        // Only a different month needs a new read; the same month was just
        // loaded (or is loading) above and the screen joins/skips it.
        if (sel.year != b.monthDate.year || sel.month != b.monthDate.month) {
          budgets.selectMonth(b.monthDate, user.id);
        }
        await nav.push(MaterialPageRoute(builder: (_) => const BudgetsPage()));
        return;
      }
    }
    await unavailable(
      'Ngân sách trong thông báo này không còn khả dụng hoặc không thuộc tài khoản của bạn.',
    );
  }
}

/// Honest "cannot open that" screen (no guessed destination).
class NotificationTargetUnavailablePage extends StatelessWidget {
  final String message;
  const NotificationTargetUnavailablePage(this.message, {super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Thông báo')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            message,
            key: const ValueKey('notification_target_unavailable'),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
