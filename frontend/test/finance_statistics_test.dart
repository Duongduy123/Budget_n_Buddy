// Personal Finance statistics (GET /finance/statistics): strict model, repo
// boundary, account-scoped controller and the page states. Test-only fakes;
// no network, no claim about a live backend.
import 'dart:async';
import 'dart:convert';

import 'package:budget_buddy/app.dart';
import 'package:budget_buddy/core/constants/app_routes.dart';
import 'package:budget_buddy/core/services/api_client.dart';
import 'package:budget_buddy/core/utils/api_fields.dart';
import 'package:budget_buddy/data/repos/api_finance_statistics_repo.dart';
import 'package:budget_buddy/domain/entities/finance_statistics.dart';
import 'package:budget_buddy/features/finance/presentation/controllers/finance_statistics_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart' as http_testing;

import 'support/mock_ai_parser_service.dart';
import 'support/mock_auth_repo.dart';
import 'support/mock_budget_repo.dart';
import 'support/mock_category_repo.dart';
import 'support/mock_finance_statistics_repo.dart';
import 'support/mock_notification_repo.dart';
import 'support/mock_template_repo.dart';
import 'support/mock_transaction_repo.dart';
import 'support/mock_trip_repo.dart';
import 'support/mock_wallet_repo.dart';
import 'support/test_session.dart';

Matcher get _dataError => throwsA(isA<ApiDataException>());

void main() {
  group('FinanceStatistics model', () {
    test('parses the contract document exactly', () {
      final s = FinanceStatistics.fromJson(
        statisticsJson(received: 50000, receivedCount: 1),
      );
      expect(s.year, 2026);
      expect(s.month, 12);
      expect(s.timezone, 'Asia/Ho_Chi_Minh');
      expect(s.grossRecordedExpenses, 500000);
      expect(s.receivables, 400000);
      expect(s.payables, 0);
      expect(s.repaymentsReceived, 50000);
      expect(s.repaymentsReceivedCount, 1);
      expect(s.asOf.toUtc(), DateTime.utc(2026, 12, 2, 3, 15, 30));
      expect(s.owingMe.map((p) => p.label), ['Bình', 'Chi']);
      expect(s.iOwe, isEmpty);
    });

    test('settled people never appear; a person owed and owing shows in both', () {
      final s = FinanceStatistics.fromJson(
        statisticsJson(
          receivables: 100000,
          payables: 30000,
          receivableCount: 1,
          payableCount: 1,
          counterparties: [
            {'userId': 2, 'name': 'Bình', 'receivable': 100000, 'payable': 30000, 'debtCount': 2},
            {'userId': 3, 'name': null, 'receivable': 0, 'payable': 0, 'debtCount': 0},
          ],
        ),
      );
      expect(s.owingMe.map((p) => p.userId), [2]);
      expect(s.iOwe.map((p) => p.userId), [2]);
      expect(s.counterparties.last.label, 'Thành viên #3'); // never invented
    });

    test('rejects non-integer, lossy and negative amounts', () {
      for (final bad in <Object>[1.5, '500000', 9007199254740992, -1, 1e3]) {
        final j = statisticsJson();
        (j['recordedExpenses'] as Map)['gross'] = bad;
        expect(() => FinanceStatistics.fromJson(j), _dataError, reason: '$bad');
      }
      final j = statisticsJson();
      (j['debtRepayments'] as Map)['sent'] = null;
      expect(() => FinanceStatistics.fromJson(j), _dataError);
    });

    test('rejects other currencies, local-time asOf, bad period', () {
      var j = statisticsJson();
      j['currency'] = 'USD';
      expect(() => FinanceStatistics.fromJson(j), _dataError);
      j = statisticsJson();
      j['asOf'] = '2026-12-02T10:15:30'; // no offset
      expect(() => FinanceStatistics.fromJson(j), _dataError);
      j = statisticsJson();
      (j['period'] as Map)['month'] = 13;
      expect(() => FinanceStatistics.fromJson(j), _dataError);
      j = statisticsJson();
      (j['period'] as Map)['startDate'] = '2026-02-30';
      expect(() => FinanceStatistics.fromJson(j), _dataError);
    });

    test('rejects totals that the counterparties do not add up to, and duplicates', () {
      final j = statisticsJson(receivables: 999);
      expect(() => FinanceStatistics.fromJson(j), _dataError);
      final d = statisticsJson(
        receivables: 200000,
        counterparties: [
          {'userId': 2, 'name': 'A', 'receivable': 100000, 'payable': 0, 'debtCount': 1},
          {'userId': 2, 'name': 'A', 'receivable': 100000, 'payable': 0, 'debtCount': 1},
        ],
      );
      expect(() => FinanceStatistics.fromJson(d), _dataError);
    });
  });

  group('ApiFinanceStatisticsRepo', () {
    http.Response json(String body, [int status = 200]) => http.Response(
      body,
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

    test('requests year/month and returns the exact values', () async {
      final seen = <http.Request>[];
      final repo = ApiFinanceStatisticsRepo(
        client: ApiClient(
          client: http_testing.MockClient((r) async {
            seen.add(r);
            return json(jsonEncode(statisticsJson(gross: 123456)));
          }),
        ),
      );
      final s = await repo.load(year: 2026, month: 12);
      expect(s.grossRecordedExpenses, 123456);
      expect(seen, hasLength(1));
      expect(seen.single.method, 'GET');
      expect(seen.single.url.path, endsWith('/finance/statistics'));
      expect(seen.single.url.queryParameters, {'year': '2026', 'month': '12'});
    });

    test('a response for another month is a data error', () async {
      final repo = ApiFinanceStatisticsRepo(
        client: ApiClient(
          client: http_testing.MockClient(
            (r) async => json(jsonEncode(statisticsJson(month: 11))),
          ),
        ),
      );
      await expectLater(repo.load(year: 2026, month: 12), _dataError);
    });

    test('lossy numeric tokens in the raw body are rejected (not rounded)', () async {
      for (final token in ['500000.0', '1e6', '12345678901234567890']) {
        final body = jsonEncode(statisticsJson()).replaceFirst(
          '"gross":500000',
          '"gross":$token',
        );
        expect(body, contains(token));
        final repo = ApiFinanceStatisticsRepo(
          client: ApiClient(
            client: http_testing.MockClient((r) async => json(body)),
          ),
        );
        await expectLater(repo.load(year: 2026, month: 12), throwsA(anything), reason: token);
      }
    });

    test('invalid period never reaches the network', () async {
      var calls = 0;
      final repo = ApiFinanceStatisticsRepo(
        client: ApiClient(
          client: http_testing.MockClient((r) async {
            calls++;
            return json('{}');
          }),
        ),
      );
      await expectLater(repo.load(year: 2026, month: 13), throwsArgumentError);
      expect(calls, 0);
    });
  });

  group('FinanceStatisticsController', () {
    late MockFinanceStatisticsRepo repo;
    late FinanceStatisticsController c;
    setUp(() {
      repo = MockFinanceStatisticsRepo();
      c = FinanceStatisticsController(repo, now: () => DateTime(2026, 12, 2));
    });

    test('loads the current month for the account', () async {
      await c.load(1);
      expect(c.state, StatisticsLoadState.loaded);
      expect(c.statistics!.grossRecordedExpenses, 500000);
      expect(repo.requests, [(2026, 12)]);
    });

    test('failed first read leaves NO numbers (never zero)', () async {
      repo.error = Exception('down');
      await c.load(1);
      expect(c.state, StatisticsLoadState.error);
      expect(c.statistics, isNull);
    });

    test('failed refresh keeps the last confirmed value and flags error', () async {
      await c.load(1);
      repo.error = Exception('down');
      await c.refresh();
      expect(c.state, StatisticsLoadState.error);
      expect(c.statistics!.receivables, 400000);
    });

    test('refresh after a confirmed payment shows the new authoritative values', () async {
      await c.load(1);
      expect(c.statistics!.receivables, 400000);
      repo.builder = (y, m) => statisticsJson(
        year: y,
        month: m,
        receivables: 150000,
        receivableCount: 1,
        received: 250000,
        receivedCount: 1,
        counterparties: [
          {'userId': 3, 'name': 'Chi', 'receivable': 150000, 'payable': 0, 'debtCount': 1},
        ],
      );
      await c.refresh();
      expect(c.statistics!.receivables, 150000);
      expect(c.statistics!.repaymentsReceived, 250000);
      expect(c.statistics!.owingMe.map((p) => p.label), ['Chi']); // Bình settled
    });

    test('account switch / logout discards a late response and closes', () async {
      repo.gate = Completer<void>();
      final pending = c.load(1);
      c.clear(); // logout barrier
      repo.gate!.complete();
      await pending;
      expect(c.statistics, isNull);
      expect(c.currentUserId, isNull);
      await c.load(2); // closed until activate()
      expect(c.statistics, isNull);
      expect(repo.requests, hasLength(1));
      c.activate();
      repo.gate = null;
      await c.load(2);
      expect(c.statistics, isNotNull);
      expect(c.currentUserId, 2);
    });

    test('another account never sees the previous account numbers while loading', () async {
      await c.load(1);
      repo.gate = Completer<void>();
      final next = c.load(2);
      expect(c.statistics, isNull);
      repo.gate!.complete();
      await next;
      expect(c.statistics, isNotNull);
    });

    test('older request cannot overwrite a newer month', () async {
      await c.load(1);
      final slow = Completer<void>();
      repo.gate = slow;
      c.previousMonth(); // request for 2026-11 (pending)
      expect(c.statistics, isNull); // December numbers are not shown as November
      repo.gate = null;
      c.nextMonth(); // back to 2026-12: newer request, answered at once
      await Future<void>.delayed(Duration.zero);
      expect(c.statistics!.month, 12);
      slow.complete(); // the November answer arrives late
      await Future<void>.delayed(Duration.zero);
      expect(c.month, DateTime(2026, 12));
      expect(c.statistics!.month, 12);
    });

    test('an identical load joins the running one; loadIfNeeded skips a fresh attempt', () async {
      repo.gate = Completer<void>();
      final a = c.load(1);
      final b = c.load(1);
      expect(repo.requests, hasLength(1));
      repo.gate!.complete();
      await Future.wait([a, b]);
      await c.loadIfNeeded(1); // attempted moments ago
      expect(repo.requests, hasLength(1));
      await c.load(1); // explicit retry always reads
      expect(repo.requests, hasLength(2));
    });

    test('cannot move past the current month', () async {
      await c.load(1);
      expect(c.canGoNext, isFalse);
      c.nextMonth();
      expect(c.month, DateTime(2026, 12));
    });
  });

  group('Personal Finance page', () {
    Future<void> boot(
      WidgetTester tester,
      MockFinanceStatisticsRepo repo, {
      Size size = const Size(390, 844),
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        BudgetBuddyApp(
          authRepo: MockAuthRepo(),
          categoryRepo: MockCategoryRepo(),
          transactionRepo: MockTransactionRepo(),
          budgetRepo: MockBudgetRepo(),
          tripRepo: MockTripRepo(),
          notificationRepo: MockNotificationRepo(),
          aiParser: MockAiParserService(),
          walletRepo: MockWalletRepo(),
          templateRepo: MockTemplateRepo(),
          financeStatisticsRepo: repo,
        ),
      );
      await tester.pump(const Duration(milliseconds: 1100));
      await signInSeededUser(tester);
      await tester.pumpAndSettle();
      tester
          .state<NavigatorState>(find.byType(Navigator).first)
          .pushNamed(AppRoutes.personalFinance);
      await tester.pumpAndSettle();
    }

    Finder section(String key) =>
        find.byKey(ValueKey(key), skipOffstage: false);

    testWidgets('shows recorded expense, snapshot debts, repayments and people', (tester) async {
      final repo = MockFinanceStatisticsRepo()
        ..builder = (y, m) => statisticsJson(
          year: y,
          month: m,
          received: 50000,
          receivedCount: 1,
          sent: 20000,
          sentCount: 1,
          payables: 20000,
          payableCount: 1,
          counterparties: [
            {'userId': 2, 'name': 'Bình', 'receivable': 400000, 'payable': 0, 'debtCount': 2},
            {'userId': 4, 'name': 'Dũng', 'receivable': 0, 'payable': 20000, 'debtCount': 1},
          ],
        );
      await boot(tester, repo);
      await tester.scrollUntilVisible(
        section('stat_owing_me'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      String text(String key) => tester
          .widgetList<Text>(
            find.descendant(
              of: section(key),
              matching: find.byType(Text),
              skipOffstage: false,
            ),
          )
          .map((t) => t.data ?? '')
          .join(' | ');

      expect(text('stat_recorded_expenses'), contains('500.000 ₫'));
      expect(text('stat_recorded_expenses'), contains('Không phải dòng tiền thực của ví'));
      expect(text('stat_receivables'), contains('400.000 ₫'));
      expect(text('stat_payables'), contains('20.000 ₫'));
      expect(text('stat_repayments_received'), contains('50.000 ₫'));
      expect(text('stat_repayments_sent'), contains('20.000 ₫'));
      expect(text('stat_owing_me'), contains('Bình'));
      expect(text('stat_owing_me'), isNot(contains('Dũng')));
      expect(text('stat_i_owe'), contains('Dũng'));
      expect(find.textContaining('không phải thu nhập', skipOffstage: false), findsWidgets);
      expect(repo.requests, [(DateTime.now().year, DateTime.now().month)]);
    });

    testWidgets('360 dp, text x1.5, long names and large amounts: no overflow', (tester) async {
      final repo = MockFinanceStatisticsRepo()
        ..builder = (y, m) => statisticsJson(
          year: y,
          month: m,
          gross: 123456789012,
          receivables: 98765432100,
          payables: 1234567,
          receivableCount: 1,
          payableCount: 1,
          received: 9007199254740991,
          counterparties: [
            {'userId': 2, 'name': 'Nguyễn Thị Một Cái Tên Rất Là Dài Để Thử Xuống Dòng', 'receivable': 98765432100, 'payable': 0, 'debtCount': 1},
            {'userId': 3, 'name': 'Trần Văn B', 'receivable': 0, 'payable': 1234567, 'debtCount': 1},
          ],
        );
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await boot(tester, repo, size: const Size(360, 740));
      await tester.scrollUntilVisible(
        section('stat_i_owe'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.textContaining('9.007.199.254.740.991', skipOffstage: false), findsWidgets);
    });

    testWidgets('failed read shows an explicit message and NO amounts', (tester) async {
      final repo = MockFinanceStatisticsRepo()..error = Exception('offline');
      await boot(tester, repo);
      await tester.scrollUntilVisible(
        section('stats_error'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(section('stats_error'), findsOneWidget);
      expect(section('stat_receivables'), findsNothing);
      expect(section('stat_recorded_expenses'), findsNothing);
      // Retry is a read-only GET; a recovered read then renders the values.
      repo.error = null;
      await tester.ensureVisible(find.text('Tải lại').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tải lại').last);
      await tester.pumpAndSettle();
      expect(section('stat_receivables'), findsOneWidget);
      expect(repo.requests.length, 2);
    });
  });
}
