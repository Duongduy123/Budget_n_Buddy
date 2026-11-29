import 'package:flutter/material.dart';

import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:budget_buddy/core/services/api_client.dart';
import 'package:budget_buddy/data/repos/api_transaction_repo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:budget_buddy/core/widgets/app_button.dart';
import 'package:budget_buddy/domain/entities/budget.dart';
import 'package:budget_buddy/domain/entities/category.dart';
import 'package:budget_buddy/domain/entities/transaction.dart';
import 'package:budget_buddy/domain/entities/user.dart';
import 'package:budget_buddy/domain/repos/auth_repo.dart';
import 'package:budget_buddy/domain/repos/budget_repo.dart';
import 'package:budget_buddy/domain/repos/category_repo.dart';
import 'package:budget_buddy/domain/repos/transaction_repo.dart';
import 'package:budget_buddy/domain/usecases/budget_usecases.dart';
import 'package:budget_buddy/domain/usecases/dashboard_usecases.dart';
import 'package:budget_buddy/domain/usecases/transaction_usecases.dart';
import 'package:budget_buddy/features/auth/presentation/controllers/auth_controller.dart';
import 'package:budget_buddy/features/budgets/presentation/controllers/budget_controller.dart';
import 'package:budget_buddy/features/budgets/presentation/pages/budgets_page.dart';
import 'package:budget_buddy/features/categories/presentation/controllers/category_controller.dart';
import 'package:budget_buddy/features/dashboard/presentation/controllers/dashboard_controller.dart';
import 'package:budget_buddy/features/transactions/presentation/controllers/transaction_controller.dart';
import 'package:budget_buddy/features/transactions/presentation/widgets/add_transaction_sheet.dart';

const actorId = 401;
const categoryId = 907;
final actor = User(
  id: actorId,
  name: 'A',
  email: 'a@example.test',
  createdAt: DateTime(2026),
);

class _Auth extends AuthRepo {
  @override
  Future<User?> getCurrentUser() async => actor;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Categories extends CategoryRepo {
  @override
  Future<List<Category>> getCategories() async => const [
    Category(
      id: categoryId,
      userId: actorId,
      name: 'Food',
      icon: Icons.restaurant,
      color: Colors.orange,
    ),
  ];
}

class _Transactions extends TransactionRepo {
  List<Transaction> rows = [];
  Transaction? updated;
  int creates = 0;
  @override
  Future<List<Transaction>> getTransactions(int userId) async => rows;
  @override
  Future<List<Transaction>> getTransactionsByMonth(
    int userId,
    int year,
    int month,
  ) async => rows
      .where((tx) => tx.date.year == year && tx.date.month == month)
      .toList();
  @override
  Future<Transaction> updateTransaction(Transaction transaction) async {
    updated = transaction;
    rows = [transaction];
    return transaction;
  }

  @override
  Future<Transaction> addTransaction(Transaction transaction) async {
    creates++;
    return transaction;
  }

  @override
  Future<int> getTotalSpendingForMonth(int userId, int year, int month) async =>
      (await getTransactionsByMonth(
        userId,
        year,
        month,
      )).fold<int>(0, (sum, tx) => sum + tx.amount);
  @override
  Future<Map<int, int>> getSpendingByCategory(
    int userId,
    int year,
    int month,
  ) async => {};
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Budgets extends BudgetRepo {
  Budget? budget;
  Budget? updated;
  @override
  Future<List<Budget>> getBudgets(int userId) async => [?budget];
  @override
  Future<Budget?> getBudgetForMonth(int userId, int year, int month) async =>
      budget?.year == year && budget?.month == month ? budget : null;
  @override
  Future<Budget> updateBudget(Budget value) async {
    updated = value;
    budget = value;
    return value;
  }

  @override
  Future<Budget> addBudget(Budget value) async {
    budget = value;
    return value;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<Widget> _harness(
  _Transactions transactions,
  _Budgets budgets,
  Widget child,
) async {
  final auth = AuthController(_Auth());
  await auth.checkAuth();
  final categories = CategoryController(_Categories());
  await categories.loadCategories(actorId);
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: auth),
      ChangeNotifierProvider.value(value: categories),
      ChangeNotifierProvider(
        create: (_) => TransactionController(
          GetTransactions(transactions),
          AddTransaction(transactions),
          UpdateTransaction(transactions),
          DeleteTransaction(transactions),
          SearchAndFilterTransactions(),
        ),
      ),
      ChangeNotifierProvider(
        create: (_) =>
            BudgetController(budgets, GetBudgetProgress(budgets, transactions)),
      ),
      ChangeNotifierProvider(
        create: (_) => DashboardController(
          GetDashboardSummary(transactions, budgets),
          GetMonthlyTrend(transactions),
        ),
      ),
    ],
    child: MaterialApp(home: child),
  );
}

void main() {
  test('API update explicitly clears wallet and event associations', () async {
    Map<String, dynamic>? sent;
    final client = ApiClient(
      client: MockClient((request) async {
        expect(request.method, 'PUT');
        expect(request.url.path.endsWith('/811'), isTrue);
        sent = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode(sent),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    client.setAuthToken('test-bearer');
    final repo = ApiTransactionRepo(client: client);
    final saved = await repo.updateTransaction(
      Transaction(
        id: 811,
        userId: actorId,
        categoryId: categoryId,
        amount: 55000,
        date: DateTime(2026, 11, 7, 12),
        title: 'Lunch',
        createdAt: DateTime(2026, 11),
      ),
    );
    expect(sent!.containsKey('walletId'), isTrue);
    expect(sent!['walletId'], isNull);
    expect(sent!.containsKey('tripId'), isTrue);
    expect(sent!['tripId'], isNull);
    expect(saved.id, 811);
    expect(saved.walletId, isNull);
    expect(saved.tripId, isNull);
  });
  test(
    'weekly buckets include day seven noon and the final month day once',
    () async {
      final transactions = _Transactions();
      Transaction expense(int id, DateTime date, int amount) => Transaction(
        id: id,
        userId: actorId,
        categoryId: categoryId,
        amount: amount,
        date: date,
        title: 'Food',
        createdAt: date,
      );
      transactions.rows = [
        expense(811, DateTime(2026, 12, 7, 12), 45000),
        expense(812, DateTime(2026, 12, 8), 10000),
        expense(813, DateTime(2026, 12, 31, 23, 59), 25000),
        expense(814, DateTime(2027, 1, 1), 99999),
      ];
      final summary = await GetDashboardSummary(transactions, _Budgets())(
        actorId,
        2026,
        12,
      );
      expect(summary.currentMonthTotal, 80000);
      expect(summary.weeklyData.first.total, 45000);
      expect(summary.weeklyData[1].total, 10000);
      expect(summary.weeklyData.last.total, 25000);
      expect(
        summary.weeklyData.fold<int>(0, (sum, week) => sum + week.total),
        80000,
      );
    },
  );

  testWidgets(
    'editing expense sheet preserves identity wallet payer and payment method',
    (tester) async {
      final transactions = _Transactions();
      final original = Transaction(
        id: 811,
        userId: actorId,
        categoryId: categoryId,
        walletId: 650,
        paidByUserId: actorId,
        paymentMethod: 'BANK_TRANSFER',
        amount: 45000,
        date: DateTime(2026, 11, 7, 12),
        title: 'Lunch',
        createdAt: DateTime(2026, 11),
      );
      transactions.rows = [original];
      await tester.pumpWidget(
        await _harness(
          transactions,
          _Budgets(),
          Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => AddTransactionSheet.show(
                  context,
                  existingTransaction: original,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, '55000');
      await tester.ensureVisible(find.byType(AppButton));
      await tester.tap(find.byType(AppButton));
      await tester.pumpAndSettle();
      expect(transactions.creates, 0);
      expect(transactions.updated?.id, 811);
      expect(transactions.updated?.amount, 55000);
      expect(transactions.updated?.walletId, 650);
      expect(transactions.updated?.paidByUserId, actorId);
      expect(transactions.updated?.paymentMethod, 'BANK_TRANSFER');
      expect(transactions.updated?.date, original.date);
      expect(transactions.updated?.tripId, isNull);
    },
  );

  testWidgets('clearing last category limit submits an empty list', (
    tester,
  ) async {
    final transactions = _Transactions();
    final budgets = _Budgets();
    final now = DateTime.now();
    budgets.budget = Budget(
      id: 710,
      userId: actorId,
      year: now.year,
      month: now.month,
      totalLimit: 1000000,
      categoryLimits: const [
        CategoryBudgetLimit(categoryId: categoryId, limit: 500000),
      ],
      createdAt: now,
    );
    await tester.pumpWidget(
      await _harness(transactions, budgets, const BudgetsPage()),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.edit_calendar_outlined));
    await tester.pumpAndSettle();
    final limit = find.byKey(const ValueKey('category-limit-907'));
    expect(limit, findsOneWidget);
    await tester.enterText(limit, '');
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(budgets.updated?.id, 710);
    expect(budgets.updated?.categoryLimits, isEmpty);
    expect(budgets.updated?.totalLimit, 1000000);
  });
}
