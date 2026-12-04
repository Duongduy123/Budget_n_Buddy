import 'package:budget_buddy/domain/entities/expense_allocation.dart';
import 'package:budget_buddy/domain/entities/transaction.dart';
import 'package:budget_buddy/domain/entities/trip.dart';
import 'package:budget_buddy/domain/repos/trip_repo.dart';
import 'package:budget_buddy/features/trips/presentation/widgets/expense_detail_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/mock_trip_repo.dart';

class _SplitRepo extends MockTripRepo {
  int calls = 0;
  bool fail = false;

  @override
  Future<List<ExpenseSplitShare>?> getTransactionSplits(int g, int t) async {
    calls++;
    if (fail) throw Exception('API Error [500]: {}');
    return const [
      ExpenseSplitShare(userId: 1, shareAmount: 60000, settled: true),
      ExpenseSplitShare(userId: 2, shareAmount: 30000),
    ];
  }
}

Trip _trip() => Trip(
  id: 7,
  name: 'Đà Lạt',
  ownerId: 1,
  startDate: DateTime(2026, 12, 8),
  endDate: DateTime(2026, 12, 11),
  createdAt: DateTime(2026, 12, 1),
  groupBudgetId: 70,
  members: const [
    TripMember(userId: 1, name: 'An'),
    TripMember(userId: 2, name: 'Bình'),
  ],
);

Transaction _tx() => Transaction(
  id: 5,
  userId: 1,
  categoryId: 3,
  amount: 90000,
  date: DateTime(2026, 12, 9),
  title: 'Lẩu',
  tripId: 7,
  paidByUserId: 1,
  createdAt: DateTime(2026, 12, 9),
);

Future<void> _open(WidgetTester tester, _SplitRepo repo) async {
  await tester.pumpWidget(
    Provider<TripRepo>.value(
      value: repo,
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => ExpenseDetailSheet.show(
                context,
                trip: _trip(),
                tx: _tx(),
                categoryName: 'Ăn uống',
                payerName: 'An',
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows amount, payer, category and the server splits with names', (tester) async {
    final repo = _SplitRepo();
    await _open(tester, repo);
    expect(find.byKey(const ValueKey('expense_detail_sheet')), findsOneWidget);
    expect(find.text('Lẩu'), findsOneWidget);
    expect(find.text('Ăn uống'), findsOneWidget);
    expect(find.text('Đà Lạt'), findsOneWidget);
    expect(find.byKey(const ValueKey('expense_split_1')), findsOneWidget);
    expect(find.text('Bình'), findsOneWidget);
    expect(find.text('Đã xong'), findsOneWidget);
    expect(find.text('Chưa xong'), findsOneWidget);
    expect(repo.calls, 1);
  });

  testWidgets('a failed split read shows a retry instead of guessed shares', (tester) async {
    final repo = _SplitRepo()..fail = true;
    await _open(tester, repo);
    expect(find.text('Không tải được phần chia của khoản chi này.'), findsOneWidget);
    expect(find.byKey(const ValueKey('expense_split_1')), findsNothing);
    repo.fail = false;
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('expense_split_2')), findsOneWidget);
  });
}
