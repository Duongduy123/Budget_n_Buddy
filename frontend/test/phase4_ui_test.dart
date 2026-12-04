// Phase 4 (practical UI): Vietnamese framework strings, honest labels, desktop
// page width, dark-mode text, narrow/large-text layouts, stable category rows,
// no implied default budget. Recording fake API; no network, no backend.
import 'package:budget_buddy/core/constants/app_colors.dart';
import 'package:budget_buddy/core/design/design_tokens.dart';
import 'package:budget_buddy/domain/entities/category.dart';
import 'package:budget_buddy/features/budgets/presentation/pages/budgets_page.dart';
import 'package:budget_buddy/features/budgets/presentation/widgets/category_limits_dialog.dart';
import 'package:budget_buddy/features/payments/presentation/pages/debts_page.dart';
import 'package:budget_buddy/features/transactions/presentation/pages/record_expense_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/recording_api.dart';

NavigatorState _nav(WidgetTester tester) =>
    tester.state<NavigatorState>(find.byType(Navigator).first);

Future<void> _openBudgets(WidgetTester tester) async {
  _nav(tester).push(
    MaterialPageRoute<void>(builder: (_) => const BudgetsPage()),
  );
  await tester.pumpAndSettle();
}

Color? _colorOf(WidgetTester tester, String text) =>
    tester.widget<Text>(find.text(text).first).style?.color;

void main() {
  group('localisation and labels', () {
    testWidgets('the app is Vietnamese: framework strings are not English', (
      tester,
    ) async {
      await bootRecordingApp(tester);
      final ctx = tester.element(find.byType(Scaffold).first);
      expect(Localizations.localeOf(ctx).languageCode, 'vi');
      final l = MaterialLocalizations.of(ctx);
      expect(l.backButtonTooltip, isNot('Back'));
      expect(l.cancelButtonLabel.toLowerCase(), isNot('cancel'));
      expect(l.saveButtonLabel.toLowerCase(), isNot('save'));
    });

    testWidgets('Home hero label names the actual value, never "Số dư khả dụng"', (
      tester,
    ) async {
      await bootRecordingApp(tester);
      final label = tester.widget<Text>(
        find.byKey(const ValueKey('home_hero_balance_label')),
      );
      expect(['Hạn mức còn lại', 'Tổng số dư ví'], contains(label.data));
      expect(find.text('Số dư khả dụng'), findsNothing);
    });
  });

  group('budget amount is never an implied default', () {
    testWidgets('no saved budget: the dialog starts empty (not 5000000)', (
      tester,
    ) async {
      await bootRecordingApp(tester, noBudget: true);
      await _openBudgets(tester);
      await tester.tap(find.text('Thiết lập ngay'));
      await tester.pumpAndSettle();
      final field = tester.widget<TextField>(find.byType(TextField).first);
      expect(field.controller!.text, isEmpty);
    });

    testWidgets('saving an empty amount is refused and sends nothing', (
      tester,
    ) async {
      final rec = await bootRecordingApp(tester, noBudget: true);
      await _openBudgets(tester);
      await tester.tap(find.text('Thiết lập ngay'));
      await tester.pumpAndSettle();
      rec.reset();
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(rec.counts.keys.where((k) => k.startsWith('POST')), isEmpty);
      expect(rec.counts.keys.where((k) => k.startsWith('PUT')), isEmpty);
    });
  });

  group('desktop page width', () {
    testWidgets('Budgets content stays inside the 430 dp column at 1280', (
      tester,
    ) async {
      await bootRecordingApp(tester, size: const Size(1280, 800));
      await _openBudgets(tester);
      final card = find.text('Tổng quan chi tiêu');
      expect(card, findsOneWidget);
      final right = tester.getTopRight(find.byType(RefreshIndicator).first).dx;
      // Content of the page is centered: its left edge is far from x=0.
      final left = tester.getTopLeft(card).dx;
      expect(left, greaterThan((1280 - 430) / 2));
      expect(right, greaterThan(left));
      final textRight = tester.getTopRight(card).dx;
      expect(textRight, lessThan((1280 + 430) / 2 + 1));
    });

    testWidgets('Debts list is padded into the same column at 1280', (
      tester,
    ) async {
      await bootRecordingApp(tester, size: const Size(1280, 800));
      _nav(tester).push(
        MaterialPageRoute<void>(builder: (_) => const DebtsPage()),
      );
      await tester.pumpAndSettle();
      // The debts page lives in the app column (BbCanvasShell, 430 dp): the list
      // keeps the plain 16 dp gutter and its content stays inside that column.
      // (Adding the window-based centring padding as well collapsed the content
      // to zero width on desktop.)
      final listFinder = find.byType(ListView).first;
      final list = tester.widget<ListView>(listFinder);
      expect(list.padding!.resolve(TextDirection.ltr).left, 16);
      final rect = tester.getRect(listFinder);
      expect(rect.left, greaterThanOrEqualTo((1280 - 430) / 2 - 0.01));
      expect(rect.right, lessThanOrEqualTo((1280 + 430) / 2 + 0.01));
      expect(find.text('Khoản nợ của tôi'), findsWidgets);
      expect(tester.getSize(find.text('Khoản nợ của tôi').first).width, greaterThan(0));
    });

    testWidgets('on a phone the width helper changes nothing', (tester) async {
      await bootRecordingApp(tester);
      _nav(tester).push(
        MaterialPageRoute<void>(builder: (_) => const DebtsPage()),
      );
      await tester.pumpAndSettle();
      final list = tester.widget<ListView>(find.byType(ListView).first);
      expect(list.padding!.resolve(TextDirection.ltr).left, 16);
    });
  });

  group('dark mode text', () {
    testWidgets('Budgets text follows the dark surface', (tester) async {
      await bootRecordingApp(tester, dark: true);
      await _openBudgets(tester);
      expect(_colorOf(tester, 'Tổng quan chi tiêu'), BbColors.darkInk);
    });

    testWidgets('Budgets text keeps the approved ink in light mode', (
      tester,
    ) async {
      await bootRecordingApp(tester);
      await _openBudgets(tester);
      expect(_colorOf(tester, 'Tổng quan chi tiêu'), AppColors.textPrimary);
    });

    testWidgets('expense mode selector options are light on the dark sheet', (
      tester,
    ) async {
      await bootRecordingApp(tester, dark: true);
      final ctx = _nav(tester).context;
      // ignore: unawaited_futures
      AddExpenseModeSheet.show(ctx);
      await tester.pumpAndSettle();
      expect(_colorOf(tester, 'Nhập thủ công'), BbColors.onDarkPrimary);
      expect(_colorOf(tester, 'Thêm chi tiêu'), BbColors.onDarkPrimary);
    });

    testWidgets('expense mode selector keeps the ink in light mode', (
      tester,
    ) async {
      await bootRecordingApp(tester);
      // ignore: unawaited_futures
      AddExpenseModeSheet.show(_nav(tester).context);
      await tester.pumpAndSettle();
      expect(_colorOf(tester, 'Nhập thủ công'), BbColors.ink);
    });
  });

  group('narrow screens and large text', () {
    for (final scale in [1.0, 1.5]) {
      testWidgets('Budgets overview has no overflow at 360x740, text x$scale', (
        tester,
      ) async {
        await bootRecordingApp(
          tester,
          size: const Size(360, 740),
          textScale: scale,
        );
        await _openBudgets(tester);
        expect(tester.takeException(), isNull);
        expect(find.text('Tổng quan chi tiêu'), findsOneWidget);
      });
    }

    testWidgets('Personal Finance (with statistics) has no overflow at 360 dp x1.5', (
      tester,
    ) async {
      await bootRecordingApp(
        tester,
        size: const Size(360, 740),
        textScale: 1.5,
      );
      _nav(tester).pushNamed('/personal-finance');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('category limits dialog rows', () {
    const cats = [
      Category(id: 1, name: 'Ăn uống', icon: Icons.restaurant, color: Colors.red),
      Category(
        id: 2,
        name: 'Một danh mục có tên rất dài để kiểm tra việc xuống dòng',
        icon: Icons.train,
        color: Colors.blue,
      ),
    ];

    Future<void> open(WidgetTester tester, Size size) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (ctx) => TextButton(
              onPressed: () => CategoryLimitsDialog.show(
                ctx,
                title: 'Giới hạn',
                categories: cats,
                initial: {1: 100000},
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('toggling a category does not change any row height', (
      tester,
    ) async {
      await open(tester, const Size(390, 800));
      Size row(int id) => tester.getSize(find.byKey(ValueKey('limit_cat_$id')));
      final before = [row(1), row(2)];
      final secondTop = tester.getTopLeft(find.byKey(const ValueKey('limit_cat_2'))).dy;
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('limit_cat_2')),
          matching: find.byType(Checkbox),
        ),
      );
      await tester.pumpAndSettle();
      expect([row(1), row(2)], before);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('limit_cat_2'))).dy,
        secondTop,
      );
      // The field of an unselected category is present but disabled.
      expect(
        tester.widget<TextField>(find.byKey(const ValueKey('limit_amount_1'))).enabled,
        isTrue,
      );
    });

    testWidgets('a 320 dp dialog stacks the field under the name without overflow', (
      tester,
    ) async {
      await open(tester, const Size(320, 700));
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('limit_amount_2')), findsOneWidget);
    });
  });
}
