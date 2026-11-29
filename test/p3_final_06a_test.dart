import 'package:budget_buddy/app.dart';
import 'package:budget_buddy/core/constants/app_routes.dart';
import 'package:budget_buddy/core/design/design_tokens.dart';
import 'package:budget_buddy/core/design/theme_controller.dart';
import 'package:budget_buddy/core/services/ai_parser_service.dart';
import 'package:budget_buddy/core/widgets/amount_text.dart';
import 'package:budget_buddy/data/repos/mock_auth_repo.dart';
import 'package:budget_buddy/data/repos/mock_budget_repo.dart';
import 'package:budget_buddy/data/repos/mock_category_repo.dart';
import 'package:budget_buddy/data/repos/mock_notification_repo.dart';
import 'package:budget_buddy/data/repos/mock_transaction_repo.dart';
import 'package:budget_buddy/data/repos/mock_trip_repo.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// P3-FINAL-06A regression tests: Wallet dark header, Event card state layer,
/// Activity sticky rail material.
Widget _app() => BudgetBuddyApp(
  authRepo: MockAuthRepo(),
  categoryRepo: MockCategoryRepo(),
  transactionRepo: MockTransactionRepo(),
  budgetRepo: MockBudgetRepo(),
  tripRepo: MockTripRepo(),
  notificationRepo: MockNotificationRepo(),
  aiParser: MockAiParserService(),
  isDemo: true,
);

Future<void> _enterDemo(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(_app());
  await tester.pump(const Duration(milliseconds: 1100));
  await tester.ensureVisible(find.text('Dùng thử ứng dụng · Demo'));
  await tester.tap(find.text('Dùng thử ứng dụng · Demo'));
  await tester.pumpAndSettle();
}

Future<void> _push(WidgetTester tester, String route) async {
  final ctx = tester.element(find.text('Số dư khả dụng'));
  Navigator.of(ctx).pushNamed(route);
  await tester.pumpAndSettle();
}

void main() {
  // The mock prefs store is global: reset so theme choice never leaks between tests.
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('A1 Wallet header follows theme polarity', () {
    testWidgets('light keeps approved ink; dark switches to on-dark tokens', (
      tester,
    ) async {
      await _enterDemo(tester);
      await _push(tester, AppRoutes.wallets);

      Color titleColor() =>
          tester.widget<Text>(find.text('Ví của bạn')).style!.color!;
      Color totalColor() => tester
          .widget<Text>(
            find.descendant(
              of: find.byType(AmountText).first,
              matching: find.byType(Text),
            ),
          )
          .style!
          .color!;

      // Light mode: unchanged from the approved Aurora Aqua appearance.
      expect(titleColor(), BbColors.ink);
      expect(totalColor(), BbColors.brand);

      final themeCtrl = Provider.of<ThemeController>(
        tester.element(find.text('Ví của bạn')),
        listen: false,
      );
      // Not awaited: the mode is applied synchronously, prefs write is async.
      themeCtrl.setThemeMode(ThemeMode.dark);
      // Bounded pump: dark mode keeps ambient animations alive.
      await tester.pump(); // rebuild MaterialApp -> starts AnimatedTheme
      await tester.pump(const Duration(milliseconds: 600));

      expect(titleColor(), BbColors.onDarkPrimary);
      expect(totalColor(), BbColors.onDarkPrimary);
      expect(tester.takeException(), isNull);
    });
  });

  group('A2 Event card state layer', () {
    testWidgets(
      'ink layer is the topmost child (covers the photo) and tap works over it',
      (tester) async {
        await _enterDemo(tester);
        await _push(tester, AppRoutes.trips);

        // Event-card state layers are the only InkWells that set hoverColor.
        final inkFinder = find.byWidgetPredicate(
          (w) => w is InkWell && w.hoverColor != null,
        );
        expect(inkFinder, findsWidgets);

        // For a card with a cover photo, the InkWell must paint AFTER (above)
        // the image inside the card's own Stack.
        RenderObject? inkRo;
        RenderStack? stack;
        RenderObject? image;
        for (final e in inkFinder.evaluate()) {
          final ro = e.renderObject!;
          RenderObject? cur = ro.parent;
          while (cur != null && cur is! RenderStack) {
            cur = cur.parent;
          }
          if (cur is! RenderStack) continue;
          RenderObject? found;
          void visit(RenderObject n) {
            if (n is RenderImage) found ??= n;
            n.visitChildren(visit);
          }

          cur.visitChildren(visit);
          if (found != null) {
            inkRo = ro;
            stack = cur;
            image = found;
            break;
          }
        }
        expect(stack, isNotNull, reason: 'a card with a cover photo exists');

        RenderObject directChild(RenderObject descendant) {
          RenderObject cur = descendant;
          while (cur.parent != stack) {
            cur = cur.parent!;
          }
          return cur;
        }

        final order = <RenderObject>[];
        stack!.visitChildren(order.add);
        expect(
          order.indexOf(directChild(inkRo!)),
          greaterThan(order.indexOf(directChild(image!))),
          reason: 'state layer paints above the cover image',
        );

        // The state layer spans the whole card (not just the non-image part).
        final inkRect = MatrixUtils.transformRect(
          inkRo.getTransformTo(null),
          Offset.zero & (inkRo as RenderBox).size,
        );
        final stackRect = MatrixUtils.transformRect(
          stack.getTransformTo(null),
          Offset.zero & stack.size,
        );
        expect(inkRect.width, closeTo(stackRect.width, 0.5));
        expect(inkRect.height, closeTo(stackRect.height, 0.5));

        // A tap on the photo side lands on the InkWell (it is on top).
        final probe = Offset(inkRect.right - 24, inkRect.center.dy);
        final hit = tester.hitTestOnBinding(probe);
        expect(
          hit.path.any((h) => identical(h.target, inkRo)),
          isTrue,
          reason: 'photo side is hit-tested by the InkWell state layer',
        );
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('A3 Activity sticky rail', () {
    testWidgets('light rail has no flat blue fill at rest', (tester) async {
      await _enterDemo(tester);
      await tester.tap(find.text('Hoạt động'));
      await tester.pumpAndSettle();

      bool hasFill(Color c) =>
          tester.widgetList<Container>(find.byType(Container)).any((w) {
            final d = w.decoration;
            return d is BoxDecoration && d.color == c;
          });
      expect(hasFill(BbColors.stickyRailBg), isFalse);
      expect(find.byType(CustomScrollView), findsWidgets);

      // Scrolling pins the rail: it becomes a fully opaque recipe-toned bar (no content ghosting).
      await tester.drag(
        find.byType(CustomScrollView).first,
        const Offset(0, -400),
      );
      await tester.pumpAndSettle();
      final tone = BbPageAtmosphere.of(BbPageRecipe.activity)!.canvasMid;
      expect(tone.a, 1.0, reason: 'pinned bar must be opaque');
      expect(hasFill(tone), isTrue);
      expect(tester.takeException(), isNull);
    });
  });
}
