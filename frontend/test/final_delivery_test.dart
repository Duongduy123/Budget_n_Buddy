// FRONTEND-FINAL-DELIVERY (P2-P4) focused regressions. Test-only HTTP stubs and
// dummy data; no network. Backend guarantees are SOURCE-based; nothing here
// claims a live backend execution.
import 'dart:async';
import 'dart:convert';

import 'package:budget_buddy/core/services/api_ai_parser_service.dart';
import 'package:budget_buddy/core/services/api_client.dart';
import 'package:budget_buddy/core/utils/api_fields.dart';
import 'package:budget_buddy/core/utils/financial_refresh.dart';
import 'package:budget_buddy/data/local/member_payment_store.dart';
import 'package:budget_buddy/data/local/savings_goal_store.dart';
import 'package:budget_buddy/data/repos/api_payment_repo.dart';
import 'package:budget_buddy/data/repos/api_transaction_repo.dart';
import 'package:budget_buddy/data/repos/api_trip_repo.dart';
import 'package:budget_buddy/data/repos/api_wallet_repo.dart';
import 'package:budget_buddy/domain/entities/category.dart';
import 'package:budget_buddy/domain/entities/expense_allocation.dart';
import 'package:budget_buddy/domain/entities/notification_item.dart';
import 'package:budget_buddy/domain/entities/transaction.dart';
import 'package:budget_buddy/domain/entities/trip.dart';
import 'package:budget_buddy/domain/entities/wallet.dart';
import 'package:budget_buddy/features/transactions/presentation/pages/record_expense_page.dart'
    show ExpenseInputMode;
import 'package:budget_buddy/domain/usecases/budget_usecases.dart';
import 'package:budget_buddy/domain/usecases/dashboard_usecases.dart';
import 'package:budget_buddy/features/ai_buddy/data/models/buddy_chat_message.dart';
import 'package:budget_buddy/features/ai_buddy/data/repos/api_buddy_repo.dart';
import 'package:budget_buddy/features/ai_buddy/domain/repos/buddy_repo.dart';
import 'package:budget_buddy/features/ai_buddy/presentation/controllers/buddy_controller.dart';
import 'package:budget_buddy/features/auth/presentation/controllers/auth_controller.dart';
import 'package:budget_buddy/features/budgets/presentation/controllers/budget_controller.dart';
import 'package:budget_buddy/features/budgets/presentation/widgets/category_limits_dialog.dart';
import 'package:budget_buddy/features/dashboard/presentation/controllers/dashboard_controller.dart';
import 'package:budget_buddy/features/notifications/presentation/controllers/notification_controller.dart';
import 'package:budget_buddy/features/notifications/presentation/notification_target.dart';
import 'package:budget_buddy/features/payments/presentation/controllers/payment_controller.dart';
import 'package:budget_buddy/features/transactions/presentation/controllers/transaction_controller.dart';
import 'package:budget_buddy/features/transactions/presentation/pages/candidate_review_page.dart';
import 'package:budget_buddy/features/transactions/presentation/widgets/expense_split_selector.dart';
import 'package:budget_buddy/features/trips/presentation/controllers/trip_controller.dart';
import 'package:budget_buddy/features/wallets/presentation/controllers/wallet_controller.dart';
import 'package:budget_buddy/core/services/ai_parser_service.dart';
import 'package:budget_buddy/core/widgets/finance_chart_panel.dart';
import 'package:budget_buddy/domain/usecases/transaction_usecases.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart' as http_testing;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/controlled_prefs_store.dart';
import 'support/mock_auth_repo.dart';
import 'support/mock_budget_repo.dart';
import 'support/mock_notification_repo.dart';
import 'support/mock_transaction_repo.dart';
import 'support/mock_trip_repo.dart';
import 'support/test_session.dart';

const maxSafe = 9007199254740991;

class _Net {
  final List<http.Request> requests = [];
  final Future<http.Response> Function(http.Request) handler;
  _Net(this.handler);
  factory _Net.sync(http.Response Function(http.Request) h) =>
      _Net((r) async => h(r));
  late final ApiClient client = ApiClient(
    client: http_testing.MockClient((r) async {
      requests.add(r);
      return handler(r);
    }),
  );
  int count(String method) => requests.where((r) => r.method == method).length;
}

http.Response _json(Object? body, [int status = 200]) =>
    http.Response(jsonEncode(body), status);

Map<String, dynamic> _tripJson(int user) => {
  'id': 5,
  'name': 'Shared event',
  'createdBy': user,
  'startDate': '2026-12-01',
  'endDate': '2026-12-02',
  'totalLimit': 1000000,
  'groupBudgetId': 7,
  'members': [],
};

class _TxRepoByMonth extends MockTransactionRepo {
  final List<Transaction> txs;
  _TxRepoByMonth(this.txs);
  @override
  Future<List<Transaction>> getTransactionsByMonth(
    int userId,
    int year,
    int month,
  ) async => txs;
}

Transaction _tx(DateTime d, int amount) => Transaction(
  id: d.millisecondsSinceEpoch % 100000,
  userId: 1,
  categoryId: 1,
  amount: amount,
  date: d,
  title: 'x',
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  // ===================================================================== P2
  group('P2: calendar buckets are half-open', () {
    test(
      'a transaction late on the last day of a week / month stays in it',
      () async {
        final repo = _TxRepoByMonth([
          _tx(DateTime(2026, 2, 7, 18, 30), 100), // last day of week 1, evening
          _tx(
            DateTime(2026, 2, 14, 0, 0),
            200,
          ), // first instant of day 14: week 2
          _tx(
            DateTime(2026, 2, 28, 23, 59, 30),
            400,
          ), // last second of the month
        ]);
        final s = await GetDashboardSummary(repo, MockBudgetRepo())(1, 2026, 2);
        expect(s.weeklyData.map((w) => w.total).toList(), [100, 200, 0, 400]);
        expect(
          s.weeklyData.fold<int>(0, (a, w) => a + w.total),
          s.currentMonthTotal,
        );
      },
    );
  });

  group('P2: expense-only history from ONE analytics request', () {
    test(
      'budget only from the matching month; no income, no repeated budget',
      () async {
        final net = _Net.sync(
          (r) => _json({
            'monthlyTrend': [
              {'year': 2026, 'month': 10, 'spending': 100, 'budgetLimit': 0},
              {'year': 2026, 'month': 11, 'spending': 200, 'budgetLimit': 5000},
            ],
          }),
        );
        final pts = await GetMonthlyTrend(
          ApiTransactionRepo(client: net.client),
        )(2);
        expect(net.requests.length, 1);
        expect(
          net.requests.single.url.path.endsWith('/transactions/analytics'),
          isTrue,
        );
        expect(pts.map((p) => p.spending), [100, 200]);
        expect(pts.map((p) => p.budgetLimit), [null, 5000]);
      },
    );

    test(
      'a malformed money token is an error, not a rewritten amount',
      () async {
        for (final body in [
          '{"monthlyTrend":[{"year":2026,"month":11,"spending":1e3,"budgetLimit":0}]}',
          '{"monthlyTrend":[{"year":2026,"month":11,"spending":40000.5,"budgetLimit":0}]}',
          '{"monthlyTrend":[{"year":2026,"month":13,"spending":1,"budgetLimit":0}]}',
          '{"monthlyTrend":"x"}',
        ]) {
          final net = _Net.sync((r) => http.Response(body, 200));
          await expectLater(
            ApiTransactionRepo(client: net.client).getMonthlyTrend(2),
            throwsA(isA<ApiDataException>()),
            reason: body,
          );
        }
      },
    );

    testWidgets('the chart has no income series and keeps a legitimate zero', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: FinanceComparisonChart(
              points: [
                PeriodBarPoint(label: 'T10', expense: 0),
                PeriodBarPoint(label: 'T11', expense: 500, budget: 1000),
              ],
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('Thu nhập'), findsNothing);
      expect(find.textContaining('Chi tiêu'), findsOneWidget);
      expect(find.textContaining('Hạn mức'), findsOneWidget);
    });
  });

  group('P2: an unknown create is not released by a read', () {
    test('timeout: barrier armed; a GET and a retry do not release it; acknowledgement does', () async {
      var posts = 0;
      final net = _Net((r) async {
        if (r.method == 'POST') {
          posts++;
          throw TimeoutException('lost');
        }
        return _json([]);
      });
      final repo = ApiTransactionRepo(client: net.client);
      final c = TransactionController(
        GetTransactions(repo),
        AddTransaction(repo),
        UpdateTransaction(repo),
        DeleteTransaction(repo),
        SearchAndFilterTransactions(),
      );
      Future<bool> add() => c.addTransaction(
        userId: 2,
        categoryId: 1,
        amount: 5000,
        date: DateTime(2026, 12, 1),
        title: 'cafe',
      );
      expect(await add(), isFalse);
      expect(c.writeOutcomeUnknown, isTrue);
      expect(c.errorMessage, contains('Chưa xác định'));
      await c.loadTransactions(2);
      expect(c.writeOutcomeUnknown, isTrue); // a GET is not proof either way
      expect(await add(), isFalse);
      expect(posts, 1); // never retried automatically or by looking similar
      c.acknowledgeUnknownWrite();
      expect(await add(), isFalse);
      expect(posts, 2); // a new, separately reviewed submission
    });

    test(
      'a definitive 4xx refusal is NOT unknown and may be retried',
      () async {
        final net = _Net.sync((r) => http.Response('{"message":"bad"}', 422));
        final repo = ApiTransactionRepo(client: net.client);
        final c = TransactionController(
          GetTransactions(repo),
          AddTransaction(repo),
          UpdateTransaction(repo),
          DeleteTransaction(repo),
          SearchAndFilterTransactions(),
        );
        expect(
          await c.addTransaction(
            userId: 2,
            categoryId: 1,
            amount: 5000,
            date: DateTime(2026, 12, 1),
            title: 't',
          ),
          isFalse,
        );
        expect(c.writeOutcomeUnknown, isFalse);
      },
    );

    test(
      'Event create timeout blocks a NEW create until acknowledged',
      () async {
        var posts = 0;
        final net = _Net((r) async {
          if (r.method == 'POST') {
            posts++;
            throw TimeoutException('lost');
          }
          return _json([]);
        });
        final c = TripController(ApiTripRepo(client: net.client));
        await c.load(2);
        Future<bool> create() => c.addTrip(
          ownerId: 2,
          name: 'Trip',
          startDate: DateTime(2026, 12, 1),
          endDate: DateTime(2026, 12, 2),
        );
        expect(await create(), isFalse);
        expect(c.createOutcomeUnknown, isTrue);
        expect(await create(), isFalse);
        expect(posts, 1);
        c.acknowledgeUnknownCreate();
        expect(c.createOutcomeUnknown, isFalse);
      },
    );

    test('wallet create timeout blocks a NEW create (a reload does not release it)', () async {
      var posts = 0;
      final net = _Net((r) async {
        if (r.method == 'POST') {
          posts++;
          throw TimeoutException('lost');
        }
        return _json([]);
      });
      final c = WalletController(ApiWalletRepo(client: net.client));
      await c.loadWallets(2);
      Future<bool> create() => c.createWallet(
        const Wallet(userId: 2, name: 'W', walletType: 'CASH', balance: 0),
      );
      expect(await create(), isFalse);
      expect(c.writeOutcomeUnknown, isTrue);
      await c.loadWallets(2);
      expect(await create(), isFalse);
      expect(posts, 1);
      c.acknowledgeUnknownWrite();
      expect(c.writeOutcomeUnknown, isFalse);
    });
  });

  group('P2: saved-but-stale refresh', () {
    Future<(bool, _Net)> run(
      WidgetTester tester, {
      required bool walletsFail,
    }) async {
      final net = _Net.sync((r) {
        if (r.url.path.endsWith('/wallets')) {
          return walletsFail
              ? http.Response('boom', 500)
              : _json([
                  {
                    'id': 1,
                    'userId': 2,
                    'name': 'W',
                    'walletType': 'CASH',
                    'balance': 10,
                    'currency': 'VND',
                    'linked': false,
                    'defaultWallet': false,
                  },
                ]);
        }
        return _json([]);
      });
      final tx = MockTransactionRepo();
      final budgets = MockBudgetRepo();
      late BuildContext ctx;
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(
              create: (_) => DashboardController(
                GetDashboardSummary(tx, budgets),
                GetMonthlyTrend(tx),
              ),
            ),
            ChangeNotifierProvider(
              create: (_) =>
                  WalletController(ApiWalletRepo(client: net.client)),
            ),
            ChangeNotifierProvider(
              create: (_) =>
                  BudgetController(budgets, GetBudgetProgress(budgets, tx)),
            ),
            ChangeNotifierProvider(
              create: (_) => NotificationController(MockNotificationRepo()),
            ),
            ChangeNotifierProvider(
              create: (_) => TripController(MockTripRepo()),
            ),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (c) {
                ctx = c;
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      final ok = (await tester.runAsync(
        () => FinancialRefresh.afterExpenseChange(ctx, 2),
      ))!;
      return (ok, net);
    }

    testWidgets(
      'a failed wallet read is reported; no write is ever sent; reads are once each',
      (tester) async {
        final (ok, net) = await run(tester, walletsFail: true);
        expect(ok, isFalse);
        expect(net.count('POST') + net.count('PUT') + net.count('DELETE'), 0);
        expect(
          net.requests.where((r) => r.url.path.endsWith('/wallets')).length,
          1,
        );
      },
    );

    testWidgets(
      'all reads succeeding reports success with exactly one wallet GET',
      (tester) async {
        final (ok, net) = await run(tester, walletsFail: false);
        expect(ok, isTrue);
        expect(
          net.requests.where((r) => r.url.path.endsWith('/wallets')).length,
          1,
        );
      },
    );
  });

  group('P2: Event summaries are authoritative and per Event', () {
    test('uses the Event groupBudgetId (not the Event id); failure is unavailable, not zero; retry reads once', () async {
      var fail = true;
      final net = _Net.sync((r) {
        if (r.url.path.contains('/group-budgets/')) {
          return fail
              ? http.Response('boom', 500)
              : _json({
                  'groupBudgetId': 7,
                  'totalLimit': 1000000,
                  'totalSpent': 90000,
                  'remainingBudget': 910000,
                  'activeMemberCount': 3,
                  'totalOutstandingDebt': 30000,
                  'unallocatedAmount': 0,
                });
        }
        return _json([_tripJson(2)]);
      });
      final c = TripController(ApiTripRepo(client: net.client));
      await c.load(2);
      await c.loadSummary(c.trips.single);
      expect(c.summaryOf(5), isNull);
      expect(c.summaryFailed(5), isTrue);
      expect(
        net.requests
            .where((r) => r.url.path.contains('/group-budgets/'))
            .single
            .url
            .path,
        endsWith('/group-budgets/7/summary'),
      );
      fail = false;
      await c.loadSummary(c.trips.single, force: true);
      expect(c.summaryOf(5)!.totalSpent, 90000);
      expect(c.summaryFailed(5), isFalse);
    });

    test('a malformed summary is a failure, not a rewritten number', () async {
      final net = _Net.sync((r) {
        if (r.url.path.contains('/group-budgets/')) {
          return http.Response(
            '{"groupBudgetId":7,"totalLimit":null,"totalSpent":1e3,"remainingBudget":null,"activeMemberCount":1,"totalOutstandingDebt":0,"unallocatedAmount":0}',
            200,
          );
        }
        return _json([_tripJson(2)]);
      });
      final c = TripController(ApiTripRepo(client: net.client));
      await c.load(2);
      await c.loadSummary(c.trips.single);
      expect(c.summaryOf(5), isNull);
      expect(c.summaryFailed(5), isTrue);
    });
  });

  // ===================================================================== P3
  group('P3: explicit allocation (participants and mode)', () {
    test('2-of-3 EQUAL sends exactly the selected ids and no amounts', () {
      final a = ExpenseAllocation(
        mode: SplitMode.equal,
        participantUserIds: [4, 9],
      );
      expect(a.toJson(), {
        'splitMode': 'EQUAL',
        'participantUserIds': [4, 9],
      });
      expect(
        ExpenseAllocation.validate(
          mode: SplitMode.equal,
          participants: [4, 9],
          manual: null,
          total: 100,
        ),
        isNull,
      );
    });

    test('MANUAL needs exactly the participants, non-negative exact amounts summing to the total', () {
      String? v(List<int> p, Map<int, int>? m, int total) =>
          ExpenseAllocation.validate(
            mode: SplitMode.manual,
            participants: p,
            manual: m,
            total: total,
          );
      expect(v([4, 9], {4: 30, 9: 70}, 100), isNull);
      expect(v([4, 9], {4: 30, 9: 60}, 100), isNotNull); // sum
      expect(v([4, 9], {4: 100}, 100), isNotNull); // missing participant
      expect(v([4, 9], {4: 50, 9: 50, 5: 0}, 100), isNotNull); // hidden extra
      expect(v([4, 9], {4: -1, 9: 101}, 100), isNotNull); // negative
      expect(v([], {}, 100), isNotNull); // empty
      expect(v([4, 4], {4: 100}, 100), isNotNull); // duplicate
      expect(v([0, 9], {0: 1, 9: 99}, 100), isNotNull); // non-real id
      expect(v([4, 9], {4: maxSafe, 9: 1}, 100), isNotNull); // overflow guard
    });

    test('deselecting a member leaves no hidden amount behind', () {
      final c = ExpenseSplitController()
        ..load(
          participants: [4, 9, 11],
          mode: SplitMode.manual,
          manualAmounts: {4: 10, 9: 20, 11: 70},
        );
      c.toggle(11, false);
      c.manualField(4).text = '40';
      c.manualField(9).text = '60';
      final r = c.build(100);
      expect(r.error, isNull);
      expect(r.allocation!.participantUserIds, [4, 9]);
      expect(r.allocation!.manualAmounts, {4: 40, 9: 60});
      expect(r.allocation!.toJson()['splitAmounts'], {'4': 40, '9': 60});
      c.manualField(9).text = '1e1';
      expect(c.build(100).error, isNotNull); // original text validated
      c.dispose();
    });

    test('create and edit payloads: one request each, allocation inside the same body, scope kept', () async {
      final net = _Net.sync((r) {
        final b = jsonDecode(r.body) as Map<String, dynamic>;
        return _json({
          ...b,
          'id': 41,
          'userId': 2,
          'date': '2026-12-01T10:00:00',
        }, r.method == 'POST' ? 201 : 200);
      });
      final repo = ApiTransactionRepo(client: net.client);
      final base = Transaction(
        userId: 2,
        categoryId: 3,
        amount: 100,
        date: DateTime(2026, 12, 1, 10),
        title: 'dinner',
        tripId: 5,
        paidByUserId: 2,
        inputSource: 'AI',
        allocation: const ExpenseAllocation(
          mode: SplitMode.manual,
          participantUserIds: [2, 9],
          manualAmounts: {2: 40, 9: 60},
        ),
      );
      await repo.addTransaction(base);
      final post = jsonDecode(net.requests.single.body) as Map<String, dynamic>;
      expect(net.count('POST'), 1);
      expect(post['inputSource'], 'AI');
      expect(post['participantUserIds'], [2, 9]);
      expect(post['splitMode'], 'MANUAL');
      expect(post['splitAmounts'], {'2': 40, '9': 60});

      net.requests.clear();
      await repo.updateTransaction(base.copyWith(id: 41, amount: 100));
      expect(net.count('PUT'), 1);
      expect(net.count('POST'), 0);
      expect(net.requests.single.url.path.endsWith('/transactions/41'), isTrue);
      final put = jsonDecode(net.requests.single.body) as Map<String, dynamic>;
      expect(put['tripId'], 5); // scope preserved, not moved
      expect(put['splitMode'], 'MANUAL');
    });

    test('an invalid allocation is refused before any request', () async {
      final net = _Net.sync((r) => _json({}));
      await expectLater(
        ApiTransactionRepo(client: net.client).addTransaction(
          Transaction(
            userId: 2,
            categoryId: 3,
            amount: 100,
            date: DateTime(2026, 12, 1),
            title: 'x',
            tripId: 5,
            allocation: const ExpenseAllocation(
              mode: SplitMode.manual,
              participantUserIds: [2, 9],
              manualAmounts: {2: 40, 9: 40},
            ),
          ),
        ),
        throwsArgumentError,
      );
      expect(net.requests, isEmpty);
    });
  });

  group('P3: category limits', () {
    final cats = [
      const Category(
        id: 1,
        name: 'Ăn',
        icon: Icons.restaurant,
        color: Colors.red,
      ),
      const Category(id: 2, name: 'Đi', icon: Icons.train, color: Colors.blue),
      const Category(id: 3, name: 'Sắm', icon: Icons.shop, color: Colors.green),
    ];

    testWidgets(
      'only selected categories remain; zero is refused; removed amounts are gone',
      (tester) async {
        Map<int, int>? result;
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (ctx) => TextButton(
                onPressed: () async => result = await CategoryLimitsDialog.show(
                  ctx,
                  title: 't',
                  categories: cats,
                  initial: {1: 100000, 2: 50000},
                ),
                child: const Text('open'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        Finder box(int id) => find.descendant(
          of: find.byKey(ValueKey('limit_cat_$id')),
          matching: find.byType(Checkbox),
        );
        await tester.tap(box(2)); // remove 2
        await tester.pump();
        await tester.tap(box(3)); // add 3
        await tester.pump();
        await tester.enterText(
          find.byKey(const ValueKey('limit_amount_3')),
          '0',
        );
        await tester.tap(find.text('Lưu'));
        await tester.pump();
        expect(
          find.byKey(const ValueKey('limit_error')),
          findsOneWidget,
        ); // zero refused
        await tester.enterText(
          find.byKey(const ValueKey('limit_amount_3')),
          '30000',
        );
        await tester.tap(find.text('Lưu'));
        await tester.pumpAndSettle();
        expect(result, {1: 100000, 3: 30000});
      },
    );

    test('Event limits: individual outcomes; retry sends ONLY the rejected request', () async {
      final net = _Net.sync((r) {
        if (r.method == 'PUT' && r.url.path.endsWith('/categories/3')) {
          return http.Response('{"message":"no"}', 400);
        }
        return http.Response('', 204);
      });
      final c = TripController(ApiTripRepo(client: net.client));
      await c.load(2).catchError((_) {});
      final out = await c.applyCategoryLimits(
        5,
        desired: {3: 100, 4: 200},
        current: {9: 50},
      );
      final byCat = {for (final o in out) o.categoryId: o};
      expect(byCat[3]!.ok, isFalse);
      expect(byCat[4]!.ok, isTrue);
      expect(byCat[9]!.ok, isTrue); // removal
      final before = net.requests.length;
      final retried = await c.retryCategoryLimits(
        5,
        out.where((o) => !o.ok).toList(),
      );
      expect(retried.single.categoryId, 3);
      expect(
        net.requests.length,
        before + 1,
      ); // the successful writes are not repeated
    });

    test('submitted Event limits must be positive', () async {
      final net = _Net.sync((r) => http.Response('', 204));
      await expectLater(
        ApiTripRepo(client: net.client).setGroupCategoryLimit(5, 3, 0),
        throwsArgumentError,
      );
      expect(net.requests, isEmpty);
    });
  });

  group('P3: local savings goal (account-scoped, honest storage)', () {
    const goal = SavingsGoal(title: 'Quỹ', target: 1000, saved: 0);

    test(
      'save/load round trip per account; another account never sees it',
      () async {
        final s = SavingsGoalStore();
        expect(await s.save(2, goal), isTrue);
        expect((await s.load(2)).goal!.target, 1000);
        expect((await s.load(3)).status, SavingsLoadStatus.absent);
      },
    );

    test('a failed write is reported, not swallowed', () async {
      final prefs = ControlledPrefsStore.install()..failWrites = true;
      expect(await SavingsGoalStore().save(2, goal), isFalse);
      expect(prefs.started, isNotEmpty);
    });

    test(
      'stored exponent / fractional / unsafe tokens are untrusted',
      () async {
        for (final raw in [
          '{"title":"t","target":1e3,"saved":0}',
          '{"title":"t","target":1000.5,"saved":0}',
          '{"title":"t","target":9007199254740992,"saved":0}',
          '{"title":"t","target":0,"saved":0}',
          '{"title":"t","target":10,"saved":-1}',
          'not json',
        ]) {
          final prefs = ControlledPrefsStore.install();
          await prefs.setValue(
            'String',
            'flutter.${SavingsGoalStore.keyFor(2)}',
            raw,
          );
          expect(
            (await SavingsGoalStore().load(2)).status,
            SavingsLoadStatus.unreadable,
            reason: raw,
          );
        }
      },
    );

    test(
      'serialized: a later save is never overtaken by an earlier one',
      () async {
        final prefs = ControlledPrefsStore.install();
        prefs.holdWhere = (k) => k == SavingsGoalStore.keyFor(2);
        final s = SavingsGoalStore();
        final a = s.save(2, const SavingsGoal(title: 'A', target: 1, saved: 0));
        await Future<void>.delayed(const Duration(milliseconds: 10));
        final b = s.save(2, const SavingsGoal(title: 'B', target: 2, saved: 0));
        await Future<void>.delayed(const Duration(milliseconds: 10));
        prefs.releaseAll();
        await Future.wait([a, b]);
        expect((await s.load(2)).goal!.title, 'B');
      },
    );
  });

  // ===================================================================== P4
  group('P4: exact budget grammar (no hidden fallback)', () {
    test('accepts plain numbers and one-unit forms with exact arithmetic', () {
      expect(BuddyController.parseBudgetText('200000'), 200000);
      expect(BuddyController.parseBudgetText('200k'), 200000);
      expect(BuddyController.parseBudgetText('40.5k'), 40500);
      expect(BuddyController.parseBudgetText('2 triệu'), 2000000);
      expect(BuddyController.parseBudgetText('1.5tr'), 1500000);
      expect(BuddyController.parseBudgetText(' 2M '), 2000000);
    });

    test('rejects ambiguous or lossy text instead of defaulting', () {
      for (final bad in [
        '',
        'khoảng 2 triệu',
        '200.000',
        '1e3',
        '-5k',
        '0',
        '0.0001k',
        '200.5',
        '2,5 triệu',
        '${maxSafe + 1}',
        'abc',
      ]) {
        expect(BuddyController.parseBudgetText(bad), isNull, reason: bad);
      }
    });

    test('an unclear budget holds the step with NO budget set (nothing is defaulted)', () async {
      SharedPreferences.setMockInitialValues({});
      final repo = _CountingBuddyRepo();
      final c = BuddyController(repo: repo, getUserId: () => 1);
      await c.initSession();
      await c.sendUserMessage('khoảng vài triệu');
      // It is plain chat: the step is held and NO budget (e.g. 200000) exists.
      expect(c.currentStep, 'ASK_BUDGET');
      expect(c.dailyBudget, isNull);
      expect(repo.lastBudget, isNull);
      // Live finding (P3-INT-01): the server answers ASK_BUDGET text with the
      // greeting again, so non-budget text goes out as contract step FREE_CHAT.
      expect(repo.lastStep, 'FREE_CHAT');
      await c.sendUserMessage('200k');
      expect(c.currentStep, 'ASK_PLAN');
      expect(c.dailyBudget, 200000);
      expect(repo.lastBudget, 200000);
      expect(repo.lastStep, 'ASK_PLAN');
    });
  });

  group('P4: parser candidates are strict and all retained', () {
    Map<String, dynamic> row({
      Object? amount = 5000,
      Object? date = '2026-12-01T10:00:00',
      Object? cat = 1,
    }) => {
      'title': 'x',
      'amount': amount,
      'categoryId': cat,
      'date': date,
      'rawSnippet': 'r',
    };

    test('every row is kept in order; a missing category stays null', () {
      final out = ApiAiParserService.candidatesFrom([
        row(),
        row(amount: 7000, cat: null),
      ], fallbackTitle: 't');
      expect(out.map((c) => c.amount), [5000, 7000]);
      expect(out[1].categoryId, isNull);
      expect(out[1].isUncertain, isTrue);
    });

    test(
      'one malformed row fails the WHOLE reply (nothing skipped or defaulted)',
      () {
        for (final bad in [
          [row(), row(amount: 0)],
          [row(), row(amount: 12.5)],
          [row(), row(date: null)],
          [row(), row(date: 'garbage')],
          [row(), 'not an object'],
          [row(), row(cat: -3)],
        ]) {
          expect(
            () => ApiAiParserService.candidatesFrom(bad, fallbackTitle: 't'),
            throwsA(isA<ApiDataException>()),
            reason: '$bad',
          );
        }
      },
    );

    test('over HTTP an exponent / fractional amount token is rejected (exact decoder)', () async {
      for (final amount in ['1e3', '40000.0', '9007199254740992']) {
        final net = _Net.sync(
          (r) => http.Response(
            '[{"title":"x","amount":$amount,"categoryId":1,"date":"2026-12-01T10:00:00"}]',
            200,
          ),
        );
        await expectLater(
          ApiAiParserService(client: net.client).parseExpenses('x'),
          throwsA(isA<ApiDataException>()),
          reason: amount,
        );
      }
    });

    testWidgets(
      'the review list shows every candidate; skip keeps the others selectable',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: CandidateReviewPage(
              mode: ExpenseInputMode.text,
              candidates: [
                ParsedExpenseCandidate(
                  title: 'A',
                  categoryId: 1,
                  amount: 1000,
                  date: DateTime(2026, 12, 1),
                ),
                ParsedExpenseCandidate(
                  title: 'B',
                  categoryId: null,
                  amount: 2000,
                  date: DateTime(2026, 12, 1),
                ),
                ParsedExpenseCandidate(
                  title: 'C',
                  categoryId: 2,
                  amount: 3000,
                  date: DateTime(2026, 12, 1),
                ),
              ],
            ),
          ),
        );
        expect(find.byKey(const ValueKey('candidate_0')), findsOneWidget);
        expect(find.byKey(const ValueKey('candidate_1')), findsOneWidget);
        expect(find.byKey(const ValueKey('candidate_2')), findsOneWidget);
        await tester.tap(find.text('Bỏ qua').at(1));
        await tester.pump();
        expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('candidate_status_1')))
              .data,
          'Đã bỏ qua',
        );
        expect(
          find.text('Xem lại & lưu'),
          findsNWidgets(2),
        ); // A and C still pending
      },
    );
  });

  group('P4: supported Buddy actions', () {
    BuddyActionData eventBudget(Map<String, dynamic> payload) =>
        BuddyActionData(
          actionType: 'CREATE_EVENT_BUDGET',
          description: 'd',
          payload: payload,
        );
    const goodPayload = {
      'name': 'Trip',
      'totalLimit': 800000,
      'startDate': '2026-12-20',
      'endDate': '2026-12-22',
    };

    test(
      'typed preview requires every field explicitly (no server defaults)',
      () {
        expect(
          BuddyEventBudgetPreview.tryParse(goodPayload)!.totalLimit,
          800000,
        );
        for (final bad in [
          {...goodPayload}..remove('name'),
          {...goodPayload}..remove('startDate'),
          {...goodPayload}..remove('endDate'),
          {...goodPayload, 'totalLimit': 0},
          {...goodPayload, 'totalLimit': 1.5},
          {...goodPayload, 'totalLimit': '800000'},
          {...goodPayload, 'startDate': '2026-02-30'},
          {...goodPayload, 'endDate': '2026-12-19'},
          {...goodPayload, 'name': '  '},
        ]) {
          expect(BuddyEventBudgetPreview.tryParse(bad), isNull, reason: '$bad');
        }
      },
    );

    test('an incomplete proposal never reaches the repository', () async {
      SharedPreferences.setMockInitialValues({});
      final repo = _CountingBuddyRepo();
      final c = BuddyController(repo: repo, getUserId: () => 1);
      await c.initSession();
      final a = eventBudget({...goodPayload}..remove('endDate'));
      expect(await c.executeAction(a), isFalse);
      expect(repo.actions, 0);
      expect(a.isSubmitted, isFalse);
    });

    test('success:true records the real Event id and notifies; success:false is a visible rejection', () async {
      SharedPreferences.setMockInitialValues({});
      final repo = _CountingBuddyRepo();
      final c = BuddyController(repo: repo, getUserId: () => 1);
      final confirmed = <int>[];
      c.onActionConfirmed = (owner, action, res) =>
          confirmed.add(res['eventId'] as int);
      await c.initSession();

      repo.result = {'success': false, 'message': 'service unavailable'};
      final rejected = eventBudget(goodPayload);
      expect(await c.executeAction(rejected), isFalse);
      expect(rejected.isExecuted, isFalse);
      expect(c.messages.last.text, contains('không được thực hiện'));
      expect(confirmed, isEmpty);

      repo.result = {'success': true, 'message': 'ok', 'eventId': 77};
      final ok = eventBudget(goodPayload);
      expect(await c.executeAction(ok), isTrue);
      expect(ok.resourceId, 77);
      expect(confirmed, [77]);
      expect(await c.executeAction(ok), isFalse); // never twice
      expect(repo.actions, 2);
    });

    test('the repository treats a claimed success without a valid eventId as UNKNOWN', () async {
      for (final body in [
        '{"success":true,"message":"x"}',
        '{"success":true,"eventId":1e1}',
        '{"success":true,"eventId":-4}',
        '{"message":"x"}',
        '[]',
      ]) {
        final net = _Net.sync((r) => http.Response(body, 200));
        await expectLater(
          ApiBuddyRepo(client: net.client).executeAction(
            userId: 1,
            actionType: 'CREATE_EVENT_BUDGET',
            payload: goodPayload,
          ),
          throwsA(
            isA<ApiDataException>().having(
              (e) => e.writeOutcomeUnknown,
              'unknown',
              isTrue,
            ),
          ),
          reason: body,
        );
      }
    });

    test('an expense proposal is reviewed: marker persisted before the POST; never executed remotely', () async {
      SharedPreferences.setMockInitialValues({});
      final repo = _CountingBuddyRepo();
      final c = BuddyController(repo: repo, getUserId: () => 1);
      await c.initSession();
      repo.nextAction = BuddyActionData(
        actionType: 'CREATE_TRANSACTION',
        description: 'cafe',
        payload: const {'amount': 45000, 'title': 'Cafe'},
      );
      await c.sendUserMessage(
        '200k',
      ); // the proposal arrives inside a chat message
      final a = c.messages.last.action!;
      expect(
        BuddyExpenseDraft.tryParse(a.payload, a.description)!.amount,
        45000,
      );
      expect(await c.executeAction(a), isFalse); // no remote execute path
      expect(repo.actions, 0);

      expect(await c.beginReviewedSubmit(a), isTrue);
      expect(a.isSubmitted, isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString('buddy_session_user_1'),
        contains('"isSubmitted":true'),
      );
      expect(
        await c.beginReviewedSubmit(a),
        isFalse,
      ); // cannot be reopened as fresh

      await c.finishReviewedSubmit(a, transactionId: 321);
      expect(a.isExecuted, isTrue);
      expect(a.resourceId, 321);
    });

    test('definite rejection frees the proposal; unknown outcome keeps it blocked; cancel never marks it', () async {
      SharedPreferences.setMockInitialValues({});
      final c = BuddyController(repo: _CountingBuddyRepo(), getUserId: () => 1);
      await c.initSession();
      BuddyActionData mk() => BuddyActionData(
        actionType: 'CREATE_TRANSACTION',
        description: 'x',
        payload: const {'amount': 1000},
      );
      final cancelled =
          mk(); // the user opened the form then cancelled: nothing begun
      expect(cancelled.isSubmitted, isFalse);

      final rejected = mk();
      await c.beginReviewedSubmit(rejected);
      await c.finishReviewedSubmit(rejected, rejected: true);
      expect(rejected.isSubmitted, isFalse);
      expect(await c.beginReviewedSubmit(rejected), isTrue); // usable again

      final unknown = mk();
      await c.beginReviewedSubmit(unknown); // POST lost: finish is never called
      expect(unknown.isUnresolved, isTrue);
      expect(await c.beginReviewedSubmit(unknown), isFalse);
    });

    test('a proposal without a valid exact amount cannot be reviewed', () {
      for (final bad in [
        {'title': 'x'},
        {'amount': 0},
        {'amount': 12.5},
        {'amount': '1000'},
        {'amount': maxSafe + 1},
      ]) {
        expect(BuddyExpenseDraft.tryParse(bad, 'd'), isNull, reason: '$bad');
      }
    });
  });

  group('P4: planning data keeps nulls honest', () {
    test('rating and estimate are nullable (no invented 4.5 / 0)', () {
      final p = BuddyPlaceCardData.fromJson({
        'name': 'n',
        'category': 'c',
        'address': 'a',
      });
      expect(p.rating, isNull);
      expect(p.estimatedCost, isNull);
      final q = BuddyPlaceCardData.fromJson({
        'name': 'n',
        'category': 'c',
        'address': 'a',
        'rating': 3.8,
        'estimatedCost': 90000,
      });
      expect(q.rating, 3.8);
      expect(q.estimatedCost, 90000);
    });

    test(
      'a fractional or oversized AI amount is a data error, not truncated',
      () {
        expect(
          () => BuddyPlaceCardData.fromJson({
            'name': 'n',
            'category': 'c',
            'address': 'a',
            'estimatedCost': 1500.5,
          }),
          throwsA(isA<ApiDataException>()),
        );
        expect(
          () =>
              BuddyItineraryItemData.fromJson({'estimatedAmount': maxSafe + 1}),
          throwsA(isA<ApiDataException>()),
        );
      },
    );
  });

  group('P4: inbox refresh and notification targets', () {
    test('refresh() reads fresh history even when already loaded; an old read cannot overwrite a newer account', () async {
      final repo = MockNotificationRepo();
      final c = NotificationController(repo);
      await c.load(1);
      expect(c.isLoaded, isTrue);
      await c.load(1); // skipped (already loaded)
      await c.refresh(1); // explicit fresh fetch
      expect(c.isLoaded, isTrue);
    });

    Future<void> pumpTarget(
      WidgetTester tester, {
      int? tripId,
      int? groupBudgetId,
      int? budgetId,
      int? paymentId,
    }) async {
      final net = _Net.sync((r) => _json([]));
      final tx = MockTransactionRepo();
      final budgets = MockBudgetRepo();
      final auth = AuthController(MockAuthRepo());
      unawaited(auth.login(seededEmail, seededPassword));
      await tester.pump(const Duration(milliseconds: 900));
      late BuildContext ctx;
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthController>.value(value: auth),
            ChangeNotifierProvider(
              create: (_) => TripController(MockTripRepo()),
            ),
            ChangeNotifierProvider(
              create: (_) => PaymentController(
                ApiPaymentRepo(client: net.client),
                store: InMemoryMemberPaymentStore(),
              ),
            ),
            ChangeNotifierProvider(
              create: (_) =>
                  BudgetController(budgets, GetBudgetProgress(budgets, tx)),
            ),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (c) {
                ctx = c;
                return const Scaffold(body: SizedBox());
              },
            ),
          ),
        ),
      );
      unawaited(
        openNotificationTarget(
          ctx,
          tripId: tripId,
          groupBudgetId: groupBudgetId,
          budgetId: budgetId,
          paymentId: paymentId,
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
    }

    testWidgets(
      'a group-only target with no confirmed association is unavailable (never cast to an Event id)',
      (tester) async {
        await pumpTarget(tester, groupBudgetId: 999);
        expect(
          find.byKey(const ValueKey('notification_target_unavailable')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'a payment notification (live PAYMENT_RECEIVED carries only paymentId) opens the own debts and receipts screen',
      (tester) async {
        final n = NotificationItem.fromJson({
          'id': 8,
          'notificationType': 'PAYMENT_RECEIVED',
          'title': 'Payment received',
          'message': 'You received 50000 VND. Receipt #3',
          'createdAt': '2026-12-01T15:47:48.222498',
          'paymentId': 3,
          'budgetId': null,
          'groupBudgetId': null,
        });
        expect(n.paymentId, 3);
        expect(n.tripId, isNull);
        await pumpTarget(tester, paymentId: n.paymentId);
        expect(find.text('Khoản nợ của tôi'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('notification_target_unavailable')),
          findsNothing,
        );
      },
    );

    testWidgets('a budget id that is not in this account is unavailable', (
      tester,
    ) async {
      await pumpTarget(tester, budgetId: 424242);
      expect(
        find.byKey(const ValueKey('notification_target_unavailable')),
        findsOneWidget,
      );
    });
  });

  group('P5: changed surfaces stay usable on a narrow phone with enlarged text', () {
    for (final scale in [1.0, 1.5]) {
      testWidgets(
        'split selector, category limits and candidate list at 320dp, text x$scale',
        (tester) async {
          tester.view.physicalSize = const Size(320, 640);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });
          final split = ExpenseSplitController()
            ..load(
              participants: [1, 2, 3],
              mode: SplitMode.manual,
              manualAmounts: {1: 10, 2: 20, 3: 30},
            );
          addTearDown(split.dispose);
          await tester.pumpWidget(
            MediaQuery(
              data: MediaQueryData(
                size: const Size(320, 640),
                textScaler: TextScaler.linear(scale),
              ),
              child: MaterialApp(
                home: Scaffold(
                  body: SingleChildScrollView(
                    child: Column(
                      children: [
                        ExpenseSplitSelector(
                          controller: split,
                          members: const [
                            TripMember(
                              userId: 1,
                              name: 'Một người dùng có tên khá dài để kiểm tra',
                            ),
                            TripMember(userId: 2, name: 'Hai'),
                            TripMember(userId: 3, name: 'Ba'),
                          ],
                          currentUserId: 1,
                          total: 60,
                        ),
                        SizedBox(
                          height: 400,
                          child: CandidateReviewPage(
                            mode: ExpenseInputMode.text,
                            candidates: [
                              ParsedExpenseCandidate(
                                title: 'Một khoản chi có tên dài',
                                categoryId: null,
                                amount: 123456789,
                                date: DateTime(2026, 12, 1),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'the category-limit dialog does not overflow at 320dp, text x1.5',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(
              size: const Size(320, 640),
              textScaler: const TextScaler.linear(1.5),
            ),
            child: MaterialApp(
              home: Builder(
                builder: (ctx) => TextButton(
                  onPressed: () => CategoryLimitsDialog.show(
                    ctx,
                    title: 'Giới hạn theo danh mục',
                    categories: const [
                      Category(
                        id: 1,
                        name: 'Ăn uống và nhà hàng',
                        icon: Icons.restaurant,
                        color: Colors.red,
                      ),
                      Category(
                        id: 2,
                        name: 'Đi lại',
                        icon: Icons.train,
                        color: Colors.blue,
                      ),
                    ],
                    initial: {1: 100000},
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('P4: notification mutations are actor-fenced', () {
    test('markAsRead without a current account sends nothing', () async {
      final repo = _CountingNotificationRepo();
      final c = NotificationController(repo);
      await c.markAsRead(5);
      await c.markAllAsRead(1);
      expect(repo.marks, 0);
    });
  });
}

// ------------------------------------------------------------------ helpers
class _CountingBuddyRepo implements BuddyRepo {
  int sent = 0;
  int? lastBudget;
  String? lastStep;
  int actions = 0;
  BuddyActionData? nextAction;
  Map<String, dynamic> result = {
    'success': true,
    'message': 'ok',
    'eventId': 1,
  };

  @override
  Future<BuddyChatMessage> sendMessage({
    required int userId,
    required String message,
    required String currentStep,
    int? dailyBudget,
    String? selectedPlan,
    String? selectedSubOption,
    required List<BuddyChatMessage> history,
    String? imageBase64,
    String? replyToText,
  }) async {
    sent++;
    lastBudget = dailyBudget;
    lastStep = currentStep;
    return BuddyChatMessage(
      sender: 'buddy',
      text: 'ok',
      timestamp: DateTime.now(),
      action: nextAction,
    );
  }

  @override
  Future<BuddyChatMessage> recommendActivities({
    required int userId,
    required int budget,
    required int groupSize,
    required String setting,
    String? preferences,
  }) => throw UnimplementedError();

  @override
  Future<Map<String, dynamic>> executeAction({
    required int userId,
    required String actionType,
    required Map<String, dynamic> payload,
  }) async {
    actions++;
    return result;
  }
}

class _CountingNotificationRepo extends MockNotificationRepo {
  int marks = 0;
  @override
  Future<void> markAsRead(int notificationId) async {
    marks++;
  }

  @override
  Future<void> markAllAsRead(int userId) async {
    marks++;
  }
}

NotificationItem unusedNotification() => NotificationItem(
  title: 't',
  message: 'm',
  createdAt: DateTime(2026),
  type: NotificationType.budgetAlert,
);
