// FDI-BATCH-02 / T02: wallet form dialogs validate the ORIGINAL text, keep it,
// show an inline message and send no request until the input is exact.
import 'dart:async';

import 'package:budget_buddy/domain/entities/budget.dart';
import 'package:budget_buddy/domain/entities/wallet.dart';
import 'package:budget_buddy/domain/usecases/budget_usecases.dart';
import 'package:budget_buddy/domain/usecases/dashboard_usecases.dart';
import 'package:budget_buddy/features/budgets/presentation/controllers/budget_controller.dart';
import 'package:budget_buddy/features/budgets/presentation/pages/budgets_page.dart';
import 'package:budget_buddy/features/categories/presentation/controllers/category_controller.dart';
import 'package:budget_buddy/features/dashboard/presentation/controllers/dashboard_controller.dart';
import 'package:budget_buddy/domain/repos/wallet_repo.dart';
import 'package:budget_buddy/features/auth/presentation/controllers/auth_controller.dart';
import 'package:budget_buddy/features/notifications/presentation/controllers/notification_controller.dart';
import 'package:budget_buddy/features/wallets/presentation/controllers/wallet_controller.dart';
import 'package:budget_buddy/features/wallets/presentation/pages/wallets_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/mock_auth_repo.dart';
import 'support/mock_budget_repo.dart';
import 'support/mock_category_repo.dart';
import 'support/mock_transaction_repo.dart';
import 'support/mock_notification_repo.dart';
import 'support/test_session.dart';

class _RecordingWalletRepo implements WalletRepo {
  final List<Wallet> created = [];
  final List<Map<String, int>> transfers = [];
  final List<Wallet> wallets = [
    const Wallet(
      id: 1,
      userId: 1,
      name: 'Ví A',
      walletType: 'CASH',
      balance: 900,
    ),
    const Wallet(
      id: 2,
      userId: 1,
      name: 'Ví B',
      walletType: 'CASH',
      balance: 100,
    ),
  ];

  @override
  Future<List<Wallet>> getWallets(int userId) async => List.of(wallets);
  @override
  Future<Wallet> createWallet(Wallet w) async {
    created.add(w);
    return w.copyWith(id: 99);
  }

  @override
  Future<Wallet> updateWallet(Wallet w) async => w;
  @override
  Future<Wallet> syncWallet(int userId, int walletId) async => wallets.first;
  @override
  Future<void> deleteWallet(int userId, int walletId) async {}
  @override
  Future<void> transfer({
    required int userId,
    required int fromWalletId,
    required int toWalletId,
    required int amount,
    String? idempotencyKey,
  }) async {
    transfers.add({'from': fromWalletId, 'to': toWalletId, 'amount': amount});
  }
}

Future<_RecordingWalletRepo> _pumpWalletsPage(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  await tester.binding.setSurfaceSize(const Size(390, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final repo = _RecordingWalletRepo();
  final auth = AuthController(MockAuthRepo());
  unawaited(auth.login(seededEmail, seededPassword));
  await tester.pump(const Duration(milliseconds: 900));
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthController>.value(value: auth),
        ChangeNotifierProvider(create: (_) => WalletController(repo)),
        ChangeNotifierProvider(
          create: (_) => NotificationController(MockNotificationRepo()),
        ),
      ],
      child: const MaterialApp(home: WalletsPage()),
    ),
  );
  await tester.pump(const Duration(milliseconds: 600));
  return repo;
}

Finder _field(String label) => find.widgetWithText(TextField, label);

void main() {
  group('wallet create dialog: opening balance', () {
    Future<void> openCreate(WidgetTester tester) async {
      await tester.tap(find.text('Thêm ví').first);
      await tester.pump(const Duration(milliseconds: 400));
      expect(_field('Số dư hiện tại (₫)'), findsOneWidget);
    }

    testWidgets(
      'invalid text keeps the dialog open, shows an error and sends nothing',
      (tester) async {
        final repo = await _pumpWalletsPage(tester);
        await openCreate(tester);
        for (final bad in [
          '40000.9',
          '-500',
          'abc',
          '1,000',
          '',
          '9007199254740992',
        ]) {
          await tester.enterText(_field('Số dư hiện tại (₫)'), bad);
          await tester.tap(find.text('Lưu'));
          await tester.pump();
          expect(
            find.byType(AlertDialog),
            findsOneWidget,
            reason: 'input "$bad"',
          );
          // The typed text is retained exactly (not stripped or reset).
          expect(
            tester
                .widget<TextField>(_field('Số dư hiện tại (₫)'))
                .controller!
                .text,
            bad,
          );
          expect(
            tester
                .widget<TextField>(_field('Số dư hiện tại (₫)'))
                .decoration!
                .errorText,
            isNotNull,
            reason: 'inline message for "$bad"',
          );
          expect(repo.created, isEmpty, reason: 'input "$bad"');
        }
      },
    );

    testWidgets('an explicit zero opening balance is sent as exactly 0', (
      tester,
    ) async {
      final repo = await _pumpWalletsPage(tester);
      await openCreate(tester);
      await tester.enterText(_field('Số dư hiện tại (₫)'), ' 0 ');
      await tester.tap(find.text('Lưu'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(repo.created.single.balance, 0);
    });

    testWidgets('the safe maximum is sent unchanged', (tester) async {
      final repo = await _pumpWalletsPage(tester);
      await openCreate(tester);
      await tester.enterText(_field('Số dư hiện tại (₫)'), '9007199254740991');
      await tester.tap(find.text('Lưu'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(repo.created.single.balance, 9007199254740991);
    });
  });

  group('wallet transfer dialog', () {
    Future<void> openTransfer(WidgetTester tester) async {
      await tester.tap(find.text('Chuyển tiền').first);
      await tester.pump(const Duration(milliseconds: 400));
      expect(_field('Số tiền chuyển (₫)'), findsOneWidget);
    }

    testWidgets(
      '40000.9 / -500 / abc / 0 / empty / overflow never become another amount',
      (tester) async {
        final repo = await _pumpWalletsPage(tester);
        await openTransfer(tester);
        for (final bad in [
          '40000.9',
          '-500',
          'abc',
          '0',
          '',
          '9007199254740992',
          '40k',
        ]) {
          await tester.enterText(_field('Số tiền chuyển (₫)'), bad);
          await tester.tap(find.text('Chuyển').last);
          await tester.pump();
          expect(
            find.byType(AlertDialog),
            findsOneWidget,
            reason: 'input "$bad"',
          );
          expect(
            tester
                .widget<TextField>(_field('Số tiền chuyển (₫)'))
                .controller!
                .text,
            bad,
          );
          expect(
            tester
                .widget<TextField>(_field('Số tiền chuyển (₫)'))
                .decoration!
                .errorText,
            isNotNull,
          );
          expect(repo.transfers, isEmpty, reason: 'input "$bad"');
        }
      },
    );

    testWidgets(
      'an exact amount is transferred unchanged with the chosen wallets',
      (tester) async {
        final repo = await _pumpWalletsPage(tester);
        await openTransfer(tester);
        await tester.enterText(_field('Số tiền chuyển (₫)'), '  40000 ');
        await tester.tap(find.text('Chuyển').last);
        await tester.pump(const Duration(milliseconds: 400));
        expect(repo.transfers.single['amount'], 40000);
        expect(
          repo.transfers.single['from'] != repo.transfers.single['to'],
          isTrue,
        );
      },
    );
  });

  group('budget limit dialog', () {
    testWidgets(
      'invalid text keeps the dialog and text and saves nothing; exact text saves',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        await tester.binding.setSurfaceSize(const Size(1100, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final budgetRepo = _RecordingBudgetRepo();
        final txRepo = MockTransactionRepo();
        final auth = AuthController(MockAuthRepo());
        unawaited(auth.login(seededEmail, seededPassword));
        await tester.pump(const Duration(milliseconds: 900));
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthController>.value(value: auth),
              ChangeNotifierProvider(
                create: (_) => BudgetController(
                  budgetRepo,
                  GetBudgetProgress(budgetRepo, txRepo),
                ),
              ),
              ChangeNotifierProvider(
                create: (_) => DashboardController(
                  GetDashboardSummary(txRepo, budgetRepo),
                  GetMonthlyTrend(txRepo),
                ),
              ),
              ChangeNotifierProvider(
                create: (_) => CategoryController(MockCategoryRepo()),
              ),
            ],
            child: const MaterialApp(home: BudgetsPage()),
          ),
        );
        await tester.pump(const Duration(milliseconds: 800));
        await tester.tap(find.byTooltip('Đặt ngân sách'));
        await tester.pump(const Duration(milliseconds: 400));
        final field = find.widgetWithText(TextField, 'Hạn mức (₫)');
        expect(field, findsOneWidget);

        for (final bad in [
          '5000000.5',
          '-1',
          '5tr',
          '1,000,000',
          '0',
          '',
          '9007199254740992',
        ]) {
          await tester.enterText(field, bad);
          await tester.tap(find.text('Lưu'));
          await tester.pump();
          expect(
            find.byType(AlertDialog),
            findsOneWidget,
            reason: 'input "$bad"',
          );
          expect(tester.widget<TextField>(field).controller!.text, bad);
          expect(budgetRepo.saved, isEmpty, reason: 'input "$bad"');
          await tester.pump(
            const Duration(seconds: 5),
          ); // let the snackbar clear
        }

        await tester.enterText(field, ' 5000000 ');
        await tester.tap(find.text('Lưu'));
        await tester.pump(const Duration(milliseconds: 400));
        expect(budgetRepo.saved.single.totalLimit, 5000000);
      },
    );
  });
}

class _RecordingBudgetRepo extends MockBudgetRepo {
  final List<Budget> saved = [];
  @override
  Future<Budget> addBudget(Budget budget) {
    saved.add(budget);
    return super.addBudget(budget);
  }

  @override
  Future<Budget> updateBudget(Budget budget) {
    saved.add(budget);
    return super.updateBudget(budget);
  }
}
