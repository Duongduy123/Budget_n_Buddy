// P3-FINAL-07 request-count measurement + regression guard.
//
// The REAL Api* repositories run against a recording in-memory HTTP client that
// serves small canned documents (no network, no backend). Every request the
// real repositories/controllers issue is counted per `METHOD path`, so the
// numbers are exact request counts for the journey, not timings. They say
// nothing about latency or a live backend.
//
// Baseline measured at HEAD 92b9a44 (same harness, before the fixes):
//   budgets from notification: /budgets x2, /budgets/month x2, /summary x4
//   budgets opened directly:   /budgets x1, /budgets/month x1, /summary x2
//   personal finance:          /budgets x1, /budgets/month x2 (now x1, shared in-flight), /transactions x1,
//                              /analytics x1, /summary x2
import 'package:budget_buddy/core/constants/app_routes.dart';
import 'package:budget_buddy/features/budgets/presentation/controllers/budget_controller.dart';
import 'package:budget_buddy/features/budgets/presentation/pages/budgets_page.dart';
import 'package:budget_buddy/features/notifications/presentation/notification_target.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/recording_api.dart';

NavigatorState _nav(WidgetTester tester) =>
    tester.state<NavigatorState>(find.byType(Navigator).first);

void main() {
  // COLD = the data on screen is older than the freshness window, so opening
  // the screen must read it (exactly once). WARM = Home just loaded it.
  setUp(() => BudgetController.freshFor = Duration.zero);
  tearDown(() => BudgetController.freshFor = const Duration(seconds: 5));

  testWidgets('Budgets opened from a budget notification (cold)', (
    tester,
  ) async {
    final rec = await bootRecordingApp(tester);
    rec.reset();
    // Same entry point the notification sheet / push click uses.
    // ignore: unawaited_futures
    openNotificationTarget(_nav(tester).context, budgetId: 41);
    await tester.pumpAndSettle();
    // ignore: avoid_print
    print('REQ budgets-from-notification: ${rec.dump()}');
    expect(rec.of('GET /budgets'), 1);
    expect(rec.of('GET /budgets/month'), 1);
    expect(rec.of('GET /transactions/summary'), 1);
  });

  testWidgets('Budgets screen opened right after Home loaded it (warm)', (
    tester,
  ) async {
    BudgetController.freshFor = const Duration(seconds: 5);
    final rec = await bootRecordingApp(tester);
    rec.reset();
    _nav(tester).push(
      MaterialPageRoute<void>(builder: (_) => const BudgetsPage()),
    );
    await tester.pumpAndSettle();
    // ignore: avoid_print
    print('REQ budgets-warm: ${rec.dump()}');
    // Fresh data is not read again (pull-to-refresh still re-reads).
    expect(rec.of('GET /budgets'), 0);
    expect(rec.of('GET /transactions/summary'), 0);
  });

  testWidgets('Budgets screen opened directly (cold)', (tester) async {
    final rec = await bootRecordingApp(tester);
    rec.reset();
    _nav(tester).push(
      MaterialPageRoute<void>(builder: (_) => const BudgetsPage()),
    );
    await tester.pumpAndSettle();
    // ignore: avoid_print
    print('REQ budgets-direct: ${rec.dump()}');
    expect(rec.of('GET /budgets'), 1);
    expect(rec.of('GET /budgets/month'), 1);
    expect(rec.of('GET /transactions/summary'), 1);
  });

  testWidgets('Personal Finance opened from Home', (tester) async {
    final rec = await bootRecordingApp(tester);
    rec.reset();
    _nav(tester).pushNamed(AppRoutes.personalFinance);
    await tester.pumpAndSettle();
    // ignore: avoid_print
    print('REQ personal-finance: ${rec.dump()}');
    expect(rec.of('GET /budgets'), 1);
    // Dashboard and progress ask for the same month concurrently: one shared request.
    expect(rec.of('GET /budgets/month'), 1);
    expect(rec.of('GET /transactions/summary'), 1);
    // New statistics section: one read, however often the section re-mounts.
    expect(rec.of('GET /finance/statistics'), 1);
  });
}
