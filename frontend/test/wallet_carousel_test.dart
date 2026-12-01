import 'package:budget_buddy/core/widgets/luminous_surfaces.dart';
import 'package:budget_buddy/domain/entities/wallet.dart';
import 'package:budget_buddy/features/wallets/presentation/widgets/wallet_card_stack.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

List<Wallet> _wallets(int n, {String prefix = 'Ví'}) => List.generate(
  n,
  (i) => Wallet(
    id: i + 1,
    userId: 1,
    name: '$prefix ${i + 1}',
    walletType: i.isEven ? 'BANK' : 'E_WALLET',
    provider: i.isEven ? 'TECHCOMBANK' : 'MOMO',
    balance: (i + 1) * 1000000,
    maskedAccount: '•••• ${1000 + i}',
  ),
);

Widget _host({
  required List<Wallet> wallets,
  required int focused,
  required ValueChanged<int> onChanged,
  double width = 390,
  bool disableAnimations = false,
  double textScale = 1.0,
}) {
  return MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(
        size: Size(width, 800),
        disableAnimations: disableAnimations,
        textScaler: TextScaler.linear(textScale),
      ),
      child: Scaffold(
        body: Center(
          child: SizedBox(
            width: width,
            child: WalletCardStack(
              wallets: wallets,
              focusedIndex: focused,
              onFocusedIndexChanged: onChanged,
            ),
          ),
        ),
      ),
    ),
  );
}

Finder _card(int id) => find.byKey(ValueKey('wallet_stack_card_$id'));

/// Stateful harness that mirrors the page's selection contract.
class _Harness extends StatefulWidget {
  final List<Wallet> wallets;
  final int initial;
  final bool disableAnimations;
  final void Function(int)? onFocus;
  const _Harness({
    required this.wallets,
    this.initial = 0,
    this.disableAnimations = false,
    this.onFocus,
  });

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  late int focused = widget.initial;

  @override
  Widget build(BuildContext context) {
    return _host(
      wallets: widget.wallets,
      focused: focused,
      disableAnimations: widget.disableAnimations,
      onChanged: (i) {
        widget.onFocus?.call(i);
        setState(() => focused = i);
      },
    );
  }
}

void main() {
  group('Design 3 horizontal deck geometry', () {
    testWidgets('0.72W width, 1.66 aspect, 0.84 neighbors, 0.60w spacing, '
        'shared centerline, <=3 visible, no opacity wash', (tester) async {
      await tester.pumpWidget(
        _host(wallets: _wallets(5), focused: 2, onChanged: (_) {}),
      );
      await tester.pumpAndSettle();

      final stage = tester.getRect(find.byType(WalletCardStack));
      final center = tester.getRect(_card(3));
      final left = tester.getRect(_card(2));
      final right = tester.getRect(_card(4));

      expect(center.width, closeTo(stage.width * 0.72, 0.5));
      expect(center.width / center.height, closeTo(1.66, 0.01));
      expect(left.width / center.width, closeTo(0.84, 0.005));
      expect(right.width / center.width, closeTo(0.84, 0.005));
      expect(
        center.center.dx - left.center.dx,
        closeTo(0.60 * center.width, 0.5),
      );
      expect(
        right.center.dx - center.center.dx,
        closeTo(0.60 * center.width, 0.5),
      );
      // Identical horizontal centerline (<= 1 logical px).
      expect((left.center.dy - center.center.dy).abs(), lessThanOrEqualTo(1));
      expect((right.center.dy - center.center.dy).abs(), lessThanOrEqualTo(1));

      // Only center + immediate neighbors exist; each is a full card.
      expect(find.byType(FinancialCardSurface), findsNWidgets(3));
      expect(_card(1), findsNothing);
      expect(_card(5), findsNothing);
      expect(find.text('Ví 2'), findsOneWidget);
      expect(find.text('Ví 4'), findsOneWidget);
      // No opacity wash / placeholders on neighbors.
      expect(
        find.descendant(
          of: find.byType(WalletCardStack),
          matching: find.byType(Opacity),
        ),
        findsNothing,
      );
      expect(find.byType(BackdropFilter), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('selected card paints above neighbors', (tester) async {
      await tester.pumpWidget(
        _host(wallets: _wallets(3), focused: 1, onChanged: (_) {}),
      );
      await tester.pumpAndSettle();
      final keys = tester
          .widgetList<KeyedSubtree>(
            find.descendant(
              of: find.byType(WalletCardStack),
              matching: find.byType(KeyedSubtree),
            ),
          )
          .map((w) => (w.key as ValueKey).value)
          .where((k) => '$k'.startsWith('wallet_stack_card_'))
          .toList();
      expect(keys.last, 'wallet_stack_card_2');
    });

    for (final count in [0, 1, 2, 3, 4, kMaxWalletStackCards, 11]) {
      testWidgets('$count wallets: stable, bounded, no overflow', (
        tester,
      ) async {
        final focus = count > 2 ? 1 : 0;
        await tester.pumpWidget(
          _host(wallets: _wallets(count), focused: focus, onChanged: (_) {}),
        );
        await tester.pumpAndSettle();
        final visible = count == 0
            ? 0
            : (count == 1 ? 1 : (count == 2 ? 2 : 3));
        expect(find.byType(FinancialCardSurface), findsNWidgets(visible));
        expect(find.text('Ví 9'), findsNothing, reason: 'only 3 are built');
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('long names, negative and huge balances at 320dp', (
      tester,
    ) async {
      final wallets = [
        const Wallet(
          id: 1,
          userId: 1,
          name: 'Ví tiết kiệm dài hạn cho kế hoạch du lịch châu Âu mùa đông',
          walletType: 'BANK',
          provider: 'VIETCOMBANK',
          balance: -987654321012,
          maskedAccount: '•••• 1234',
          defaultWallet: true,
        ),
        const Wallet(
          id: 2,
          userId: 1,
          name: 'Ví 2',
          walletType: 'CASH',
          balance: 9999999999999,
        ),
      ];
      for (final scale in [1.0, 1.6]) {
        await tester.pumpWidget(
          _host(
            wallets: wallets,
            focused: 0,
            onChanged: (_) {},
            width: 320,
            textScale: scale,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'scale $scale');
      }
    });
  });

  group('Interaction', () {
    testWidgets('horizontal swipe changes selection; vertical drag does not', (
      tester,
    ) async {
      final seen = <int>[];
      await tester.pumpWidget(
        _Harness(wallets: _wallets(5), initial: 2, onFocus: seen.add),
      );
      await tester.pumpAndSettle();

      await tester.drag(find.byType(WalletCardStack), const Offset(0, 120));
      await tester.pumpAndSettle();
      expect(seen, isEmpty);

      await tester.fling(
        find.byType(WalletCardStack),
        const Offset(-220, 0),
        800,
      );
      await tester.pumpAndSettle();
      expect(seen.last, 3);

      await tester.fling(
        find.byType(WalletCardStack),
        const Offset(260, 0),
        800,
      );
      await tester.pumpAndSettle();
      expect(seen.last, 2);
      expect(tester.takeException(), isNull);
    });

    testWidgets('mouse drag works (web)', (tester) async {
      final seen = <int>[];
      await tester.pumpWidget(
        _Harness(wallets: _wallets(3), initial: 0, onFocus: seen.add),
      );
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(WalletCardStack)) - const Offset(0, 30),
        kind: PointerDeviceKind.mouse,
      );
      await gesture.moveBy(const Offset(-90, 0));
      await gesture.moveBy(const Offset(-90, 0));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(seen.last, 1);
    });

    testWidgets('tap neighbor, arrows and dots select; settles on centerline', (
      tester,
    ) async {
      final seen = <int>[];
      await tester.pumpWidget(
        _Harness(wallets: _wallets(4), initial: 1, onFocus: seen.add),
      );
      await tester.pumpAndSettle();

      // Tap right neighbor's visible peek.
      final r = tester.getRect(_card(3));
      final st = tester.getRect(find.byType(WalletCardStack));
      await tester.tapAt(Offset(st.right - 8, r.center.dy));
      await tester.pumpAndSettle();
      expect(seen.last, 2);

      await tester.tap(find.byTooltip('Ví sau'));
      await tester.pumpAndSettle();
      expect(seen.last, 3);
      expect(
        tester
            .widget<IconButton>(
              find.widgetWithIcon(IconButton, Icons.chevron_right_rounded),
            )
            .onPressed,
        isNotNull,
        reason: 'circular deck: next stays enabled on the last of 4 wallets',
      );

      await tester.tap(find.byTooltip('Ví trước'));
      await tester.pumpAndSettle();
      expect(seen.last, 2);

      await tester.tap(find.bySemanticsLabel('Chọn ví 1 trên 4'));
      await tester.pumpAndSettle();
      expect(seen.last, 0);

      final stage = tester.getRect(find.byType(WalletCardStack));
      final c = tester.getRect(_card(1));
      expect((c.center.dx - stage.center.dx).abs(), lessThanOrEqualTo(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('keyboard arrows move selection', (tester) async {
      final seen = <int>[];
      await tester.pumpWidget(
        _Harness(wallets: _wallets(3), initial: 0, onFocus: seen.add),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(WalletCardStack));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(seen.last, 1);
    });

    testWidgets('reduced motion jumps without animation', (tester) async {
      final seen = <int>[];
      await tester.pumpWidget(
        _Harness(
          wallets: _wallets(3),
          initial: 0,
          disableAnimations: true,
          onFocus: seen.add,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Ví sau'));
      await tester.pump(); // single frame, no settling
      final stage = tester.getRect(find.byType(WalletCardStack));
      final c = tester.getRect(_card(2));
      expect((c.center.dx - stage.center.dx).abs(), lessThanOrEqualTo(1));
    });

    testWidgets('selection follows external index change (delete/refresh)', (
      tester,
    ) async {
      int focused = 2;
      late StateSetter set;
      var wallets = _wallets(4);
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            return _host(wallets: wallets, focused: focused, onChanged: (_) {});
          },
        ),
      );
      await tester.pumpAndSettle();
      set(() {
        wallets = wallets.where((w) => w.id != 3).toList();
        focused = 2; // page resolves to neighbor after deleting selected
      });
      await tester.pumpAndSettle();
      final stage = tester.getRect(find.byType(WalletCardStack));
      expect(
        (tester.getRect(_card(4)).center.dx - stage.center.dx).abs(),
        lessThanOrEqualTo(1),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('Circular / clamped / static behavior', () {
    testWidgets(
      '3 wallets wrap around in both directions, 3 cards, no clones',
      (tester) async {
        final seen = <int>[];
        await tester.pumpWidget(
          _Harness(wallets: _wallets(3), initial: 0, onFocus: seen.add),
        );
        await tester.pumpAndSettle();
        expect(find.byType(FinancialCardSurface), findsNWidgets(3));

        // prev from first wraps to last.
        await tester.tap(find.byTooltip('Ví trước'));
        await tester.pumpAndSettle();
        expect(seen.last, 2);
        final stage = tester.getRect(find.byType(WalletCardStack));
        final c = tester.getRect(_card(3));
        final l = tester.getRect(_card(2));
        final r = tester.getRect(_card(1));
        expect((c.center.dx - stage.center.dx).abs(), lessThanOrEqualTo(1));
        expect(l.center.dx, lessThan(c.center.dx));
        expect(
          r.center.dx,
          greaterThan(c.center.dx),
          reason: 'first wraps right',
        );
        expect((r.center.dy - c.center.dy).abs(), lessThanOrEqualTo(1));
        expect(find.byType(FinancialCardSurface), findsNWidgets(3));

        // next from last wraps to first.
        await tester.tap(find.byTooltip('Ví sau'));
        await tester.pumpAndSettle();
        expect(seen.last, 0);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('swipe across the end wraps (4 wallets)', (tester) async {
      final seen = <int>[];
      await tester.pumpWidget(
        _Harness(wallets: _wallets(4), initial: 3, onFocus: seen.add),
      );
      await tester.pumpAndSettle();
      await tester.fling(
        find.byType(WalletCardStack),
        const Offset(-220, 0),
        800,
      );
      await tester.pumpAndSettle();
      expect(seen.last, 0);
      await tester.fling(
        find.byType(WalletCardStack),
        const Offset(220, 0),
        800,
      );
      await tester.pumpAndSettle();
      expect(seen.last, 3);
    });

    testWidgets('8 wallets circular; 9+ are never truncated', (tester) async {
      final seen = <int>[];
      await tester.pumpWidget(
        _Harness(wallets: _wallets(9), initial: 8, onFocus: seen.add),
      );
      await tester.pumpAndSettle();
      expect(find.text('Ví 9'), findsOneWidget, reason: 'no silent truncation');
      expect(find.byType(FinancialCardSurface), findsNWidgets(3));
      await tester.tap(find.byTooltip('Ví sau'));
      await tester.pumpAndSettle();
      expect(seen.last, 0);
    });

    testWidgets('2 wallets clamp: no wrap, no duplicate cards', (tester) async {
      final seen = <int>[];
      await tester.pumpWidget(
        _Harness(wallets: _wallets(2), initial: 0, onFocus: seen.add),
      );
      await tester.pumpAndSettle();
      expect(find.byType(FinancialCardSurface), findsNWidgets(2));
      IconButton btn(String tip) => tester.widget<IconButton>(
        find
            .ancestor(
              of: find.byTooltip(tip),
              matching: find.byType(IconButton),
            )
            .first,
      );
      expect(btn('Ví trước').onPressed, isNull);
      expect(btn('Ví sau').onPressed, isNotNull);
      await tester.tap(find.byTooltip('Ví sau'));
      await tester.pumpAndSettle();
      expect(seen.last, 1);
      expect(find.byType(FinancialCardSurface), findsNWidgets(2));
      expect(btn('Ví sau').onPressed, isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('1 wallet: no controls, swipe does nothing', (tester) async {
      final seen = <int>[];
      await tester.pumpWidget(
        _Harness(wallets: _wallets(1), initial: 0, onFocus: seen.add),
      );
      await tester.pumpAndSettle();
      expect(find.byType(FinancialCardSurface), findsOneWidget);
      expect(find.byTooltip('Ví trước'), findsNothing);
      expect(find.byTooltip('Ví sau'), findsNothing);
      expect(find.bySemanticsLabel(RegExp('Chọn ví')), findsNothing);
      await tester.fling(
        find.byType(WalletCardStack),
        const Offset(-200, 0),
        900,
      );
      await tester.pumpAndSettle();
      expect(seen, isEmpty);
      final stage = tester.getRect(find.byType(WalletCardStack));
      expect(
        (tester.getRect(_card(1)).center.dx - stage.center.dx).abs(),
        lessThanOrEqualTo(1),
      );
    });
  });
}
