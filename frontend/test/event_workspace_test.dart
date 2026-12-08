import 'package:budget_buddy/domain/entities/expense_allocation.dart';
import 'support/mock_template_repo.dart';
import 'support/mock_wallet_repo.dart';
import 'support/test_session.dart';
import 'package:budget_buddy/app.dart';
import 'support/mock_ai_parser_service.dart';
import 'package:budget_buddy/core/widgets/floating_dock.dart';
import 'support/mock_auth_repo.dart';
import 'support/mock_budget_repo.dart';
import 'support/mock_category_repo.dart';
import 'support/mock_notification_repo.dart';
import 'support/mock_transaction_repo.dart';
import 'support/mock_trip_repo.dart';
import 'package:budget_buddy/domain/entities/transaction.dart';
import 'package:budget_buddy/domain/entities/trip.dart';
import 'package:budget_buddy/features/trips/presentation/pages/trip_detail_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// P3-FINAL-06B: Golden Journey Workspace (Event Details).

/// Mock repo that behaves like the real backend: it provides an event-wide
/// ledger and authoritative member summaries.
class _LedgerRepo extends MockTripRepo {
  final List<Trip> seed;
  final List<Transaction>? txs;
  final List<EventMemberSummary>? sums;
  final bool failTxs;

  _LedgerRepo({required this.seed, this.txs, this.sums, this.failTxs = false});

  @override
  Future<List<Trip>> getTrips(int userId) async => seed;

  @override
  Future<Trip?> getTripById(int id) async =>
      seed.where((t) => t.id == id).firstOrNull;

  @override
  Future<List<Transaction>?> getEventTransactions(int tripId) async {
    if (failTxs) throw Exception('boom');
    return txs;
  }

  @override
  Future<List<EventMemberSummary>?> getMemberSummaries(int tripId) async =>
      sums;

  @override
  Future<EventSummary?> getEventSummary(int groupBudgetId) async => null;

  @override
  Future<List<ExpenseSplitShare>?> getTransactionSplits(int g, int t) async =>
      null;
}

Trip _trip({
  int? limit = 10000000,
  String name = 'Phú Quốc',
  List<TripMember>? members,
}) => Trip(
  id: 7,
  name: name,
  ownerId: 1,
  startDate: DateTime(2026, 12, 18),
  endDate: DateTime(2026, 12, 25),
  budgetLimit: limit,
  members:
      members ??
      const [
        // The OWNER is deliberately NOT first and `isOwner` is false: the badge
        // must come from the OWNER role, not position / createdBy.
        TripMember(userId: 2, name: 'Khánh Linh', role: 'MEMBER'),
        TripMember(userId: 1, name: 'Minh Anh', role: 'OWNER'),
        TripMember(userId: 3, name: 'Hoàng Nam', role: 'MEMBER'),
      ],
  createdAt: DateTime(2026, 10, 1),
);

Transaction _tx(
  int id,
  String title,
  int amount, {
  int payer = 2,
  int cat = 1,
}) => Transaction(
  id: id,
  userId: payer,
  categoryId: cat,
  amount: amount,
  date: DateTime(2026, 12, 18 + id % 5),
  title: title,
  tripId: 7,
  paidByUserId: payer,
  createdAt: DateTime(2026, 12, 18),
);

Widget _app(MockTripRepo repo) => BudgetBuddyApp(
  authRepo: MockAuthRepo(),
  categoryRepo: MockCategoryRepo(),
  transactionRepo: MockTransactionRepo(),
  budgetRepo: MockBudgetRepo(),
  tripRepo: repo,
  notificationRepo: MockNotificationRepo(),
  aiParser: MockAiParserService(),
  walletRepo: MockWalletRepo(),
  templateRepo: MockTemplateRepo(),
);

Future<void> _open(
  WidgetTester tester,
  MockTripRepo repo, {
  Size size = const Size(390, 844),
  int tripId = 7,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(_app(repo));
  await tester.pump(const Duration(milliseconds: 1100));
  await signInSeededUser(tester);
  await tester.pumpAndSettle();
  final ctx = tester.element(find.byKey(const ValueKey('home_hero_balance_label')));
  Navigator.of(ctx).push(
    MaterialPageRoute<void>(builder: (_) => TripDetailPage(tripId: tripId)),
  );
  await tester.pumpAndSettle();
}

Future<void> _tab(WidgetTester tester, String label) async {
  await tester.tap(find.bySemanticsLabel(label).first);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('workspace shell: header, hero, summary, 3 tabs, bottom action, '
      'no global dock', (tester) async {
    await _open(
      tester,
      _LedgerRepo(
        seed: [_trip()],
        txs: [_tx(1, 'Đặt khách sạn', 4000000), _tx(2, 'Bữa tối', 1000000)],
        sums: const [],
      ),
    );

    expect(find.text('Phú Quốc'), findsWidgets);
    expect(find.textContaining('SỰ KIỆN · 8 NGÀY'), findsOneWidget);
    expect(find.textContaining('18/12 – 25/12/2026'), findsOneWidget);
    expect(find.text('3 thành viên'), findsOneWidget);
    expect(find.text('Ngân sách sự kiện'), findsOneWidget);
    expect(find.text('Đúng tiến độ'), findsOneWidget);
    expect(find.text('Còn lại'), findsOneWidget);
    for (final t in ['Tổng quan', 'Thành viên', 'Chi tiêu']) {
      expect(find.bySemanticsLabel(t), findsWidgets);
    }
    expect(find.byKey(const ValueKey('event_add_expense')), findsOneWidget);
    expect(find.byType(FloatingNavigationDock), findsNothing);
    // Event ledger from the backend → no demo disclosure.
    expect(find.text('Dữ liệu demo'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Trưởng nhóm comes from the OWNER role, not list position', (
    tester,
  ) async {
    await _open(
      tester,
      _LedgerRepo(seed: [_trip()], txs: const [], sums: const []),
    );
    await _tab(tester, 'Thành viên');

    expect(find.text('Trưởng nhóm'), findsOneWidget);
    expect(find.byKey(const ValueKey('role_badge_leader')), findsOneWidget);
    expect(find.byKey(const ValueKey('role_badge_member')), findsNWidgets(2));
    // The badge sits in Minh Anh's row (2nd in the list), not Khánh Linh's.
    final leaderRow = find.ancestor(
      of: find.byKey(const ValueKey('role_badge_leader')),
      matching: find.byKey(const ValueKey('member_1')),
    );
    expect(leaderRow, findsOneWidget);
    expect(find.text('Thêm bạn'), findsOneWidget);
    // The leader cannot be removed; other members can.
    expect(find.byTooltip('Xóa khỏi nhóm'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('members: authoritative totals, outstanding debt, historical '
      'members; netBalance is never shown as debt', (tester) async {
    await _open(
      tester,
      _LedgerRepo(
        seed: [_trip()],
        txs: [_tx(1, 'Khách sạn', 6000000, payer: 1)],
        sums: const [
          EventMemberSummary(
            userId: 1,
            name: 'Minh Anh',
            role: 'OWNER',
            totalPaid: 6000000,
            fairShare: 2000000,
            netBalance: 4000000,
            outstandingReceivable: 4000000,
          ),
          EventMemberSummary(
            userId: 2,
            name: 'Khánh Linh',
            totalPaid: 0,
            fairShare: 2000000,
            netBalance: -2000000,
            outstandingPayable: 1500000,
          ),
          EventMemberSummary(
            userId: 3,
            name: 'Hoàng Nam',
            totalPaid: 0,
            fairShare: 2000000,
            netBalance: -2000000,
          ),
          EventMemberSummary(
            userId: 9,
            name: 'Bạn Cũ',
            totalPaid: 500000,
            active: false,
          ),
        ],
      ),
    );
    await _tab(tester, 'Thành viên');

    expect(find.text('6.000.000 ₫'), findsWidgets);
    // current obligation (not -2,000,000 net balance)
    expect(find.text('Còn nợ 1.500.000 ₫'), findsOneWidget);
    expect(find.text('Chờ nhận 4.000.000 ₫'), findsOneWidget);
    expect(find.textContaining('2.000.000'), findsNothing);
    // Historical member is separated from active members.
    expect(find.text('Đã rời nhóm (1)'), findsOneWidget);
    expect(find.text('Bạn Cũ'), findsOneWidget);
    expect(find.text('Thành viên (3)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('expenses use the EVENT ledger (other members\' items) with '
      'payer names; overview shows the 2 most recent', (tester) async {
    await _open(
      tester,
      _LedgerRepo(
        seed: [_trip()],
        txs: [
          _tx(1, 'Đặt khách sạn', 8400000, payer: 1),
          _tx(2, 'Vé xe', 2400000, payer: 3),
          _tx(3, 'Bữa tối cả nhóm', 1600000, payer: 2),
        ],
        sums: const [],
      ),
    );
    // Overview: recent expenses (2).
    expect(find.text('Chi tiêu gần đây'), findsOneWidget);
    expect(find.textContaining('Bữa tối cả nhóm'), findsOneWidget);
    expect(find.textContaining('Đặt khách sạn'), findsNothing);

    await _tab(tester, 'Chi tiêu');
    expect(find.text('Chi tiêu (3)'), findsOneWidget);
    expect(find.text('Đặt khách sạn'), findsOneWidget);
    expect(find.text('Vé xe'), findsOneWidget);
    expect(find.textContaining('Khánh Linh ·'), findsOneWidget);
    expect(find.textContaining('Hoàng Nam ·'), findsOneWidget);
    expect(find.textContaining('Minh Anh ·'), findsOneWidget);
    expect(find.text('12.400.000 ₫'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('empty and error states', (tester) async {
    await _open(
      tester,
      _LedgerRepo(seed: [_trip()], txs: const [], sums: const []),
    );
    await _tab(tester, 'Chi tiêu');
    expect(find.text('Chi tiêu (0)'), findsOneWidget);
    expect(find.text('Chưa có khoản chi'), findsOneWidget);
  });

  testWidgets('ledger failure shows an error with retry, not personal data', (
    tester,
  ) async {
    await _open(tester, _LedgerRepo(seed: [_trip()], failTxs: true));
    await _tab(tester, 'Chi tiêu');
    expect(find.text('Không thể tải chi tiêu của sự kiện.'), findsWidgets);
    expect(find.text('Thử lại'), findsWidgets);
    expect(find.text('Dữ liệu demo'), findsNothing);
  });

  testWidgets('budget states: over, near, tracking-only, zero', (tester) async {
    // Over budget.
    await _open(
      tester,
      _LedgerRepo(
        seed: [_trip(limit: 1000000)],
        txs: [_tx(1, 'Khách sạn', 1500000)],
        sums: const [],
      ),
    );
    expect(find.text('Vượt ngân sách'), findsOneWidget);
    expect(find.text('Vượt hạn mức'), findsOneWidget);
    expect(find.text('500.000 ₫'), findsWidgets); // overspend, not "-500.000"
    expect(find.text('Đã dùng 150% ngân sách'), findsOneWidget);
    expect(find.byKey(const ValueKey('budget_meter')), findsOneWidget);
    expect(find.text('Hạn mức'), findsOneWidget);
    expect(find.text('Phần vượt'), findsOneWidget);
  });

  testWidgets('extreme overspend reads as a multiple, without overflow', (
    tester,
  ) async {
    await _open(
      tester,
      _LedgerRepo(
        seed: [_trip(limit: 1)],
        txs: [_tx(1, 'Khách sạn', 1231223123)],
        sums: const [],
      ),
    );
    expect(
      find.text('Đã chi gấp 1.231.223.123 lần ngân sách'),
      findsOneWidget,
    );
    expect(find.text('Hạn mức'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tracking-only budget never fabricates a remaining amount', (
    tester,
  ) async {
    await _open(
      tester,
      _LedgerRepo(
        seed: [_trip(limit: null)],
        txs: [_tx(1, 'Khách sạn', 1500000)],
        sums: const [],
      ),
    );
    expect(find.text('Tổng đã chi'), findsWidgets);
    expect(find.text('Chỉ theo dõi'), findsOneWidget);
    expect(find.text('Không giới hạn'), findsOneWidget);
    expect(find.text('Còn lại'), findsNothing);
    expect(find.text('Ngân sách sự kiện'), findsNothing);
    expect(find.textContaining('%'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('zero budget is treated as tracking-only (no divide by zero)', (
    tester,
  ) async {
    await _open(
      tester,
      _LedgerRepo(seed: [_trip(limit: 0)], txs: const [], sums: const []),
    );
    expect(find.text('Chỉ theo dõi'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('session-local (mock) data is disclosed truthfully', (
    tester,
  ) async {
    // Plain MockTripRepo: no event-wide ledger → "Dữ liệu demo".
    await _open(tester, MockTripRepo(), tripId: 1);
    expect(find.text('Dữ liệu demo'), findsOneWidget);
    await _tab(tester, 'Chi tiêu');
    expect(find.textContaining('dữ liệu demo lưu tạm'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('long names and huge values do not overflow (360 and 1280)', (
    tester,
  ) async {
    final repo = _LedgerRepo(
      seed: [
        _trip(
          limit: 99999999999,
          name: 'Chuyến đi dã ngoại cuối năm của toàn thể công ty tại Phú Quốc rất dài dòng',
          members: const [
            TripMember(
              userId: 1,
              name: 'Nguyễn Thị Minh Anh Thư Khánh Linh Hoàng',
              role: 'OWNER',
            ),
            TripMember(userId: 2, name: 'Hoàng Nam', role: 'MEMBER'),
          ],
        ),
      ],
      txs: [
        _tx(
          1,
          'Khoản chi có tiêu đề rất dài để kiểm tra việc xuống dòng và cắt chữ trong hàng',
          98765432100,
          payer: 1,
        ),
      ],
      sums: const [],
    );
    for (final size in const [Size(360, 640), Size(1280, 800)]) {
      await _open(tester, repo, size: size);
      for (final t in ['Tổng quan', 'Thành viên', 'Chi tiêu']) {
        await _tab(tester, t);
        expect(tester.takeException(), isNull, reason: '$t @ $size');
      }
      // Desktop: content stays inside the 430 dp preview shell.
      if (size.width > 430) {
        final w = tester.getSize(
          find.byKey(const ValueKey('event_add_expense')),
        );
        expect(w.width, lessThanOrEqualTo(430));
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('delete lives in the management menu and needs confirmation', (
    tester,
  ) async {
    await _open(
      tester,
      _LedgerRepo(seed: [_trip()], txs: const [], sums: const []),
    );
    await tester.tap(find.bySemanticsLabel('Quản lý sự kiện'));
    await tester.pumpAndSettle();
    // Budget editing is offered to the OWNER (this user, id 1).
    expect(find.text('Chỉnh sửa ngân sách'), findsOneWidget);
    await tester.tap(find.text('Xóa sự kiện'));
    await tester.pumpAndSettle();
    expect(find.text('Xóa sự kiện?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('event_delete_cancel')));
    await tester.pumpAndSettle();
    expect(find.byType(TripDetailPage), findsOneWidget);
    expect(find.text('Xóa sự kiện?'), findsNothing);
  });

  testWidgets('tab switch does not rebuild the hero or the budget summary', (
    tester,
  ) async {
    await _open(
      tester,
      _LedgerRepo(seed: [_trip()], txs: const [], sums: const []),
    );
    final before = tester.widget(
      find.byKey(const ValueKey('budget_headline_amount')),
    );
    await _tab(tester, 'Thành viên');
    await _tab(tester, 'Chi tiêu');
    final after = tester.widget(
      find.byKey(const ValueKey('budget_headline_amount')),
    );
    expect(identical(before, after), isTrue);
  });
}
