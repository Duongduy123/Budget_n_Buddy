import 'package:provider/provider.dart';
import 'package:budget_buddy/features/trips/presentation/controllers/trip_controller.dart';
import 'package:budget_buddy/features/trips/presentation/pages/trips_page.dart';
import 'package:budget_buddy/core/widgets/golden_wave_card.dart';
import 'package:budget_buddy/core/widgets/luminous_surfaces.dart';
import 'package:budget_buddy/core/design/design_tokens.dart';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:budget_buddy/app.dart';
import 'package:budget_buddy/core/constants/app_routes.dart';
import 'package:budget_buddy/core/design/app_typography.dart';
import 'package:budget_buddy/core/services/ai_parser_service.dart';
import 'package:budget_buddy/core/widgets/floating_dock.dart';
import 'package:budget_buddy/features/dashboard/presentation/pages/home_shell.dart';
import 'package:budget_buddy/features/transactions/presentation/pages/transactions_page.dart';
import 'package:budget_buddy/core/widgets/amount_text.dart';
import 'package:budget_buddy/core/widgets/finance_chart_panel.dart';
import 'package:budget_buddy/core/widgets/mascot_avatar.dart';
import 'package:budget_buddy/features/transactions/presentation/pages/record_expense_page.dart';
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
      await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -340));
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
      await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -600));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tối'));
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.tap(find.text('Sáng'));
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.drag(find.byType(CustomScrollView).last, const Offset(0, 600));
      await tester.pumpAndSettle();

      // Navigate to Event Budgets (R03)
      await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -340));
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
        expect(find.text('3/8 ví'), findsOneWidget);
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

  testWidgets('WalletsPage keeps selection by wallet ID and reacts to delete', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(_buildTestApp());
    await tester.pump(const Duration(milliseconds: 1100));
    await tester.ensureVisible(find.text('Dùng thử ứng dụng · Demo'));
    await tester.tap(find.text('Dùng thử ứng dụng · Demo'));
    await tester.pumpAndSettle();
    final navContext = tester.element(find.text('Số dư khả dụng'));
    Navigator.of(navContext).pushNamed(AppRoutes.wallets);
    await tester.pumpAndSettle();

    String selected() => tester
        .widget<Text>(find.byKey(const ValueKey('wallet_panel_title')))
        .data!;

    final first = selected();

    await tester.ensureVisible(find.byTooltip('Ví sau'));
    await tester.tap(find.byTooltip('Ví sau'));
    await tester.pumpAndSettle();
    final second = selected();
    expect(second, isNot(first));
    expect(find.textContaining('2 / 3 ví'), findsOneWidget);

    // Delete the selected wallet: selection falls to a remaining wallet.
    await tester.ensureVisible(find.text('Xóa'));
    await tester.tap(find.text('Xóa'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('wallet_delete_confirm')));
    await tester.pumpAndSettle();
    expect(find.textContaining('/ 2 ví'), findsOneWidget);
    expect(selected(), isNot(second));
    expect(find.text('2/8 ví'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  Future<void> openWallets(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(_buildTestApp());
    await tester.pump(const Duration(milliseconds: 1100));
    await tester.ensureVisible(find.text('Dùng thử ứng dụng · Demo'));
    await tester.tap(find.text('Dùng thử ứng dụng · Demo'));
    await tester.pumpAndSettle();
    final navContext = tester.element(find.text('Số dư khả dụng'));
    Navigator.of(navContext).pushNamed(AppRoutes.wallets);
    await tester.pumpAndSettle();
  }

  Future<void> addWallet(WidgetTester tester, String name) async {
    await tester.ensureVisible(find.text('Thêm ví'));
    await tester.tap(find.text('Thêm ví'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, name);
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
  }

  Finder pill(String text) => find.byWidgetPredicate(
    (w) =>
        w is Text &&
        w.key == const ValueKey('wallet_count_pill') &&
        w.data == text,
  );

  testWidgets('Wallet capacity: 7/8 can add, 8/8 blocked, deletion restores', (
    tester,
  ) async {
    await openWallets(tester);
    expect(pill('3/8 ví'), findsOneWidget);

    for (var i = 4; i <= 7; i++) {
      await addWallet(tester, 'Ví thêm $i');
    }
    expect(pill('7/8 ví'), findsOneWidget);

    await addWallet(tester, 'Ví thêm 8'); // 7 -> 8 is allowed
    expect(pill('8/8 ví'), findsOneWidget);

    // 8/8: dialog does not open, feedback is shown, count unchanged.
    await tester.ensureVisible(find.text('Thêm ví'));
    await tester.tap(find.text('Thêm ví'));
    await tester.pumpAndSettle();
    expect(find.text('Thêm / Tích hợp ví'), findsNothing);
    expect(find.textContaining('tối đa 8 ví'), findsOneWidget);
    expect(pill('8/8 ví'), findsOneWidget);

    // Delete one -> capacity restored.
    await tester.ensureVisible(find.text('Xóa'));
    await tester.tap(find.text('Xóa'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('wallet_delete_confirm')));
    await tester.pumpAndSettle();
    expect(pill('7/8 ví'), findsOneWidget);
    await addWallet(tester, 'Ví thêm lại');
    expect(pill('8/8 ví'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Delete confirmation: cancel keeps data, confirm deletes', (
    tester,
  ) async {
    await openWallets(tester);
    final name = tester
        .widget<Text>(find.byKey(const ValueKey('wallet_panel_title')))
        .data!;

    await tester.ensureVisible(find.text('Xóa'));
    await tester.tap(find.text('Xóa'));
    await tester.pumpAndSettle();
    expect(find.text('Xóa ví?'), findsOneWidget);
    expect(find.textContaining('"$name"'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('wallet_delete_cancel')));
    await tester.pumpAndSettle();
    expect(find.text('Xóa ví?'), findsNothing);
    expect(pill('3/8 ví'), findsOneWidget);

    await tester.tap(find.text('Xóa'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('wallet_delete_confirm')));
    await tester.pumpAndSettle();
    expect(pill('2/8 ví'), findsOneWidget);
  });

  testWidgets('Wallet page shows exactly one shared dock and navigates', (
    tester,
  ) async {
    await openWallets(tester);
    expect(find.byType(FloatingNavigationDock), findsOneWidget);
    final dock = tester.widget<FloatingNavigationDock>(
      find.byType(FloatingNavigationDock),
    );
    expect(dock.activeIndex, -1, reason: 'Wallets is not a dock tab');
    for (final label in ['Trang chủ', 'Hoạt động', 'Cài đặt', 'Trợ lý']) {
      expect(find.text(label), findsOneWidget);
    }

    await tester.tap(find.text('Hoạt động'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeShell), findsOneWidget);
    expect(find.byType(TransactionsPage), findsOneWidget);
    expect(find.byType(FloatingNavigationDock), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'HomeShell atmosphere follows the tab: Home, Activity, Profile, Buddy default',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(_buildTestApp());
      await tester.pump(const Duration(milliseconds: 1100));
      await tester.ensureVisible(find.text('Dùng thử ứng dụng · Demo'));
      await tester.tap(find.text('Dùng thử ứng dụng · Demo'));
      await tester.pumpAndSettle();

      BbPageRecipe? shellRecipe() => tester
          .widgetList<BbCanvasShell>(find.byType(BbCanvasShell))
          .first
          .recipe;

      expect(shellRecipe(), BbPageRecipe.home);
      await tester.tap(find.text('Hoạt động'));
      await tester.pumpAndSettle();
      expect(shellRecipe(), BbPageRecipe.activity);
      await tester.tap(find.text('Cài đặt'));
      await tester.pumpAndSettle();
      expect(shellRecipe(), BbPageRecipe.profile);
      await tester.tap(find.text('Trợ lý'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        shellRecipe(),
        isNull,
        reason: 'Buddy tab keeps the default canvas',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Profile (Sage Porcelain) uses recipe materials, no legacy panels',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(_buildTestApp());
      await tester.pump(const Duration(milliseconds: 1100));
      await tester.ensureVisible(find.text('Dùng thử ứng dụng · Demo'));
      await tester.tap(find.text('Dùng thử ứng dụng · Demo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cài đặt'));
      await tester.pumpAndSettle();

      expect(find.text('Chỉnh sửa hồ sơ'), findsOneWidget);
      expect(find.text('Sức khỏe tài chính'), findsOneWidget);
      expect(find.byType(RecipeHeroSurface), findsOneWidget);
      expect(
        tester.widget<InsightSurface>(find.byType(InsightSurface)).recipe,
        BbPageRecipe.profile,
      );
      expect(find.byType(UtilityGlassSurface), findsWidgets);
      expect(find.byType(BackdropFilter), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Personal Finance (Glacier Teal): no Golden Wave, recipe KPIs', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(_buildTestApp());
    await tester.pump(const Duration(milliseconds: 1100));
    await tester.ensureVisible(find.text('Dùng thử ứng dụng · Demo'));
    await tester.tap(find.text('Dùng thử ứng dụng · Demo'));
    await tester.pumpAndSettle();
    final navContext = tester.element(find.text('Số dư khả dụng'));
    Navigator.of(navContext).pushNamed(AppRoutes.personalFinance);
    await tester.pumpAndSettle();

    expect(find.text('Tổng quan theo kỳ'), findsOneWidget);
    expect(find.byType(GoldenWaveCard), findsNothing);
    expect(
      tester
          .widgetList<BbCanvasShell>(find.byType(BbCanvasShell))
          .any((w) => w.recipe == BbPageRecipe.finance),
      isTrue,
    );
    expect(
      tester
          .widgetList<LuminousSignatureCard>(find.byType(LuminousSignatureCard))
          .any((w) => w.recipe == BbPageRecipe.finance),
      isTrue,
    );
    expect(find.byType(RecipeHeroSurface), findsOneWidget);
    expect(
      tester.widget<RecipeHeroSurface>(find.byType(RecipeHeroSurface)).tone,
      BbRecipeHeroTone.kpi,
    );
    expect(find.text('Tổng chi tiêu'), findsOneWidget);
    expect(find.byType(FinanceComparisonChart), findsOneWidget);
    // Period toggle still switches the chart caption.
    await tester.tap(find.text('Tuần'));
    await tester.pumpAndSettle();
    expect(find.text('Phân bổ theo tuần trong tháng'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Event page shows exactly one shared dock and navigates', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(_buildTestApp());
    await tester.pump(const Duration(milliseconds: 1100));
    await tester.ensureVisible(find.text('Dùng thử ứng dụng · Demo'));
    await tester.tap(find.text('Dùng thử ứng dụng · Demo'));
    await tester.pumpAndSettle();
    final navContext = tester.element(find.text('Số dư khả dụng'));
    Navigator.of(navContext).pushNamed(AppRoutes.trips);
    await tester.pumpAndSettle();

    expect(find.text('Ngân sách sự kiện'), findsOneWidget);
    expect(find.byType(FloatingNavigationDock), findsOneWidget);
    expect(
      tester
          .widget<FloatingNavigationDock>(find.byType(FloatingNavigationDock))
          .activeIndex,
      -1,
      reason: 'Events is not a dock tab',
    );
    for (final label in ['Trang chủ', 'Hoạt động', 'Cài đặt', 'Trợ lý']) {
      expect(find.text(label), findsOneWidget);
    }

    // Settlement panel stays reachable above the dock.
    await tester.scrollUntilVisible(
      find.text('Khoản cần tất toán'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Khoản cần tất toán'), findsOneWidget);

    await tester.tap(find.text('Hoạt động'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeShell), findsOneWidget);
    expect(find.byType(TransactionsPage), findsOneWidget);
    expect(find.byType(FloatingNavigationDock), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Event page (Golden Horizon): recipe, no Golden Wave, safe states',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(_buildTestApp());
      await tester.pump(const Duration(milliseconds: 1100));
      await tester.ensureVisible(find.text('Dùng thử ứng dụng · Demo'));
      await tester.tap(find.text('Dùng thử ứng dụng · Demo'));
      await tester.pumpAndSettle();
      final navContext = tester.element(find.text('Số dư khả dụng'));
      Navigator.of(navContext).pushNamed(AppRoutes.trips);
      await tester.pumpAndSettle();

      // Recipe integration + legacy removal.
      expect(find.text('Ngân sách sự kiện'), findsOneWidget);
      expect(find.byType(GoldenWaveCard), findsNothing);
      expect(
        tester
            .widgetList<BbCanvasShell>(find.byType(BbCanvasShell))
            .any((w) => w.recipe == BbPageRecipe.event),
        isTrue,
      );
      expect(
        tester
            .widgetList<LuminousSignatureCard>(
              find.byType(LuminousSignatureCard),
            )
            .any((w) => w.recipe == BbPageRecipe.event),
        isTrue,
      );
      expect(find.text('Ngân sách sự kiện đang mở'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Khoản cần tất toán'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Khoản cần tất toán'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Sẽ nhận lại'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Cần trả thêm'), findsOneWidget);
      await tester.drag(find.byType(CustomScrollView).first, const Offset(0, 3000));
      await tester.pumpAndSettle();

      // Failed / missing cover images fall back to the tonal surface.
      final images = tester.widgetList<Image>(find.byType(Image)).toList();
      expect(images, isNotEmpty);
      for (final img in images) {
        final fallback = img.errorBuilder!(
          tester.element(find.byType(TripsPage)),
          Exception('missing'),
          StackTrace.empty,
        );
        expect(fallback, isA<ColoredBox>());
      }

      // Zero-budget: no division by zero / layout errors.
      final ctx = tester.element(find.byType(TripsPage));
      final trips = Provider.of<TripController>(ctx, listen: false);
      for (final t in List.of(trips.trips)) {
        await trips.updateBudgetLimit(t.id!, 0);
      }
      await tester.pumpAndSettle();
      expect(find.text('Chưa đặt'), findsWidgets);
      expect(tester.takeException(), isNull);

      // Empty event list.
      for (final t in List.of(trips.trips)) {
        await trips.deleteTrip(t.id!);
      }
      await tester.pumpAndSettle();
      expect(find.text('Chưa có sự kiện nào'), findsOneWidget);
      expect(tester.takeException(), isNull);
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
