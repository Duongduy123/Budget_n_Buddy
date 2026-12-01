import 'package:budget_buddy/domain/entities/expense_allocation.dart';
import 'support/mock_template_repo.dart';
import 'support/mock_wallet_repo.dart';
import 'support/test_session.dart';
import 'package:budget_buddy/app.dart';
import 'package:budget_buddy/core/services/ai_parser_service.dart';
import 'support/mock_auth_repo.dart';
import 'support/mock_budget_repo.dart';
import 'support/mock_category_repo.dart';
import 'support/mock_notification_repo.dart';
import 'support/mock_transaction_repo.dart';
import 'support/mock_trip_repo.dart';
import 'package:budget_buddy/domain/entities/transaction.dart';
import 'package:budget_buddy/domain/entities/trip.dart';
import 'package:budget_buddy/features/trips/presentation/pages/trip_detail_page.dart';
import 'package:budget_buddy/features/transactions/presentation/pages/record_expense_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// P3-FINAL-06B.1: Event Details reuses the global expense-entry flow.

class _RecordingTxRepo extends MockTransactionRepo {
  final List<Transaction> added = [];
  bool fail = false;

  @override
  Future<Transaction> addTransaction(Transaction transaction) async {
    if (fail) throw Exception('API Error [422]: rejected');
    added.add(transaction);
    return super.addTransaction(transaction);
  }
}

class _CountingTripRepo extends MockTripRepo {
  int ledgerCalls = 0;

  @override
  Future<List<Transaction>?> getEventTransactions(int tripId) async {
    ledgerCalls++;
    return const [];
  }

  @override
  Future<List<EventMemberSummary>?> getMemberSummaries(int tripId) async =>
      const [];

  @override
  Future<EventSummary?> getEventSummary(int groupBudgetId) async => null;

  @override
  Future<List<ExpenseSplitShare>?> getTransactionSplits(int g, int t) async =>
      null;
}

class _FakeParser implements AiParserService {
  @override
  Future<List<ParsedExpenseCandidate>> parseExpenses(String d) async => [
    ParsedExpenseCandidate(
      title: 'Bữa tối nhóm',
      categoryId: 1,
      amount: 250000,
      date: DateTime(2026, 11, 30),
      note: d,
    ),
  ];

  @override
  Future<List<ParsedExpenseCandidate>> parseExpenseImage({
    required String imageBase64,
    String? imageMimeType,
    String? hint,
  }) async => const [];
}

Future<void> _boot(
  WidgetTester tester,
  _RecordingTxRepo txRepo,
  _CountingTripRepo tripRepo,
) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(
    BudgetBuddyApp(
      authRepo: MockAuthRepo(),
      categoryRepo: MockCategoryRepo(),
      transactionRepo: txRepo,
      budgetRepo: MockBudgetRepo(),
      tripRepo: tripRepo,
      notificationRepo: MockNotificationRepo(),
      aiParser: _FakeParser(),
      walletRepo: MockWalletRepo(),
      templateRepo: MockTemplateRepo(),
    ),
  );
  await tester.pump(const Duration(milliseconds: 1100));
  await signInSeededUser(tester);
  await tester.pumpAndSettle();
}

Future<void> _openDetail(WidgetTester tester) async {
  final ctx = tester.element(find.byKey(const ValueKey('home_hero_balance_label')));
  Navigator.of(ctx).push(
    MaterialPageRoute<void>(builder: (_) => const TripDetailPage(tripId: 1)),
  );
  await tester.pumpAndSettle();
}

Future<void> _openSelector(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('event_add_expense')));
  await tester.pumpAndSettle();
}

Future<void> _textFlow(WidgetTester tester) async {
  await tester.tap(find.text('Phân tích văn bản'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).last, 'bữa tối 250k');
  await tester.tap(find.text('Phân tích'));
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pumpAndSettle();
}

/// Project/Event dropdown (`int?`) and classification dropdown (`String`).
DropdownButtonFormField<int?> _project(WidgetTester tester) => tester
    .widgetList<DropdownButtonFormField<int?>>(
      find.byType(DropdownButtonFormField<int?>, skipOffstage: false),
    )
    .last; // wallet dropdown comes first, project/event second

DropdownButtonFormField<String> _mark(WidgetTester tester) => tester.widget(
  find.byType(DropdownButtonFormField<String>, skipOffstage: false),
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Event Details opens the same 4-option method selector', (
    tester,
  ) async {
    await _boot(tester, _RecordingTxRepo(), _CountingTripRepo());
    await _openDetail(tester);
    await _openSelector(tester);
    for (final t in [
      'Nhập thủ công',
      'Quét hóa đơn',
      'Giọng nói',
      'Phân tích văn bản',
    ]) {
      expect(find.text(t), findsOneWidget);
    }
  });

  testWidgets('manual: event preselected, classified and locked; cancel '
      'creates nothing', (tester) async {
    final tx = _RecordingTxRepo();
    final trips = _CountingTripRepo();
    await _boot(tester, tx, trips);
    await _openDetail(tester);
    final before = trips.ledgerCalls;
    await _openSelector(tester);
    await tester.tap(find.text('Nhập thủ công'));
    await tester.pumpAndSettle();

    expect(find.text('Đà Lạt tháng 12', skipOffstage: false), findsWidgets);
    expect(_mark(tester).initialValue, 'Chi tiêu sự kiện');
    expect(find.text('Sự kiện / Dự án', skipOffstage: false), findsOneWidget);
    expect(_project(tester).onChanged, isNull);
    expect(_mark(tester).onChanged, isNull);
    expect(_mark(tester).initialValue, 'Chi tiêu sự kiện');
    expect(_project(tester).initialValue, 1);

    await tester.state<NavigatorState>(find.byType(Navigator).last).maybePop();
    await tester.pumpAndSettle();
    expect(find.byType(TripDetailPage), findsOneWidget);
    expect(tx.added, isEmpty);
    expect(trips.ledgerCalls, greaterThan(before));
  });

  testWidgets('text analysis keeps the event; save creates exactly one '
      'transaction with the event id and refreshes the ledger', (tester) async {
    final tx = _RecordingTxRepo();
    final trips = _CountingTripRepo();
    await _boot(tester, tx, trips);
    await _openDetail(tester);
    final before = trips.ledgerCalls;
    await _openSelector(tester);
    await _textFlow(tester);

    expect(_mark(tester).initialValue, 'Chi tiêu sự kiện');
    expect(_project(tester).onChanged, isNull);

    await tester.ensureVisible(find.text('Lưu'));
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();

    expect(tx.added, hasLength(1));
    expect(tx.added.single.tripId, 1);
    expect(tx.added.single.paidByUserId, isNotNull);
    expect(tx.added.single.amount, 250000);
    // Final delivery: AI-produced draft => provenance AI; the Event expense
    // carries an EXPLICIT participant list and mode in the same request.
    expect(tx.added.single.inputSource, 'AI');
    expect(tx.added.single.allocation, isNotNull);
    expect(tx.added.single.allocation!.participantUserIds, isNotEmpty);
    expect(find.byType(TripDetailPage), findsOneWidget);
    expect(trips.ledgerCalls, greaterThan(before));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Lưu & thêm tiếp keeps the event context', (tester) async {
    final tx = _RecordingTxRepo();
    await _boot(tester, tx, _CountingTripRepo());
    await _openDetail(tester);
    await _openSelector(tester);
    await _textFlow(tester);

    await tester.ensureVisible(find.text('Lưu & thêm tiếp'));
    await tester.tap(find.text('Lưu & thêm tiếp'));
    await tester.pumpAndSettle();

    expect(tx.added, hasLength(1));
    expect(find.byType(RecordExpensePage), findsOneWidget);
    expect(_mark(tester).initialValue, 'Chi tiêu sự kiện');
    expect(_project(tester).onChanged, isNull);
  });

  testWidgets('failed submission shows feedback and creates nothing', (
    tester,
  ) async {
    final tx = _RecordingTxRepo()..fail = true;
    await _boot(tester, tx, _CountingTripRepo());
    await _openDetail(tester);
    await _openSelector(tester);
    await _textFlow(tester);
    await tester.ensureVisible(find.text('Lưu'));
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Không thể thêm giao dịch'), findsOneWidget);
    expect(tx.added, isEmpty);
    expect(find.byType(RecordExpensePage), findsOneWidget);
  });

  testWidgets('voice and image drafts carrying an event also lock it', (
    tester,
  ) async {
    await _boot(tester, _RecordingTxRepo(), _CountingTripRepo());
    final ctx = tester.element(find.byKey(const ValueKey('home_hero_balance_label')));
    for (final mode in [ExpenseInputMode.voice, ExpenseInputMode.image]) {
      Navigator.of(ctx).push(
        MaterialPageRoute<void>(
          builder: (_) => RecordExpensePage(
            initialDraft: ExpenseDraft(
              date: DateTime(2026, 11, 30),
              tripId: 1,
              sourceMode: mode,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_project(tester).onChanged, isNull);
      expect(_mark(tester).initialValue, 'Chi tiêu sự kiện');
      await tester
          .state<NavigatorState>(find.byType(Navigator).last)
          .maybePop();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('global flow is unchanged: editable and personal by default', (
    tester,
  ) async {
    final tx = _RecordingTxRepo();
    await _boot(tester, tx, _CountingTripRepo());
    final ctx = tester.element(find.byKey(const ValueKey('home_hero_balance_label')));
    Navigator.of(
      ctx,
    ).push(MaterialPageRoute<void>(builder: (_) => const RecordExpensePage()));
    await tester.pumpAndSettle();
    expect(
      find.text('Sự kiện / Dự án (tùy chọn)', skipOffstage: false),
      findsOneWidget,
    );
    expect(_project(tester).onChanged, isNotNull);
    expect(_mark(tester).onChanged, isNotNull);
    expect(_mark(tester).initialValue, 'Chi tiêu cá nhân');
    expect(_project(tester).initialValue, isNull);
    expect(tx.added, isEmpty);
  });
}
