import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:budget_buddy/app.dart';
import 'package:budget_buddy/core/constants/app_routes.dart';
import 'package:budget_buddy/core/design/app_typography.dart';
import 'package:budget_buddy/core/services/ai_parser_service.dart';
import 'package:budget_buddy/core/widgets/amount_text.dart';
import 'package:budget_buddy/core/widgets/finance_chart_panel.dart';
import 'package:budget_buddy/core/widgets/mascot_avatar.dart';
import 'package:budget_buddy/domain/entities/wallet.dart';
import 'package:budget_buddy/features/transactions/presentation/pages/record_expense_page.dart';
import 'package:budget_buddy/features/wallets/presentation/widgets/wallet_card_stack.dart';
import 'package:budget_buddy/data/repos/mock_auth_repo.dart';
import 'package:budget_buddy/data/repos/mock_budget_repo.dart';
import 'package:budget_buddy/data/repos/mock_category_repo.dart';
import 'package:budget_buddy/data/repos/mock_transaction_repo.dart';
import 'package:budget_buddy/data/repos/mock_trip_repo.dart';
import 'package:budget_buddy/data/repos/mock_notification_repo.dart';

Widget _buildTestApp({Key? key}) {
  return BudgetBuddyApp(
    key: key,
    authRepo: MockAuthRepo(),
    categoryRepo: MockCategoryRepo(),
    transactionRepo: MockTransactionRepo(),
    budgetRepo: MockBudgetRepo(),
    tripRepo: MockTripRepo(),
    notificationRepo: MockNotificationRepo(),
    aiParser: MockAiParserService(),
    isDemo: true,
  );
}

void main() {
  testWidgets(
    'Auth screen renders Sign In by default and Bloom morphs to Register',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(_buildTestApp());
      await tester.pump(const Duration(milliseconds: 1100));

      // Sign In form is immediately visible (no extra tap needed)
      expect(find.text('Budget&Buddy'), findsOneWidget);
      expect(find.text('Chào mừng trở lại.'), findsOneWidget);
      expect(find.text('Đăng nhập'), findsOneWidget);
      expect(find.text('Face ID'), findsOneWidget);
      expect(find.text('Google'), findsOneWidget);
      expect(find.text('Apple'), findsNothing);

      // Tap Đăng ký to trigger Bloom Transition
      await tester.ensureVisible(find.byKey(const Key('signup_bloom_button')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('signup_bloom_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 950));
      await tester.pump();

      expect(find.text('Khởi đầu mới.'), findsOneWidget);
      expect(find.text('Tạo tài khoản'), findsWidgets);

      // Reverse back to Sign In
      await tester.ensureVisible(find.text('Đã có tài khoản? Đăng nhập'));
      await tester.pump();
      await tester.tap(find.text('Đã có tài khoản? Đăng nhập'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();

      expect(find.text('Chào mừng trở lại.'), findsOneWidget);
    },
  );

  testWidgets(
    'Demo login navigates to HomeShell, Dock tabs, Finance, Events, and Expense sheet',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(_buildTestApp());
      await tester.pump(const Duration(milliseconds: 1100));

      await tester.ensureVisible(find.text('Dùng thử ứng dụng · Demo'));
      await tester.tap(find.text('Dùng thử ứng dụng · Demo'));
      await tester.pump(const Duration(milliseconds: 1000));
      await tester.pumpAndSettle();

      // Home R01 + Floating Dock 5 actions
      expect(find.text('Số dư khả dụng'), findsOneWidget);
      expect(find.text('Chức năng yêu thích'), findsOneWidget);
      expect(find.text('Quản lý tài chính cá nhân'), findsOneWidget);
      expect(find.text('Trang chủ'), findsOneWidget);
      expect(find.text('Hoạt động'), findsOneWidget);
      expect(find.text('Cài đặt'), findsOneWidget);
      expect(find.text('Trợ lý'), findsOneWidget);

      // Open Personal Finance R02
      await tester.drag(find.byType(ListView).first, const Offset(0, -340));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('personal_finance_card')));
      await tester.pumpAndSettle();
      expect(find.text('Tổng quan theo kỳ'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Mục tiêu tiết kiệm'),
        150,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Mục tiêu tiết kiệm'), findsOneWidget);

      // Back to Home
      await tester.drag(find.byType(Scrollable).last, const Offset(0, 1000));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();

      // Tap (+) lime button to open AddExpenseModeSheet
      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Thêm chi tiêu'), findsOneWidget);
      expect(find.text('Nhập thủ công'), findsOneWidget);
      expect(find.text('Quét hóa đơn'), findsOneWidget);
      expect(find.text('Giọng nói'), findsOneWidget);
      expect(find.text('Phân tích văn bản'), findsOneWidget);

      // Open Record Expense R05 full page
      await tester.tap(find.text('Nhập thủ công'));
      await tester.pumpAndSettle();
      expect(find.text('Ghi chép chi tiêu'), findsWidgets);
      expect(find.text('Lưu & thêm tiếp'), findsOneWidget);

      // Back to HomeShell
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();

      // Switch to Settings (R04 Profile)
      await tester.tap(find.text('Cài đặt'));
      await tester.pumpAndSettle();
      expect(find.text('Hồ sơ cá nhân'), findsOneWidget);
      expect(find.text('Sức khỏe tài chính'), findsOneWidget);

      // Toggle Theme Mode Sáng -> Tối -> Sáng with mid-transition frames
      await tester.drag(find.byType(ListView).last, const Offset(0, -600));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tối'));
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.tap(find.text('Sáng'));
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.drag(find.byType(ListView).last, const Offset(0, 600));
      await tester.pumpAndSettle();

      // Navigate to Event Budgets (R03)
      await tester.drag(find.byType(ListView).last, const Offset(0, -340));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sự kiện chia sẻ'));
      await tester.pumpAndSettle();
      expect(find.text('Ngân sách sự kiện'), findsOneWidget);
      expect(find.textContaining('Đà Lạt'), findsOneWidget);

      // Back from Event Budgets, check Activities and Buddy Chat tabs
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Hoạt động'));
      await tester.pumpAndSettle();
      expect(find.text('Tổng chi theo bộ lọc'), findsOneWidget);

      await tester.tap(find.text('Trợ lý'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Xin chào, mình là Buddy'), findsOneWidget);
    },
  );

  testWidgets(
    'Responsive layout at 320dp and 430dp with Reduced Motion renders without overflow',
    (WidgetTester tester) async {
      for (final width in [320.0, 430.0]) {
        await tester.binding.setSurfaceSize(Size(width, 800));
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: _buildTestApp(key: ValueKey(width)),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        await tester.ensureVisible(find.text('Dùng thử ứng dụng · Demo'));
        await tester.tap(find.text('Dùng thử ứng dụng · Demo'));
        await tester.pump(const Duration(milliseconds: 1000));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      }
      await tester.binding.setSurfaceSize(null);
    },
  );

  testWidgets(
    'Financial numerals use lining/tabular features and true percentage labels',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                AmountText(amount: 123456789),
                AmountText(amount: 0),
                AmountText(amount: 7150000, isNegative: true),
                CircularProgressRing(ratio: 1.12),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('123.456.789 ₫'), findsOneWidget);
      expect(find.text('0 ₫'), findsOneWidget);
      expect(find.text('−7.150.000 ₫'), findsOneWidget);
      expect(find.text('112%'), findsOneWidget);

      final heroStyle = BbTypography.heroAmount();
      expect(
        heroStyle.fontFeatures,
        contains(const FontFeature.liningFigures()),
      );
      expect(
        heroStyle.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
    },
  );

  testWidgets('Mascot Mood Aura renders cleanly across all moods', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              BudgetMascotAvatar(
                size: 56,
                mood: BuddyMood.calm,
                animateAura: true,
              ),
              BudgetMascotAvatar(
                size: 56,
                mood: BuddyMood.nearLimit,
                animateAura: true,
              ),
              BudgetMascotAvatar(
                size: 56,
                mood: BuddyMood.thinking,
                animateAura: true,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
  });

  testWidgets('RecordExpensePage renders AI Origami draft chips cleanly', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_buildTestApp());
    await tester.pump(const Duration(milliseconds: 1100));
    await tester.ensureVisible(find.text('Dùng thử ứng dụng · Demo'));
    await tester.tap(find.text('Dùng thử ứng dụng · Demo'));
    await tester.pumpAndSettle();

    final navContext = tester.element(find.text('Số dư khả dụng'));
    Navigator.of(navContext).push(
      MaterialPageRoute(
        builder: (_) => RecordExpensePage(
          initialDraft: ExpenseDraft(
            date: DateTime(2026, 11, 26),
            amount: 85000,
            vendor: 'Highlands Coffee',
            categoryId: 1,
            sourceMode: ExpenseInputMode.image,
            reviewMessage: 'Đã trích xuất từ ảnh hóa đơn.',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Kiểm tra thông tin đã trích xuất'), findsOneWidget);
    expect(find.text('Nơi chi: Highlands Coffee'), findsOneWidget);
    expect(find.text('Số tiền: 85.000 ₫'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('WalletCardStack caps at 8 cards and supports tap-to-focus', (
    tester,
  ) async {
    final wallets = List.generate(
      10,
      (i) => Wallet(
        id: i + 1,
        userId: 1,
        name: 'Thẻ số ${i + 1}',
        walletType: i.isEven ? 'BANK' : 'E_WALLET',
        provider: i.isEven ? 'Techcombank' : 'MoMo',
        balance: (i + 1) * 500000,
        maskedAccount: '•••• ${1000 + i}',
      ),
    );

    int focusedIndex = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return Center(
                child: SizedBox(
                  width: 390,
                  child: WalletCardStack(
                    wallets: wallets,
                    focusedIndex: focusedIndex,
                    onFocusedIndexChanged: (next) {
                      setState(() => focusedIndex = next);
                    },
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(kMaxWalletStackCards, 8);
    // At focusedIndex = 0, only Level 0..2 (cards 1, 2, 3) are visible; Level 3+ are hidden
    expect(find.text('Thẻ số 1'), findsOneWidget);
    expect(find.text('Thẻ số 2'), findsOneWidget);
    expect(find.text('Thẻ số 3'), findsOneWidget);
    expect(find.text('Thẻ số 4'), findsNothing);
    expect(find.text('Thẻ số 8'), findsNothing);
    expect(find.text('Thẻ số 9'), findsNothing);
    expect(find.text('Thẻ số 10'), findsNothing);

    // Bounded viewport: all visible cards stay inside WalletCardStack bounds
    final stackRect = tester.getRect(find.byType(WalletCardStack));
    final card1Rect = tester.getRect(
      find.byKey(const ValueKey('wallet_stack_card_1')),
    );
    final card3Rect = tester.getRect(
      find.byKey(const ValueKey('wallet_stack_card_3')),
    );
    expect(card1Rect.top, greaterThanOrEqualTo(stackRect.top));
    expect(card3Rect.bottom, lessThanOrEqualTo(stackRect.bottom));

    final card2Rect = tester.getRect(
      find.byKey(const ValueKey('wallet_stack_card_2')),
    );
    await tester.tapAt(Offset(card2Rect.center.dx, card2Rect.bottom - 12));
    await tester.pumpAndSettle();
    expect(focusedIndex, 1);
    // Now Level 2 reaches card 4, while card 5+ remain hidden
    expect(find.text('Thẻ số 4'), findsOneWidget);
    expect(find.text('Thẻ số 5'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'WalletCardStack enforces 3 depth levels and bounded viewport for 0, 1, 2, 3, 8 cards',
    (tester) async {
      for (final count in [0, 1, 2, 3, 8]) {
        final wallets = List.generate(
          count,
          (i) => Wallet(
            id: i + 1,
            userId: 1,
            name: 'Ví $count-${i + 1}',
            walletType: 'BANK',
            balance: (i + 1) * 100000,
          ),
        );

        final focusTarget = count > 3 ? 3 : (count > 0 ? count - 1 : 0);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 390,
                  child: WalletCardStack(
                    wallets: wallets,
                    focusedIndex: focusTarget,
                    onFocusedIndexChanged: (_) {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        if (count == 8) {
          // Bidirectional 3-level depth around index 3 (cards 2..6 visible; 1, 7, 8 hidden)
          expect(find.text('Ví 8-1'), findsNothing);
          expect(find.text('Ví 8-2'), findsOneWidget);
          expect(find.text('Ví 8-4'), findsOneWidget);
          expect(find.text('Ví 8-6'), findsOneWidget);
          expect(find.text('Ví 8-7'), findsNothing);
          expect(find.text('Ví 8-8'), findsNothing);

          // Check viewport bounds
          final stackRect = tester.getRect(find.byType(WalletCardStack));
          for (final id in [2, 4, 6]) {
            final r = tester.getRect(
              find.byKey(ValueKey('wallet_stack_card_$id')),
            );
            expect(r.top, greaterThanOrEqualTo(stackRect.top));
            expect(r.bottom, lessThanOrEqualTo(stackRect.bottom));
          }
        }
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets('WalletCardStack supports vertical drag to change focus', (
    tester,
  ) async {
    final wallets = List.generate(
      5,
      (i) => Wallet(
        id: i + 1,
        userId: 1,
        name: 'Ví ${i + 1}',
        walletType: 'BANK',
        balance: 1000000 * (i + 1),
      ),
    );

    int focusedIndex = 2;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return Center(
                child: SizedBox(
                  width: 390,
                  child: WalletCardStack(
                    wallets: wallets,
                    focusedIndex: focusedIndex,
                    onFocusedIndexChanged: (next) {
                      setState(() => focusedIndex = next);
                    },
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.drag(find.byType(WalletCardStack), const Offset(0, 90));
    await tester.pumpAndSettle();

    expect(focusedIndex, isNot(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'WalletsPage renders stacked cards and actions at 390dp and 320dp',
    (tester) async {
      for (final width in [390.0, 320.0]) {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(_buildTestApp(key: ValueKey('wallets_$width')));
        await tester.pump(const Duration(milliseconds: 1100));
        await tester.ensureVisible(find.text('Dùng thử ứng dụng · Demo'));
        await tester.tap(find.text('Dùng thử ứng dụng · Demo'));
        await tester.pumpAndSettle();

        final navContext = tester.element(find.text('Số dư khả dụng'));
        Navigator.of(navContext).pushNamed(AppRoutes.wallets);
        await tester.pumpAndSettle();

        expect(find.text('Ví & Thẻ'), findsOneWidget);
        expect(find.text('3/8 thẻ trong ngăn xếp'), findsOneWidget);
        expect(find.text('Chỉnh sửa'), findsOneWidget);
        expect(find.text('Chuyển tiền'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
    },
  );

  testWidgets(
    'FinanceComparisonChart keeps tooltips bounded for first, highest, and last bars',
    (tester) async {
      final points = [
        const PeriodBarPoint(label: 'T1', income: 125000000, expense: 64000000),
        const PeriodBarPoint(label: 'T2', income: 95000000, expense: 142500000),
        const PeriodBarPoint(label: 'T3', income: 110000000, expense: 88000000),
      ];

      for (final width in [220.0, 440.0]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: width,
                  child: FinanceComparisonChart(points: points, height: 124),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final barChart = tester.widget<BarChart>(find.byType(BarChart));
        final tooltipData = barChart.data.barTouchData.touchTooltipData;
        expect(tooltipData.fitInsideHorizontally, isTrue);
        expect(tooltipData.fitInsideVertically, isTrue);
        expect(tooltipData.direction, TooltipDirection.auto);
        expect(tooltipData.maxContentWidth, greaterThanOrEqualTo(140.0));
        expect(
          barChart.data.titlesData.topTitles.sideTitles.reservedSize,
          greaterThanOrEqualTo(30.0),
        );

        final chartRect = tester.getRect(find.byType(BarChart));
        final initialHeight = chartRect.height;

        // Tap first, highest (middle), and last bars without layout shift or overflow
        for (final xFactor in [0.18, 0.50, 0.82]) {
          await tester.tapAt(
            Offset(
              chartRect.left + chartRect.width * xFactor,
              chartRect.center.dy,
            ),
          );
          await tester.pump();
          expect(tester.getRect(find.byType(BarChart)).height, initialHeight);
          expect(tester.takeException(), isNull);
        }
      }
    },
  );
}
