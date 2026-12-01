import 'support/test_session.dart';
import 'support/mock_template_repo.dart';
// FDI-02 / T01 slice S2: account-scoped financial state (FDI-007).
// Held futures stand in for slow network replies; dummy data only.
import 'dart:async';

import 'package:budget_buddy/app.dart';
import 'package:budget_buddy/core/design/theme_controller.dart';
import 'support/mock_wallet_repo.dart';
import 'package:budget_buddy/features/auth/presentation/pages/profile_page.dart';
import 'package:budget_buddy/features/notifications/presentation/controllers/notification_controller.dart';
import 'support/mock_ai_parser_service.dart';
import 'support/mock_auth_repo.dart';
import 'support/mock_budget_repo.dart';
import 'support/mock_category_repo.dart';
import 'support/mock_notification_repo.dart';
import 'package:budget_buddy/domain/repos/transaction_repo.dart';
import 'support/mock_transaction_repo.dart';
import 'support/mock_trip_repo.dart';
import 'package:budget_buddy/domain/entities/activity_template.dart';
import 'package:budget_buddy/domain/entities/budget.dart';
import 'package:budget_buddy/domain/entities/transaction.dart';
import 'package:budget_buddy/domain/entities/wallet.dart';
import 'package:budget_buddy/domain/repos/budget_repo.dart';
import 'package:budget_buddy/domain/repos/template_repo.dart';
import 'package:budget_buddy/domain/repos/wallet_repo.dart';
import 'package:budget_buddy/domain/usecases/budget_usecases.dart';
import 'package:budget_buddy/domain/usecases/dashboard_usecases.dart';
import 'package:budget_buddy/domain/usecases/transaction_usecases.dart';
import 'package:budget_buddy/features/ai_buddy/presentation/controllers/buddy_controller.dart';
import 'package:budget_buddy/features/auth/presentation/controllers/auth_controller.dart';
import 'package:budget_buddy/features/budgets/presentation/controllers/budget_controller.dart';
import 'package:budget_buddy/features/dashboard/presentation/controllers/dashboard_controller.dart';
import 'package:budget_buddy/features/templates/presentation/controllers/template_controller.dart';
import 'package:budget_buddy/features/transactions/presentation/controllers/transaction_controller.dart';
import 'package:budget_buddy/features/wallets/presentation/controllers/wallet_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Records every call of a method and lets the test complete each one.
class _Calls<T> {
  final calls = <({int user, Completer<T> done})>[];
  Future<T> start(int user) {
    final c = Completer<T>();
    calls.add((user: user, done: c));
    return c.future;
  }

  void ok(int index, T value) => calls[index].done.complete(value);
  void fail(int index) => calls[index].done.completeError(Exception('down'));
}

Wallet _w(int user, int id, String name) =>
    Wallet(id: id, userId: user, name: name, balance: 1000 * id);

Transaction _tx(int user, int id) => Transaction(
  id: id,
  userId: user,
  categoryId: 1,
  amount: 1000 * id,
  date: DateTime(2026, 12, 1),
  title: 'tx $id of user $user',
  createdAt: DateTime(2026, 12, 1),
);

class _WalletRepo implements WalletRepo {
  final reads = _Calls<List<Wallet>>();
  @override
  Future<List<Wallet>> getWallets(int userId) => reads.start(userId);
  @override
  Future<Wallet> createWallet(Wallet wallet) async => wallet;
  @override
  Future<Wallet> updateWallet(Wallet wallet) async => wallet;
  @override
  Future<Wallet> syncWallet(int userId, int walletId) async =>
      _w(userId, walletId, 's');
  @override
  Future<void> deleteWallet(int userId, int walletId) async {}
  @override
  Future<void> transfer({
    required int userId,
    required int fromWalletId,
    required int toWalletId,
    required int amount,
    String? idempotencyKey,
  }) async {}
}

class _TemplateRepo implements TemplateRepo {
  final reads = _Calls<List<ActivityTemplate>>();
  @override
  Future<List<ActivityTemplate>> getTemplates() => reads.start(0);
  @override
  Future<ActivityTemplate> addTemplate(ActivityTemplate t) async =>
      t.copyWith(id: 99);
  @override
  Future<ActivityTemplate> updateTemplate(ActivityTemplate t) async => t;
  @override
  Future<void> deleteTemplate(int id) async {}
}

class _GetTransactions implements GetTransactions {
  final reads = _Calls<List<Transaction>>();
  @override
  Future<List<Transaction>> call(int userId) => reads.start(userId);
}

class _AddTx implements AddTransaction {
  @override
  Future<Transaction> call(Transaction t) async => t.copyWith(id: 500);
}

class _UpdTx implements UpdateTransaction {
  @override
  Future<Transaction> call(Transaction t) async => t;
}

class _DelTx implements DeleteTransaction {
  @override
  Future<void> call(int id) async {}
}

class _Summary implements GetDashboardSummary {
  final reads = _Calls<DashboardSummary>();
  @override
  Future<DashboardSummary> call(int userId, int year, int month) =>
      reads.start(userId);
}

class _Trend implements GetMonthlyTrend {
  @override
  Future<List<MonthlyPoint>> call(int userId, {int months = 6}) async => [];
}

class _BudgetRepoFake implements BudgetRepo {
  final reads = _Calls<List<Budget>>();
  @override
  Future<List<Budget>> getBudgets(int userId) => reads.start(userId);
  @override
  Future<Budget?> getBudgetForMonth(int u, int y, int m) async => null;
  @override
  Future<Budget> addBudget(Budget b) async => b.copyWith(id: 77);
  @override
  Future<Budget> updateBudget(Budget b) async => b;
  @override
  Future<void> deleteBudget(int id) async {}
}

class _Progress implements GetBudgetProgress {
  @override
  Future<BudgetProgress?> call(int userId, int year, int month) async => null;
}

DashboardSummary _summary(int total) => DashboardSummary(
  currentMonthTotal: total,
  budgetUsedPercent: 0,
  categoryBreakdown: const {},
  recentTransactions: const [],
  weeklyData: const [],
);

Budget _budget(int user, int limit) => Budget(
  id: user,
  userId: user,
  year: DateTime.now().year,
  month: DateTime.now().month,
  totalLimit: limit,
  createdAt: DateTime(2026, 1, 1),
);

Future<void> _tick() => Future<void>.delayed(Duration.zero);

class _CountingWalletRepo implements WalletRepo {
  final reads = _Calls<List<Wallet>>();
  int writes = 0;
  @override
  Future<List<Wallet>> getWallets(int userId) => reads.start(userId);
  @override
  Future<Wallet> createWallet(Wallet wallet) async {
    writes++;
    return wallet;
  }

  @override
  Future<Wallet> updateWallet(Wallet wallet) async {
    writes++;
    return wallet;
  }

  @override
  Future<Wallet> syncWallet(int userId, int walletId) async {
    writes++;
    return _w(userId, walletId, 's');
  }

  @override
  Future<void> deleteWallet(int userId, int walletId) async {
    writes++;
  }

  @override
  Future<void> transfer({
    required int userId,
    required int fromWalletId,
    required int toWalletId,
    required int amount,
    String? idempotencyKey,
  }) async {
    writes++;
  }
}

class _CountingAdd implements AddTransaction {
  int calls = 0;
  @override
  Future<Transaction> call(Transaction t) async {
    calls++;
    return t.copyWith(id: 500);
  }
}

class _CBudgetRepo implements BudgetRepo {
  final reads = _Calls<List<Budget>>();
  int adds = 0;
  bool failAdd = false;
  @override
  Future<List<Budget>> getBudgets(int userId) => reads.start(userId);
  @override
  Future<Budget?> getBudgetForMonth(int u, int y, int m) async => null;
  @override
  Future<Budget> addBudget(Budget b) async {
    adds++;
    if (failAdd) throw Exception('write failed');
    return b.copyWith(id: 77);
  }

  @override
  Future<Budget> updateBudget(Budget b) async => b;
  @override
  Future<void> deleteBudget(int id) async {}
}

class _HeldProgress implements GetBudgetProgress {
  final reads = _Calls<BudgetProgress?>();
  @override
  Future<BudgetProgress?> call(int userId, int year, int month) =>
      reads.start(userId);
}

BudgetProgress _bp(int percent) => BudgetProgress(
  budget: _budget(1, 1000),
  totalSpent: percent,
  percentUsed: percent,
  categoryProgress: const [],
);

void main() {
  group('WalletController (W1)', () {
    test(
      'A completion after logout/B login cannot change B (either order)',
      () async {
        for (final aLast in [true, false]) {
          final repo = _WalletRepo();
          final c = WalletController(repo);
          final a = c.loadWallets(1);
          c.clear(); // logout
          c.activate(); // what app.dart does when B is authenticated
          final b = c.loadWallets(2); // B signs in
          if (aLast) {
            repo.reads.ok(1, [_w(2, 20, 'B wallet')]);
            repo.reads.ok(0, [_w(1, 10, 'A wallet')]); // late A reply
          } else {
            repo.reads.ok(0, [_w(1, 10, 'A wallet')]);
            repo.reads.ok(1, [_w(2, 20, 'B wallet')]);
          }
          await Future.wait([a, b]);
          expect(c.wallets.map((w) => w.name), ['B wallet']);
          expect(c.currentUserId, 2);
          expect(c.isLoading, isFalse);
        }
      },
    );

    test(
      'A data never visible while B loads or fails (observed on every notify)',
      () async {
        final repo = _WalletRepo();
        final c = WalletController(repo);
        final a = c.loadWallets(1);
        repo.reads.ok(0, [_w(1, 10, 'A wallet')]);
        await a;
        final seen = <List<String>>[];
        c.addListener(() => seen.add(c.wallets.map((w) => w.name).toList()));
        c.clear();
        c.activate(); // what app.dart does when B is authenticated
        final b = c.loadWallets(2);
        repo.reads.fail(1);
        await b;
        expect(seen, isNotEmpty);
        expect(seen.expand((l) => l), isNot(contains('A wallet')));
        expect(c.wallets, isEmpty);
        expect(c.error, isNotNull);
      },
    );

    test('same-session out-of-order reads: latest wins', () async {
      final repo = _WalletRepo();
      final c = WalletController(repo);
      final first = c.loadWallets(1);
      final second = c.loadWallets(1);
      repo.reads.ok(1, [_w(1, 2, 'new')]);
      repo.reads.ok(0, [_w(1, 1, 'old')]); // older read resolves last
      await Future.wait([first, second]);
      expect(c.wallets.single.name, 'new');
    });

    test(
      'a write finishing after logout does not reload or edit state',
      () async {
        final repo = _WalletRepo();
        final c = WalletController(repo);
        final w = c.deleteWallet(1, 5);
        c.clear();
        expect(await w, isTrue); // reported to its caller
        expect(repo.reads.calls, isEmpty); // no reload into a cleared account
        expect(c.wallets, isEmpty);
      },
    );
  });

  group('TemplateController (W2)', () {
    test('A completion after logout/B login cannot change B', () async {
      final repo = _TemplateRepo();
      final c = TemplateController(repo);
      const aT = ActivityTemplate(
        name: 'A tpl',
        categoryId: 1,
        emoji: 'a',
        isCustom: true,
      );
      const bT = ActivityTemplate(
        name: 'B tpl',
        categoryId: 1,
        emoji: 'b',
        isCustom: true,
      );
      final a = c.loadTemplates(userId: 1);
      c.clear();
      c.activate(); // what app.dart does when B is authenticated
      final b = c.loadTemplates(userId: 2);
      repo.reads.ok(1, [bT]);
      repo.reads.ok(0, [aT]);
      await Future.wait([a, b]);
      expect(c.templates.map((t) => t.name), ['B tpl']);
      expect(c.currentUserId, 2);
    });

    test('a read started before a write is re-read, not applied', () async {
      final repo = _TemplateRepo();
      final c = TemplateController(repo);
      final load = c.loadTemplates(userId: 1);
      expect(await c.addCustomTemplate(name: 'new', categoryId: 1), isTrue);
      repo.reads.ok(0, const []); // pre-mutation read resolves late
      await _tick();
      expect(repo.reads.calls.length, 2); // re-read issued
      expect(c.templates.map((t) => t.name), ['new']); // not overwritten
      repo.reads.ok(1, [
        const ActivityTemplate(
          id: 99,
          name: 'new',
          categoryId: 1,
          emoji: '📝',
          isCustom: true,
        ),
      ]);
      await load;
      expect(c.templates.map((t) => t.name), ['new']);
    });
  });

  group('DashboardController (W3)', () {
    test(
      'A completion after logout/B login cannot change B; no A data on failure',
      () async {
        final sum = _Summary();
        final c = DashboardController(sum, _Trend());
        final a = c.load(1);
        c.clear();
        c.activate(); // what app.dart does when B is authenticated
        final b = c.load(2);
        sum.reads.ok(0, _summary(111)); // late A
        await _tick();
        expect(c.summary, isNull); // A's late reply ignored
        sum.reads.fail(1);
        await Future.wait([a, b]);
        expect(c.summary, isNull);
        expect(c.state, LoadState.error);
        expect(c.currentUserId, 2);
      },
    );

    test('same-session latest read wins', () async {
      final sum = _Summary();
      final c = DashboardController(sum, _Trend());
      final f1 = c.load(1);
      final f2 = c.load(1);
      sum.reads.ok(1, _summary(2));
      sum.reads.ok(0, _summary(1));
      await Future.wait([f1, f2]);
      expect(c.summary!.currentMonthTotal, 2);
    });
  });

  group('BudgetController (W4)', () {
    test('A completion after logout/B login cannot change B', () async {
      final repo = _BudgetRepoFake();
      final c = BudgetController(repo, _Progress());
      final a = c.load(1);
      c.clear();
      c.activate(); // what app.dart does when B is authenticated
      final b = c.load(2);
      repo.reads.ok(1, [_budget(2, 2000)]);
      repo.reads.ok(0, [_budget(1, 1000)]);
      await Future.wait([a, b]);
      expect(c.budgets.map((x) => x.userId), [2]);
      expect(c.currentUserId, 2);
    });

    test('a read started before a save is re-read, not applied', () async {
      final repo = _BudgetRepoFake();
      final c = BudgetController(repo, _Progress());
      final load = c.load(1);
      final saved = await c.saveBudget(
        userId: 1,
        totalLimit: 5000,
        categoryLimits: const [],
      );
      expect(saved, isTrue);
      repo.reads.ok(0, const []); // pre-save read
      await _tick();
      expect(repo.reads.calls.length, 2);
      expect(c.budgets.single.id, 77); // the saved budget is still there
      repo.reads.ok(1, [_budget(1, 5000).copyWith(id: 77)]);
      await load;
      expect(c.budgets.single.id, 77);
    });
  });

  group('TransactionController (W5, W7)', () {
    TransactionController make(_GetTransactions g) => TransactionController(
      g,
      _AddTx(),
      _UpdTx(),
      _DelTx(),
      SearchAndFilterTransactions(),
    );

    test('A completion after logout/B login cannot change B', () async {
      final g = _GetTransactions();
      final c = make(g);
      final a = c.loadTransactions(1);
      c.clear();
      c.activate(); // what app.dart does when B is authenticated
      final b = c.loadTransactions(2);
      g.reads.ok(1, [_tx(2, 2)]);
      g.reads.ok(0, [_tx(1, 1)]);
      await Future.wait([a, b]);
      expect(c.allTransactions.map((t) => t.userId), [2]);
    });

    test('filters and search are reset for the next account', () async {
      final g = _GetTransactions();
      final c = make(g);
      c.updateSearch('secret of A');
      c.clear();
      expect(c.searchQuery, isEmpty);
      expect(c.hasActiveFilters, isFalse);
    });

    test('a read started before an add is re-read, not applied (W7)', () async {
      final g = _GetTransactions();
      final c = make(g);
      final load = c.loadTransactions(1);
      final ok = await c.addTransaction(
        userId: 1,
        categoryId: 1,
        amount: 5,
        date: DateTime(2026, 12, 1),
        title: 'new',
      );
      expect(ok, isTrue);
      g.reads.ok(0, [_tx(1, 1)]); // pre-mutation read resolves late
      await _tick();
      expect(g.reads.calls.length, 2); // re-read issued (a GET, not a write)
      expect(c.allTransactions.map((t) => t.id), contains(500)); // kept
      g.reads.ok(1, [_tx(1, 500), _tx(1, 1)]);
      await load;
      expect(c.allTransactions.map((t) => t.id), [500, 1]);
    });

    test(
      'a write finishing after logout does not edit the new account',
      () async {
        final g = _GetTransactions();
        final c = make(g);
        final f = c.addTransaction(
          userId: 1,
          categoryId: 1,
          amount: 5,
          date: DateTime(2026, 12, 1),
          title: 'x',
        );
        c.clear();
        expect(await f, isTrue);
        expect(c.allTransactions, isEmpty);
      },
    );

    test('same-session out-of-order reads: latest wins', () async {
      final g = _GetTransactions();
      final c = make(g);
      final f1 = c.loadTransactions(1);
      final f2 = c.loadTransactions(1);
      g.reads.ok(1, [_tx(1, 2)]);
      g.reads.ok(0, [_tx(1, 1)]);
      await Future.wait([f1, f2]);
      expect(c.allTransactions.single.id, 2);
    });
  });

  group('app wiring (central clear, W6)', () {
    testWidgets(
      'logout wipes every account-scoped controller; same-account notifications do not reload',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final auth = AuthController(MockAuthRepo());
        await tester.pumpWidget(
          BudgetBuddyApp(
            authRepo: MockAuthRepo(),
            authController: auth,
            categoryRepo: MockCategoryRepo(),
            transactionRepo: MockTransactionRepo(),
            budgetRepo: MockBudgetRepo(),
            tripRepo: MockTripRepo(),
            notificationRepo: MockNotificationRepo(),
            aiParser: MockAiParserService(),
            walletRepo: MockWalletRepo(),
            templateRepo: MockTemplateRepo(),
          ),
        );
        await tester.pump(const Duration(milliseconds: 1100));
        final ctx = tester.element(find.byType(MaterialApp));
        final wallets = ctx.read<WalletController>();
        final buddy = ctx.read<BuddyController>();

        auth.login(seededEmail, seededPassword); // fake repo uses timers: drive with pump
        await tester.pump(const Duration(seconds: 2));
        expect(wallets.wallets, isNotEmpty);
        expect(wallets.currentUserId, auth.user!.id);
        expect(buddy.ownerId, auth.user!.id);

        // Profile/notification churn for the same account must not reload.
        final loads = wallets.currentUserId;
        auth.clearError();
        await tester.pump();
        expect(wallets.currentUserId, loads);

        // Put data into the controllers that pages normally load.
        ctx.read<TransactionController>().loadTransactions(auth.user!.id);
        await tester.pump(const Duration(seconds: 2));
        expect(ctx.read<TransactionController>().allTransactions, isNotEmpty);

        auth.logout();
        await tester.pump(const Duration(seconds: 1));
        expect(wallets.wallets, isEmpty);
        expect(wallets.currentUserId, isNull);
        expect(ctx.read<TemplateController>().templates, isEmpty);
        expect(ctx.read<TransactionController>().allTransactions, isEmpty);
        expect(ctx.read<DashboardController>().summary, isNull);
        expect(ctx.read<BudgetController>().budgets, isEmpty);
        expect(buddy.ownerId, isNull);
        expect(buddy.messages, isEmpty);
      },
    );
  });

  // ---------------------------------------------------------------------------
  // FDI-02 / T01.1 regressions (R2 financial barrier, R4 progress arbitration)
  // ---------------------------------------------------------------------------
  group('R2: a cleared (logged-out) controller refuses new work', () {
    test('wallet: no load, no write; re-opened by activate()', () async {
      final repo = _CountingWalletRepo();
      final c = WalletController(repo);
      c.clear();
      expect(await c.createWallet(_w(1, 1, 'x')), isFalse);
      expect(await c.updateWallet(_w(1, 1, 'x')), isFalse);
      expect(await c.deleteWallet(1, 1), isFalse);
      expect(await c.syncWallet(1, 1), isFalse);
      expect(
        await c.transfer(userId: 1, fromWalletId: 1, toWalletId: 2, amount: 5),
        isFalse,
      );
      await c.loadWallets(1);
      expect(repo.writes, 0);
      expect(repo.reads.calls, isEmpty); // no read, so no repopulation either
      expect(c.wallets, isEmpty);
      c.activate();
      final load = c.loadWallets(1);
      repo.reads.ok(0, [_w(1, 1, 'mine')]);
      await load;
      expect(c.wallets.single.name, 'mine');
    });

    test('transaction: no add/update/delete/load while closed', () async {
      final get = _GetTransactions();
      final add = _CountingAdd();
      final c = TransactionController(
        get,
        add,
        _UpdTx(),
        _DelTx(),
        SearchAndFilterTransactions(),
      );
      c.clear();
      expect(
        await c.addTransaction(
          userId: 1,
          categoryId: 1,
          amount: 5,
          date: DateTime(2026, 12, 1),
          title: 'x',
        ),
        isFalse,
      );
      expect(await c.updateTransaction(_tx(1, 1)), isFalse);
      expect(await c.deleteTransaction(1), isFalse);
      await c.loadTransactions(1);
      expect(add.calls, 0);
      expect(get.reads.calls, isEmpty);
      expect(c.allTransactions, isEmpty);
    });

    test('template and dashboard: closed controllers start nothing', () async {
      final tpl = _TemplateRepo();
      final t = TemplateController(tpl);
      t.clear();
      expect(await t.addCustomTemplate(name: 'n', categoryId: 1), isFalse);
      expect(await t.deleteCustomTemplate(1), isFalse);
      await t.loadTemplates(userId: 1);
      expect(tpl.reads.calls, isEmpty);

      final sum = _Summary();
      final d = DashboardController(sum, _Trend());
      d.clear();
      await d.load(1);
      expect(sum.reads.calls, isEmpty);
      expect(d.summary, isNull);
    });

    test('budget: no save/load/refresh while closed', () async {
      final repo = _CBudgetRepo();
      final prog = _HeldProgress();
      final c = BudgetController(repo, prog);
      c.clear();
      expect(
        await c.saveBudget(
          userId: 1,
          totalLimit: 5000,
          categoryLimits: const [],
        ),
        isFalse,
      );
      await c.load(1);
      await c.refreshProgress(1);
      expect(repo.adds, 0);
      expect(repo.reads.calls, isEmpty);
      expect(prog.reads.calls, isEmpty);
    });
  });

  group('R4: one progress revision for load, refresh and save', () {
    test(
      'an older refresh cannot overwrite newer post-save progress',
      () async {
        final repo = _CBudgetRepo();
        final prog = _HeldProgress();
        final c = BudgetController(repo, prog);
        final refresh = c.refreshProgress(1); // old read #0 is held
        final save = c.saveBudget(
          userId: 1,
          totalLimit: 5000,
          categoryLimits: const [],
        );
        await _tick();
        expect(
          prog.reads.calls.length,
          2,
        ); // post-save progress read #1 started
        prog.reads.ok(1, _bp(50));
        expect(await save, isTrue);
        prog.reads.ok(0, _bp(10)); // the older refresh resolves last
        await refresh;
        expect(c.currentProgress?.percentUsed, 50);
      },
    );

    test(
      'a refresh started after a save wins over that save\'s read',
      () async {
        final repo = _CBudgetRepo();
        final prog = _HeldProgress();
        final c = BudgetController(repo, prog);
        final save = c.saveBudget(
          userId: 1,
          totalLimit: 5000,
          categoryLimits: const [],
        );
        await _tick(); // save's progress read #0 is held
        final refresh = c.refreshProgress(1); // newer request #1
        prog.reads.ok(1, _bp(60)); // the newer refresh answers first
        await refresh;
        prog.reads.ok(0, _bp(20)); // the older save read answers last
        expect(await save, isTrue); // the save itself is confirmed regardless
        expect(c.currentProgress?.percentUsed, 60);
      },
    );

    test('load first, refresh second: the refresh result stands', () async {
      final repo = _CBudgetRepo();
      final prog = _HeldProgress();
      final c = BudgetController(repo, prog);
      final load = c.load(1);
      final refresh = c.refreshProgress(1); // progress read #0 (newer request)
      repo.reads.ok(0, [_budget(1, 1000)]); // load proceeds to progress read #1
      await _tick();
      prog.reads.ok(1, _bp(5)); // the older load's progress answer
      await load;
      expect(c.budgets.single.userId, 1); // budgets from the load still apply
      prog.reads.ok(0, _bp(60));
      await refresh;
      expect(c.currentProgress?.percentUsed, 60);
    });

    test('refresh first, load second: the load result stands', () async {
      final repo = _CBudgetRepo();
      final prog = _HeldProgress();
      final c = BudgetController(repo, prog);
      final refresh = c.refreshProgress(1); // read #0 held
      final load = c.load(1); // newer request
      repo.reads.ok(0, [_budget(1, 1000)]);
      await _tick();
      prog.reads.ok(1, _bp(70));
      await load;
      prog.reads.ok(0, _bp(5)); // the older refresh resolves last
      await refresh;
      expect(c.currentProgress?.percentUsed, 70);
    });

    test(
      'a confirmed save stays confirmed when only the progress read fails',
      () async {
        final repo = _CBudgetRepo();
        final prog = _HeldProgress();
        final c = BudgetController(repo, prog);
        final save = c.saveBudget(
          userId: 1,
          totalLimit: 5000,
          categoryLimits: const [],
        );
        await _tick();
        prog.reads.fail(0);
        expect(await save, isTrue);
        expect(c.budgets.single.id, 77);
        expect(c.errorMessage, contains('Đã lưu'));
        expect(c.isSubmitting, isFalse);
      },
    );

    test('a failed write is still reported as a failed save', () async {
      final repo = _CBudgetRepo()..failAdd = true;
      final c = BudgetController(repo, _HeldProgress());
      expect(
        await c.saveBudget(
          userId: 1,
          totalLimit: 5000,
          categoryLimits: const [],
        ),
        isFalse,
      );
      expect(c.budgets, isEmpty);
      expect(c.errorMessage, contains('Không thể lưu'));
    });

    test('corrective re-reads stay bounded (3 reads at most) under repeated writes', () async {
      final repo = _CBudgetRepo();
      final c = BudgetController(repo, _Progress());
      final load = c.load(1);
      for (var i = 0; i < 3; i++) {
        await _tick();
        expect(
          await c.saveBudget(
            userId: 1,
            totalLimit: 5000 + i,
            categoryLimits: const [],
          ),
          isTrue,
        );
        repo.reads.ok(i, const []); // the pending read predates that write
      }
      await load;
      expect(repo.reads.calls.length, 3);
      expect(c.state, BudgetLoadState.loaded);
    });
  });

  group('R2: visible interaction boundary during a held logout', () {
    testWidgets('profile edit control is disabled and opens nothing', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final hook = Completer<void>();
      final auth = AuthController(
        MockAuthRepo(),
        onPreLogout: () => hook.future,
      );
      auth.login(seededEmail, seededPassword);
      await tester.pump(const Duration(seconds: 1));
      expect(auth.isAuthenticated, isTrue);
      final budgetRepo = MockBudgetRepo();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthController>.value(value: auth),
            ChangeNotifierProvider(
              create: (_) => BudgetController(
                budgetRepo,
                GetBudgetProgress(budgetRepo, MockTransactionRepo()),
              ),
            ),
            ChangeNotifierProvider(
              create: (_) => WalletController(MockWalletRepo()),
            ),
            ChangeNotifierProvider(
              create: (_) => NotificationController(MockNotificationRepo()),
            ),
            ChangeNotifierProvider(create: (_) => ThemeController()),
          ],
          child: const MaterialApp(home: ProfilePage()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      final edit = find.widgetWithText(OutlinedButton, 'Chỉnh sửa hồ sơ');
      expect(edit, findsOneWidget);
      expect(tester.widget<OutlinedButton>(edit).onPressed, isNotNull);

      auth.logout(); // held at the pre-logout hook: remote cleanup not done
      await tester.pump();
      expect(auth.isLoggingOut, isTrue);
      expect(tester.widget<OutlinedButton>(edit).onPressed, isNull);
      await tester.tap(edit, warnIfMissed: false);
      await tester.pump();
      expect(find.byType(AlertDialog), findsNothing); // no profile form opened

      hook.complete();
      await tester.pump(const Duration(seconds: 4));
    });
  });
}
