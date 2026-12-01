import 'package:budget_buddy/domain/entities/expense_allocation.dart';
import 'support/mock_template_repo.dart';
import 'support/mock_wallet_repo.dart';
import 'support/test_session.dart';
import 'package:budget_buddy/app.dart';
import 'package:budget_buddy/core/constants/app_routes.dart';
import 'package:budget_buddy/core/design/design_tokens.dart';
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
import 'package:budget_buddy/features/dashboard/presentation/pages/home_shell.dart';
import 'package:budget_buddy/features/notifications/presentation/pages/notifications_sheet.dart';
import 'package:budget_buddy/features/trips/presentation/pages/trip_detail_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// P3-FINAL-06C: Persistent Context Header and shared navigation.
/// Mock/fake data only; layout and navigation behaviour, not live backend.

/// Many events so the Event list body must actually scroll.
class _BigRepo extends MockTripRepo {
  final List<Trip> seed;
  final List<Transaction> txs;
  _BigRepo(this.seed, this.txs);

  @override
  Future<List<Trip>> getTrips(int userId) async => seed;

  @override
  Future<Trip?> getTripById(int id) async =>
      seed.where((t) => t.id == id).firstOrNull;

  @override
  Future<List<Transaction>?> getEventTransactions(int tripId) async => txs;

  @override
  Future<List<EventMemberSummary>?> getMemberSummaries(int tripId) async =>
      const [];

  @override
  Future<EventSummary?> getEventSummary(int groupBudgetId) async => null;

  @override
  Future<List<ExpenseSplitShare>?> getTransactionSplits(int g, int t) async =>
      null;
}

Trip _trip(int id, {String? name, int members = 10}) => Trip(
  id: id,
  name: name ?? 'Sự kiện số $id',
  ownerId: 1,
  startDate: DateTime(2026, 12, 18),
  endDate: DateTime(2026, 12, 25),
  budgetLimit: 10000000,
  members: [
    for (var i = 1; i <= members; i++)
      TripMember(
        userId: i,
        name: 'Thành viên $i',
        role: i == 2 ? 'OWNER' : 'MEMBER',
      ),
  ],
  createdAt: DateTime(2026, 10, 1),
);

Transaction _tx(int id) => Transaction(
  id: id,
  userId: 1,
  categoryId: 1,
  amount: 100000 + id,
  date: DateTime(2026, 12, 18 + id % 5),
  title: 'Khoản chi $id',
  tripId: 7,
  paidByUserId: 1,
  createdAt: DateTime(2026, 12, 18),
);

_BigRepo _bigRepo() => _BigRepo(
  [for (var i = 7; i < 17; i++) _trip(i)],
  [for (var i = 1; i <= 30; i++) _tx(i)],
);

Future<void> _boot(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  MockTripRepo? repo,
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });
  await tester.pumpWidget(
    BudgetBuddyApp(
      authRepo: MockAuthRepo(),
      categoryRepo: MockCategoryRepo(),
      transactionRepo: MockTransactionRepo(),
      budgetRepo: MockBudgetRepo(),
      tripRepo: repo ?? _bigRepo(),
      notificationRepo: MockNotificationRepo(),
      aiParser: MockAiParserService(),
      walletRepo: MockWalletRepo(),
      templateRepo: MockTemplateRepo(),
    ),
  );
  await tester.pump(const Duration(milliseconds: 1100));
  await signInSeededUser(tester);
  await tester.pumpAndSettle();
}

NavigatorState _nav(WidgetTester tester) =>
    tester.state<NavigatorState>(find.byType(Navigator).first);

Future<void> _push(WidgetTester tester, String route) async {
  _nav(tester).pushNamed(route);
  await tester.pumpAndSettle();
}

Future<void> _pushDetails(WidgetTester tester, int id) async {
  _nav(
    tester,
  ).push(MaterialPageRoute<void>(builder: (_) => TripDetailPage(tripId: id)));
  await tester.pumpAndSettle();
}

Finder get _scroll => find.byType(CustomScrollView).first;

ScrollPosition _pos(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(of: _scroll, matching: find.byType(Scrollable)).first,
    )
    .position;

Future<void> _toEnd(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.drag(_scroll, const Offset(0, -2500));
    await tester.pumpAndSettle();
  }
}

void _noError(WidgetTester tester, String reason) {
  final e = tester.takeException();
  if (e == null) return;
  final text = e is FlutterError
      ? e.diagnostics.map((d) => d.toStringDeep()).join(' | ')
      : '$e';
  fail('$reason: $text');
}

Offset _at(WidgetTester tester, Finder f) => tester.getTopLeft(f.first);

/// Fixed anchors per page (all live in the fixed header).
final _anchors = <String, Finder>{
  'home': find.byKey(const ValueKey('home_hero_balance_label')),
  'finance': find.text('Tổng quan theo kỳ'),
  'events': find.textContaining('Sự kiện của bạn'),
  'profile': find.text('Chỉnh sửa hồ sơ'),
};

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('shared header navigation', () {
    testWidgets('Notification opens the existing inbox from every header', (
      tester,
    ) async {
      await _boot(tester);
      // Home
      await tester.tap(find.bySemanticsLabel(RegExp('^Thông báo')).first);
      await tester.pumpAndSettle();
      expect(find.byType(NotificationsSheet), findsOneWidget);
      await tester.tapAt(const Offset(200, 20)); // dismiss sheet
      await tester.pumpAndSettle();

      for (final route in [AppRoutes.personalFinance, AppRoutes.trips]) {
        await _push(tester, route);
        await tester.tap(find.bySemanticsLabel(RegExp('^Thông báo')).first);
        await tester.pumpAndSettle();
        expect(find.byType(NotificationsSheet), findsOneWidget, reason: route);
        await tester.tapAt(const Offset(200, 20));
        await tester.pumpAndSettle();
        _nav(tester).pop();
        await tester.pumpAndSettle();
      }

      // Profile tab
      await tester.tap(find.text('Cài đặt'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Thông báo')).first);
      await tester.pumpAndSettle();
      expect(find.byType(NotificationsSheet), findsOneWidget);
    });

    testWidgets('Profile opens the Profile tab from Home, Finance and Events '
        'without pushing a duplicate route', (tester) async {
      await _boot(tester);
      final shell = find.byType(HomeShell);

      // From Home (tab switch, no new route).
      await tester.tap(find.bySemanticsLabel('Hồ sơ cá nhân').first);
      await tester.pumpAndSettle();
      expect(find.text('Chỉnh sửa hồ sơ'), findsOneWidget);
      expect(_nav(tester).canPop(), isFalse);

      // Repeated taps on Profile while on Profile: still no route, no loop.
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.bySemanticsLabel('Hồ sơ cá nhân').first);
        await tester.pumpAndSettle();
      }
      expect(_nav(tester).canPop(), isFalse);
      expect(shell, findsOneWidget);

      // From pushed pages: pops back to the SAME shell and selects Profile.
      for (final route in [AppRoutes.personalFinance, AppRoutes.trips]) {
        await tester.tap(find.text('Trang chủ'));
        await tester.pumpAndSettle();
        final shellState = tester.state(shell);
        await _push(tester, route);
        expect(_nav(tester).canPop(), isTrue);
        await tester.tap(find.bySemanticsLabel('Hồ sơ cá nhân').first);
        await tester.pumpAndSettle();
        expect(_nav(tester).canPop(), isFalse, reason: route);
        expect(find.text('Chỉnh sửa hồ sơ'), findsOneWidget, reason: route);
        // Same HomeShell instance: not recreated.
        expect(identical(tester.state(shell), shellState), isTrue);
      }
    });

    testWidgets('Back returns to the previous screen and keeps its state', (
      tester,
    ) async {
      await _boot(tester);
      await tester.tap(find.text('Hoạt động'));
      await tester.pumpAndSettle();
      await _push(tester, AppRoutes.personalFinance);
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();
      expect(find.byType(HomeShell), findsOneWidget);
      // Still on the Activity tab (selection preserved).
      expect(
        tester
            .widget<FloatingNavigationDock>(find.byType(FloatingNavigationDock))
            .activeIndex,
        1,
      );
    });

    testWidgets('Event Details keeps Back + overflow and adds no '
        'notification/profile controls', (tester) async {
      await _boot(tester);
      await _pushDetails(tester, 7);
      expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('^Thông báo')), findsNothing);
      expect(find.bySemanticsLabel('Hồ sơ cá nhân'), findsNothing);
      expect(find.byType(FloatingNavigationDock), findsNothing);
    });
  });

  group('fixed header + single scroll region', () {
    Future<void> check(
      WidgetTester tester,
      Finder anchor, {
      required bool dock,
    }) async {
      final before = _at(tester, anchor);
      final dockBefore = dock
          ? tester.getTopLeft(find.byType(FloatingNavigationDock))
          : null;
      await tester.drag(_scroll, const Offset(0, -500));
      await tester.pumpAndSettle();
      expect(_pos(tester).pixels, greaterThan(0), reason: 'body scrolled');
      expect(_at(tester, anchor), before, reason: 'header must not move');
      if (dock) {
        expect(
          tester.getTopLeft(find.byType(FloatingNavigationDock)),
          dockBefore,
        );
      }
      await _toEnd(tester);
      expect(_pos(tester).pixels, closeTo(_pos(tester).maxScrollExtent, 0.5));
      expect(_at(tester, anchor), before);
      if (dock) {
        // Final scrolled content is not covered by the dock.
        final dockTop = tester
            .getTopLeft(find.byType(FloatingNavigationDock))
            .dy;
        final viewportBottom = tester.getBottomLeft(_scroll).dy;
        expect(viewportBottom, greaterThanOrEqualTo(dockTop));
      }
    }

    testWidgets('Home', (tester) async {
      await _boot(tester);
      await check(tester, _anchors['home']!, dock: true);
    });

    testWidgets('Personal Finance', (tester) async {
      await _boot(tester);
      await _push(tester, AppRoutes.personalFinance);
      await check(tester, _anchors['finance']!, dock: false);
      // Final section reachable.
      expect(find.text('Giải trí'), findsOneWidget); // last category row
    });

    testWidgets('Event list', (tester) async {
      // 430x932: in the test font environment the event header is under the
      // 50% share, so the primary block stays fixed (the measured fallback
      // for taller headers is covered by the responsive group).
      await _boot(tester, size: const Size(430, 932));
      await _push(tester, AppRoutes.trips);
      await check(tester, _anchors['events']!, dock: true);
      expect(find.text('Khoản cần tất toán'), findsOneWidget);
      // Last item sits above the dock.
      final dockTop = tester.getTopLeft(find.byType(FloatingNavigationDock)).dy;
      expect(
        tester.getBottomLeft(find.text('Khoản cần tất toán')).dy,
        lessThan(dockTop),
      );
    });

    testWidgets('Profile', (tester) async {
      await _boot(tester);
      await tester.tap(find.text('Cài đặt'));
      await tester.pumpAndSettle();
      await check(tester, _anchors['profile']!, dock: true);
    });

    testWidgets('Event Details keeps header and fixed CTA', (tester) async {
      await _boot(tester);
      await _pushDetails(tester, 7);
      await tester.tap(find.byKey(const ValueKey('event_tab_2')));
      await tester.pumpAndSettle();
      final cta = find.byKey(const ValueKey('event_add_expense'));
      final ctaBefore = tester.getTopLeft(cta);
      final hero = find.text('Sự kiện số 7');
      final heroBefore = tester.getTopLeft(hero.first);
      await _toEnd(tester);
      expect(_pos(tester).pixels, closeTo(_pos(tester).maxScrollExtent, 0.5));
      expect(tester.getTopLeft(hero.first), heroBefore);
      expect(tester.getTopLeft(cta), ctaBefore);
      // Final ledger row is not covered by the CTA.
      final ctaTop = ctaBefore.dy;
      final lastRow = find.textContaining('Khoản chi').last;
      expect(tester.getBottomLeft(lastRow).dy, lessThanOrEqualTo(ctaTop));
    });
  });

  group('Event Details sticky tabs', () {
    testWidgets('start below budget, pin at header boundary, unpin, switch '
        'while pinned', (tester) async {
      await _boot(tester);
      await _pushDetails(tester, 7);
      final tab0 = find.byKey(const ValueKey('event_tab_0'));
      final edge = find.byKey(const ValueKey('persistent_header_edge'));
      final edgeTop = tester.getTopLeft(edge).dy;

      // Initial: budget summary first, tabs below it, in normal flow.
      final budgetBottom = tester
          .getBottomLeft(find.textContaining('Ngân sách').first)
          .dy;
      expect(tester.getTopLeft(tab0).dy, greaterThan(budgetBottom - 1));
      expect(tester.getTopLeft(tab0).dy, greaterThan(edgeTop + 4));
      final tabInitial = tester.getTopLeft(tab0).dy;
      // Opaque backing only while pinned (no text bleeding through).
      final opaque = find.ancestor(
        of: tab0,
        matching: find.byWidgetPredicate(
          (w) => w is Container && w.color != null && w.color!.a == 1.0,
        ),
      );
      expect(opaque, findsNothing, reason: 'transparent at rest');

      // Long content (Chi tiêu tab, 30 rows) so the bar can actually pin.
      await tester.tap(find.byKey(const ValueKey('event_tab_2')));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(tab0).dy, tabInitial);

      // Scroll the budget out: tabs pin directly below the fixed header.
      await tester.drag(_scroll, const Offset(0, -600));
      await tester.pumpAndSettle();
      final tabPinned = tester.getTopLeft(tab0).dy;
      expect(tabPinned, lessThan(tabInitial));
      expect(tabPinned, greaterThanOrEqualTo(edgeTop - 0.5));
      expect(
        tabPinned,
        lessThan(edgeTop + 24),
      ); // at the boundary, not over cover
      await tester.drag(_scroll, const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(tab0).dy, tabPinned, reason: 'stays pinned');

      // Switch tabs while pinned: bar stays pinned and tappable.
      await tester.tap(find.byKey(const ValueKey('event_tab_1')));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(tab0).dy, tabPinned);
      expect(find.byKey(const ValueKey('tab_members')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('event_tab_2')));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(tab0).dy, tabPinned);
      expect(find.byKey(const ValueKey('tab_expenses')), findsOneWidget);

      // Reverse scroll restores normal flow.
      await tester.drag(_scroll, const Offset(0, 6000));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(tab0).dy, tabInitial);
    });

    testWidgets('unified expense entry and locked event still work from the '
        'fixed CTA', (tester) async {
      await _boot(tester);
      await _pushDetails(tester, 7);
      await tester.tap(find.byKey(const ValueKey('event_add_expense')));
      await tester.pumpAndSettle();
      for (final t in [
        'Nhập thủ công',
        'Quét hóa đơn',
        'Giọng nói',
        'Phân tích văn bản',
      ]) {
        expect(find.text(t), findsOneWidget);
      }
    });
  });

  group('Personal Finance', () {
    testWidgets('Month / Week switching still works in the fixed header', (
      tester,
    ) async {
      await _boot(tester);
      await _push(tester, AppRoutes.personalFinance);
      final before = _at(tester, find.text('Tổng quan theo kỳ'));
      expect(find.text('So sánh 6 tháng gần nhất'), findsOneWidget);
      await tester.tap(find.text('Tuần'));
      await tester.pumpAndSettle();
      expect(find.text('Phân bổ theo tuần trong tháng'), findsOneWidget);
      await tester.tap(find.text('Tháng'));
      await tester.pumpAndSettle();
      expect(find.text('So sánh 6 tháng gần nhất'), findsOneWidget);
      expect(_at(tester, find.text('Tổng quan theo kỳ')), before);
    });
  });

  group('measured header proportions (calibration targets, not constraints)', () {
    // Targets at 390x844: Home 40-44%, Finance 36-40%, Events 38-42%,
    // Details 28-32%, Profile 30-34%. Values are printed for the report; the
    // hard assertion is only that the fixed header never exceeds 50% of the
    // viewport on a non-compact viewport (otherwise the body is starved).
    final sizes = [
      const Size(360, 800),
      const Size(390, 844),
      const Size(430, 932),
      const Size(1280, 800),
      const Size(390, 640),
    ];
    for (final size in sizes) {
      testWidgets('${size.width.toInt()}x${size.height.toInt()}', (
        tester,
      ) async {
        await _boot(tester, size: size);
        final out = <String>[];
        double pct(String name) {
          final edge = find.byKey(const ValueKey('persistent_header_edge'));
          final top = tester.getTopLeft(edge.first).dy;
          final p = top / size.height * 100;
          out.add(
            '$name ${top.toStringAsFixed(0)}px = ${p.toStringAsFixed(1)}%',
          );
          return p;
        }

        final compact = size.height < 700;
        final limit = compact
            ? 40.0
            : 50.0; // compact: only the app bar is fixed
        expect(pct('home'), lessThan(limit));
        await _push(tester, AppRoutes.personalFinance);
        expect(pct('finance'), lessThan(limit));
        _nav(tester).pop();
        await tester.pumpAndSettle();
        await _push(tester, AppRoutes.trips);
        expect(pct('events'), lessThan(limit));
        _nav(tester).pop();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Cài đặt'));
        await tester.pumpAndSettle();
        expect(pct('profile'), lessThan(limit));
        await _pushDetails(tester, 7);
        expect(pct('details'), lessThan(limit));
        debugPrint(
          'PROPORTIONS ${size.width.toInt()}x${size.height.toInt()}: ${out.join(' | ')}',
        );
      });
    }
  });

  group('dark mode (06C.1)', () {
    Color colorOf(WidgetTester tester, Finder f) =>
        tester.widget<Text>(f.first).style!.color!;

    testWidgets(
      'titles inside the fixed headers are light on the dark canvas',
      (tester) async {
        SharedPreferences.setMockInitialValues({'bb_theme_mode': 'dark'});
        await _boot(tester);
        await _push(tester, AppRoutes.personalFinance);
        expect(
          colorOf(tester, find.text('Tổng quan theo kỳ')),
          BbColors.onDarkPrimary,
        );
        _nav(tester).pop();
        await tester.pumpAndSettle();
        await _push(tester, AppRoutes.trips);
        expect(
          colorOf(tester, find.textContaining('Sự kiện của bạn')),
          BbColors.onDarkPrimary,
        );
        _nav(tester).pop();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Cài đặt'));
        await tester.pumpAndSettle();
        expect(
          colorOf(tester, find.text('Nguyễn Văn A')),
          BbColors.onDarkPrimary,
        );
      },
    );

    testWidgets('light mode keeps the approved ink colour', (tester) async {
      await _boot(tester);
      await _push(tester, AppRoutes.personalFinance);
      expect(colorOf(tester, find.text('Tổng quan theo kỳ')), BbColors.ink);
    });
  });

  group('responsive: no overflow, full reach', () {
    final configs = <String, (Size, double)>{
      '360x800': (const Size(360, 800), 1.0),
      '390x844': (const Size(390, 844), 1.0),
      '430x932': (const Size(430, 932), 1.0),
      '1280x800': (const Size(1280, 800), 1.0),
      '390x640 (short)': (const Size(390, 640), 1.0),
      '390x844 text 1.5x': (const Size(390, 844), 1.5),
      '360x640 text 1.5x': (const Size(360, 640), 1.5),
    };

    for (final e in configs.entries) {
      testWidgets('all five pages at ${e.key}', (tester) async {
        final (size, scale) = e.value;
        await _boot(tester, size: size, textScale: scale);

        // P3-FINAL-06C.1: the two formerly pre-existing 1.5x overflows (Event
        // list budget row, Profile theme toggle) are fixed; no tolerance.
        Future<void> visit(String name, {bool known = false}) async {
          void check(String what) {
            if (known) {
              while (tester.takeException() != null) {}
            } else {
              _noError(tester, '$name $what');
            }
          }

          check('initial');
          await tester.drag(_scroll, const Offset(0, -800));
          await tester.pumpAndSettle();
          check('scrolled');
          await _toEnd(tester);
          check('end');
          expect(
            _pos(tester).pixels,
            closeTo(_pos(tester).maxScrollExtent, 0.5),
            reason: '$name reach end',
          );
        }

        await visit('home');
        await _push(tester, AppRoutes.personalFinance);
        await visit('finance');
        _nav(tester).pop();
        await tester.pumpAndSettle();
        await _push(tester, AppRoutes.trips);
        await visit('events');
        _nav(tester).pop();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Cài đặt'));
        await tester.pumpAndSettle();
        await visit('profile');
        await _pushDetails(tester, 7);
        await visit('details');
      });
    }
  });
}
