import 'dart:convert';

import 'package:budget_buddy/app.dart';
import 'package:budget_buddy/core/constants/app_routes.dart';
import 'package:budget_buddy/core/services/ai_parser_service.dart';
import 'package:budget_buddy/core/services/api_client.dart';
import 'package:budget_buddy/domain/entities/group_budget.dart';
import 'package:budget_buddy/domain/entities/transaction.dart';
import 'package:budget_buddy/domain/entities/trip.dart';
import 'package:budget_buddy/features/groups/presentation/pages/groups_page.dart';
import 'package:budget_buddy/features/payments/presentation/pages/debts_page.dart';
import 'package:budget_buddy/features/transactions/presentation/pages/record_expense_page.dart';
import 'package:budget_buddy/features/trips/presentation/pages/trip_detail_page.dart';
import 'package:budget_buddy/features/trips/presentation/widgets/add_trip_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart' as http_testing;
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_group_budget_repo.dart';
import 'support/mock_auth_repo.dart';
import 'support/mock_budget_repo.dart';
import 'support/mock_category_repo.dart';
import 'support/mock_notification_repo.dart';
import 'support/mock_template_repo.dart';
import 'support/mock_transaction_repo.dart';
import 'support/mock_trip_repo.dart';
import 'support/mock_wallet_repo.dart';
import 'support/test_session.dart';

/// Standalone GroupBudget workspace, member import and group-scoped expense
/// entry (frontend final delivery). The seeded signed-in user has id 1.

class _RecordingTxRepo extends MockTransactionRepo {
  final List<Transaction> added = [];
  @override
  Future<Transaction> addTransaction(Transaction transaction) async {
    added.add(transaction);
    return super.addTransaction(transaction);
  }
}

class _ImportTripRepo extends MockTripRepo {
  final List<int> addedUsers = [];
  final Map<int, Object> failFor = {};
  @override
  Future<void> addMember(int tripId, TripMember member) async {
    final err = failFor[member.userId];
    if (err != null) throw err;
    addedUsers.add(member.userId);
    await super.addMember(tripId, member);
  }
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

Map<String, dynamic> _debt(int id, int group, {int? event, int remaining = 100000}) => {
  'id': id,
  'transactionId': 50 + id,
  'eventId': event,
  'debtorUserId': 1,
  'creditorUserId': 2,
  'originalAmount': 100000,
  'paidAmount': 100000 - remaining,
  'offsetAmount': 0,
  'legacySettledAmount': 0,
  'remainingAmount': remaining,
  'paymentCount': 0,
  'receivingWalletId': null,
  'version': 0,
  'groupBudgetId': group,
  'status': 'OPEN',
};

ApiClient _client(List<Map<String, dynamic>> debts) => ApiClient(
  client: http_testing.MockClient((r) async {
    final body = r.url.path.endsWith('/debts/mine')
        ? jsonEncode(debts)
        : '[]';
    return http.Response(
      body,
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }),
);

GroupBudget _group(int id, String name, {int? eventId, String role = 'OWNER', int? limit}) =>
    GroupBudget(
      id: id,
      name: name,
      tag: 'FRIENDS',
      ownerId: 1,
      eventId: eventId,
      actorRole: role,
      totalLimit: limit,
    );

TripMember _m(int id, String name, {String role = 'MEMBER'}) =>
    TripMember(userId: id, name: name, role: role, email: '$name@x.vn');

Future<void> _boot(
  WidgetTester tester, {
  required FakeGroupBudgetRepo groups,
  _RecordingTxRepo? tx,
  MockTripRepo? trips,
  List<Map<String, dynamic>> debts = const [],
}) async {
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
      transactionRepo: tx ?? _RecordingTxRepo(),
      budgetRepo: MockBudgetRepo(),
      tripRepo: trips ?? MockTripRepo(),
      groupBudgetRepo: groups,
      notificationRepo: MockNotificationRepo(),
      aiParser: _FakeParser(),
      walletRepo: MockWalletRepo(),
      templateRepo: MockTemplateRepo(),
      apiClient: _client(debts),
    ),
  );
  await tester.pump(const Duration(milliseconds: 1100));
  await signInSeededUser(tester);
  await tester.pumpAndSettle();
}

NavigatorState _nav(WidgetTester tester) =>
    tester.state<NavigatorState>(find.byType(Navigator).first);

Future<void> _push(WidgetTester tester, String route, [Object? args]) async {
  _nav(tester).pushNamed(route, arguments: args);
  await tester.pumpAndSettle();
}

Future<void> _openGroup(WidgetTester tester, int id) =>
    _push(tester, AppRoutes.groupDetail, {'groupBudgetId': id});

Future<void> _tab(WidgetTester tester, String label) async {
  await tester.tap(find.bySemanticsLabel(label).first);
  await tester.pumpAndSettle();
}

Transaction _tx(int id, String title, int amount, {int payer = 2}) => Transaction(
  id: id,
  userId: payer,
  categoryId: 1,
  amount: amount,
  date: DateTime(2026, 12, 2),
  title: title,
  groupBudgetId: 5,
  paidByUserId: payer,
  createdAt: DateTime(2026, 12, 2),
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Home "Nhóm chi tiêu" opens the group list: standalone only, never Event groups', (tester) async {
    final repo = FakeGroupBudgetRepo(
      groups: [_group(5, 'Gia đình'), _group(6, 'Du lịch Phú Quốc', eventId: 3)],
    );
    await _boot(tester, groups: repo);
    await tester.tap(find.text('Nhóm chi tiêu').first);
    await tester.pumpAndSettle();
    expect(find.byType(GroupsPage), findsOneWidget);
    expect(find.byKey(const ValueKey('group_card_5')), findsOneWidget);
    expect(find.byKey(const ValueKey('group_card_6')), findsNothing);
    expect(find.byKey(const ValueKey('groups_to_events')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('empty list offers creating the first group; creation sends name/tag/limit and opens the group', (tester) async {
    final repo = FakeGroupBudgetRepo();
    await _boot(tester, groups: repo);
    await _push(tester, AppRoutes.groups);
    expect(find.byKey(const ValueKey('groups_empty')), findsOneWidget);

    await tester.tap(find.text('Tạo nhóm đầu tiên'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('create_group_name')), 'Nhóm học tập');
    await tester.enterText(find.byKey(const ValueKey('create_group_limit')), '3000000');
    await tester.tap(find.byKey(const ValueKey('create_group_submit')));
    await tester.pumpAndSettle();

    expect(repo.calls, contains('create:Nhóm học tập:FRIENDS:3000000'));
    expect(find.byType(GroupDetailPage), findsOneWidget);
    expect(find.byKey(const ValueKey('group_hero_name')), findsOneWidget);
    expect(find.text('Nhóm học tập'), findsWidgets);
  });

  testWidgets('invalid or zero limit is refused locally; nothing is created', (tester) async {
    final repo = FakeGroupBudgetRepo();
    await _boot(tester, groups: repo);
    await _push(tester, AppRoutes.groups);
    await tester.tap(find.text('Tạo nhóm đầu tiên'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('create_group_name')), 'A');
    await tester.enterText(find.byKey(const ValueKey('create_group_limit')), '0');
    await tester.tap(find.byKey(const ValueKey('create_group_submit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('create_group_error')), findsOneWidget);
    expect(repo.calls.where((c) => c.startsWith('create:')), isEmpty);
  });

  testWidgets('group workspace: hero, lifetime summary from the server, member and expense tabs', (tester) async {
    final repo = FakeGroupBudgetRepo(
      groups: [_group(5, 'Gia đình', limit: 2000000)],
      members: {5: [_m(1, 'Minh Anh', role: 'OWNER'), _m(2, 'Khánh Linh')]},
      txs: [_tx(1, 'Siêu thị', 600000), _tx(2, 'Điện nước', 400000, payer: 1)],
    );
    await _boot(tester, groups: repo);
    await _openGroup(tester, 5);

    expect(find.byKey(const ValueKey('group_hero_name')), findsOneWidget);
    expect(find.textContaining('NHÓM CHI TIÊU ·'), findsOneWidget);
    expect(find.text('Hạn mức nhóm (cả vòng đời)'), findsOneWidget);
    // authoritative summary: spent 1.000.000 of 2.000.000 → "Đúng tiến độ"
    expect(find.text('Đúng tiến độ'), findsOneWidget);
    expect(find.text('Còn lại'), findsOneWidget);
    expect(find.textContaining('SỰ KIỆN'), findsNothing); // never an Event/Trip look-alike
    expect(find.byType(TripDetailPage), findsNothing);

    await _tab(tester, 'Chi tiêu');
    expect(find.text('Siêu thị'), findsOneWidget);
    expect(find.text('Điện nước'), findsOneWidget);
    // only my own expense is editable/deletable
    expect(find.byKey(const ValueKey('group_expense_menu_2')), findsOneWidget);
    expect(find.byKey(const ValueKey('group_expense_menu_1')), findsNothing);

    await _tab(tester, 'Thành viên');
    expect(find.text('Minh Anh'), findsOneWidget);
    expect(find.text('Khánh Linh'), findsOneWidget);
    expect(find.byKey(const ValueKey('group_import_members')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a plain member cannot import or add members', (tester) async {
    final repo = FakeGroupBudgetRepo(
      groups: [_group(5, 'Gia đình', role: 'MEMBER')],
      members: {5: [_m(2, 'Chủ nhóm', role: 'OWNER'), _m(1, 'Tôi')]},
    );
    await _boot(tester, groups: repo);
    await _openGroup(tester, 5);
    await _tab(tester, 'Thành viên');
    expect(find.byKey(const ValueKey('group_import_members')), findsNothing);
    expect(find.text('Thêm bạn'), findsNothing);
  });

  testWidgets('capability OFF: honest disabled state, no fabricated empty ledger, add is blocked', (tester) async {
    final repo = FakeGroupBudgetRepo(
      groups: [_group(5, 'Gia đình')],
      members: {5: [_m(1, 'Tôi', role: 'OWNER')]},
    )..txError = FakeGroupBudgetRepo.api(409, 'GROUP_FINANCE_NOT_ENABLED');
    final tx = _RecordingTxRepo();
    await _boot(tester, groups: repo, tx: tx);
    await _openGroup(tester, 5);
    expect(find.text('Chưa bật tài chính nhóm độc lập'), findsWidgets);
    expect(find.text('Chưa có khoản chi'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('event_add_expense')));
    await tester.pumpAndSettle();
    expect(find.byType(RecordExpensePage), findsNothing);
    expect(find.textContaining('chưa được bật'), findsWidgets);
    expect(tx.added, isEmpty);
  });

  testWidgets('add expense: groupBudgetId scope, NO trip, explicit equal allocation of the group members', (tester) async {
    final repo = FakeGroupBudgetRepo(
      groups: [_group(5, 'Gia đình')],
      members: {5: [_m(1, 'Tôi', role: 'OWNER'), _m(2, 'Khánh Linh')]},
    );
    final tx = _RecordingTxRepo();
    await _boot(tester, groups: repo, tx: tx);
    await _openGroup(tester, 5);

    await tester.tap(find.byKey(const ValueKey('event_add_expense')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Phân tích văn bản'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'bữa tối 250k');
    await tester.tap(find.text('Phân tích'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    // the group is fixed (locked), classified as a group expense
    expect(find.byKey(const ValueKey('locked_group_field')), findsOneWidget);
    expect(find.text('Gia đình', skipOffstage: false), findsWidgets);

    await tester.ensureVisible(find.text('Lưu'));
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();

    expect(tx.added, hasLength(1));
    final saved = tx.added.single;
    expect(saved.groupBudgetId, 5);
    expect(saved.tripId, isNull);
    expect(saved.paidByUserId, 1);
    expect(saved.amount, 250000);
    expect(saved.allocation, isNotNull);
    expect(saved.allocation!.participantUserIds.toSet(), {1, 2});
    expect(find.byType(GroupDetailPage), findsOneWidget);
    // the ledger is re-read after the confirmed write
    expect(repo.calls.where((c) => c == 'tx:5').length, greaterThan(1));
  });

  testWidgets('import into a group: two source groups, deduplicated, per-member outcomes, source untouched', (tester) async {
    final repo = FakeGroupBudgetRepo(
      groups: [
        _group(5, 'Gia đình'),
        _group(1, 'Bạn thân'),
        _group(2, 'Lớp 12', role: 'MEMBER'),
      ],
      members: {
        5: [_m(1, 'Tôi', role: 'OWNER')],
        1: [_m(1, 'Tôi', role: 'OWNER'), _m(3, 'Bình'), _m(4, 'Chi')],
        2: [_m(3, 'Bình'), _m(6, 'Dũng')],
      },
    )..addErrors[6] = FakeGroupBudgetRepo.api(409, 'INVALID_GROUP_INPUT', 'Already a member');
    await _boot(tester, groups: repo);
    await _openGroup(tester, 5);
    await _tab(tester, 'Thành viên');
    await tester.tap(find.byKey(const ValueKey('group_import_members')));
    await tester.pumpAndSettle();

    // the target itself is not a source
    expect(find.byKey(const ValueKey('import_group_5')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('import_group_1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('import_group_2')));
    await tester.pumpAndSettle();
    // Bình appears once although both groups contain them; the actor never
    expect(find.byKey(const ValueKey('import_user_3')), findsOneWidget);
    expect(find.byKey(const ValueKey('import_user_1')), findsNothing);
    expect(find.text('Chọn tất cả (3 người)'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('import_select_all')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('import_run')));
    await tester.pumpAndSettle();

    expect(repo.adds.map((a) => (a.group, a.user)), [(5, 3), (5, 4)]);
    expect(find.byKey(const ValueKey('import_summary')), findsOneWidget);
    expect(find.textContaining('Đã thêm 2/3 người'), findsOneWidget);
    expect(find.textContaining('1 đã là thành viên'), findsOneWidget);
    expect(repo.adds.every((a) => a.group == 5), isTrue); // sources never written
  });

  testWidgets('Event creation: members from two source groups are added AFTER the Event exists, one by one, honestly', (tester) async {
    final repo = FakeGroupBudgetRepo(
      groups: [_group(1, 'Bạn thân'), _group(2, 'Lớp 12', role: 'MEMBER')],
      members: {
        1: [_m(1, 'Tôi', role: 'OWNER'), _m(3, 'Bình'), _m(4, 'Chi')],
        2: [_m(3, 'Bình'), _m(6, 'Dũng')],
      },
    );
    final trips = _ImportTripRepo()
      ..failFor[6] = Exception('Connection timed out'); // unknown outcome
    await _boot(tester, groups: repo, trips: trips);
    final ctx = tester.element(find.byType(Scaffold).first);
    AddTripSheet.show(ctx);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, 'Đà Nẵng');
    await tester.ensureVisible(find.byKey(const ValueKey('event_import_tile')));
    await tester.tap(find.byKey(const ValueKey('event_import_tile')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('import_group_1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('import_group_2')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('import_select_all')));
    await tester.pumpAndSettle();
    expect(trips.addedUsers, isEmpty); // nothing is sent before the Event exists

    await tester.ensureVisible(find.text('Tạo chuyến đi').last);
    await tester.tap(find.text('Tạo chuyến đi').last);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('event_created_import_header')), findsOneWidget);
    expect(trips.addedUsers, [3, 4]); // deduplicated; Dũng's outcome is unknown
    expect(find.textContaining('Đã thêm 2/3 người'), findsOneWidget);
    expect(find.textContaining('1 chưa xác định'), findsOneWidget);
    expect(find.byKey(const ValueKey('import_retry')), findsOneWidget);
    // the Event was NOT deleted or recreated because of the partial import
    expect(trips.addedUsers.where((u) => u == 6), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('debts screen filtered by the canonical group id (standalone debts have no Event id)', (tester) async {
    final repo = FakeGroupBudgetRepo(
      groups: [_group(5, 'Gia đình'), _group(9, 'Nhóm khác')],
    );
    await _boot(
      tester,
      groups: repo,
      debts: [_debt(1, 5), _debt(2, 9, remaining: 50000)],
    );
    await _push(tester, AppRoutes.debts, {'eventId': null, 'groupBudgetId': 5});
    expect(find.byType(DebtsPage), findsOneWidget);
    expect(find.text('Công nợ nhóm'), findsOneWidget);
    expect(find.textContaining('Gia đình'), findsWidgets);
    expect(find.textContaining('Nhóm khác'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('debts with the same person are merged into one expandable row', (
    tester,
  ) async {
    final repo = FakeGroupBudgetRepo(groups: [_group(5, 'Gia đình')]);
    await _boot(
      tester,
      groups: repo,
      debts: [_debt(1, 5), _debt(2, 5, remaining: 50000)],
    );
    await _push(tester, AppRoutes.debts, {'eventId': null, 'groupBudgetId': 5});
    // One row for the person, with the merged outstanding amount (100.000 + 50.000).
    expect(find.textContaining('2 khoản'), findsOneWidget);
    expect(find.text('150.000 ₫'), findsWidgets);
    expect(find.text('100.000 ₫'), findsNothing); // individual debts stay hidden
    await tester.tap(find.textContaining('2 khoản'));
    await tester.pumpAndSettle();
    expect(find.text('100.000 ₫'), findsWidgets);
    expect(find.text('50.000 ₫'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
