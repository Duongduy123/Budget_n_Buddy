import 'dart:io';
import 'dart:ui' as ui;

import 'package:budget_buddy/app.dart';
import 'package:budget_buddy/core/constants/app_routes.dart';
import 'package:budget_buddy/core/design/app_typography.dart';
import 'package:budget_buddy/core/design/design_tokens.dart';
import 'package:budget_buddy/core/services/ai_parser_service.dart';
import 'package:budget_buddy/core/theme/app_theme.dart';
import 'package:budget_buddy/core/widgets/amount_text.dart';
import 'package:budget_buddy/core/widgets/finance_chart_panel.dart';
import 'package:budget_buddy/core/widgets/floating_dock.dart';
import 'package:budget_buddy/core/widgets/golden_wave_card.dart';
import 'package:budget_buddy/core/widgets/ivory_panel.dart';
import 'package:budget_buddy/core/widgets/luminous_surfaces.dart';
import 'package:budget_buddy/core/widgets/material_system_preview_page.dart';
import 'package:budget_buddy/domain/entities/wallet.dart';
import 'package:budget_buddy/features/wallets/presentation/widgets/wallet_card_stack.dart';
import 'package:budget_buddy/data/repos/mock_auth_repo.dart';
import 'package:budget_buddy/data/repos/mock_budget_repo.dart';
import 'package:budget_buddy/data/repos/mock_category_repo.dart';
import 'package:budget_buddy/data/repos/mock_notification_repo.dart';
import 'package:budget_buddy/data/repos/mock_transaction_repo.dart';
import 'package:budget_buddy/data/repos/mock_trip_repo.dart';
import 'package:budget_buddy/features/dashboard/presentation/pages/dashboard_page.dart';
import 'package:budget_buddy/features/transactions/presentation/widgets/activity_signature_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _buildDemoApp({Key? key}) {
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
  test('P1 design tokens, layout metrics, and themes stay calibrated', () {
    final m360 = BbLayoutMetrics.fromWidth(360);
    final m390 = BbLayoutMetrics.fromWidth(390);
    final m430 = BbLayoutMetrics.fromWidth(430);
    final m1280 = BbLayoutMetrics.fromWidth(1280);

    expect(m360.isCompact, isTrue);
    expect(m360.gutter, 14);
    expect(m360.chartHeight, 70);
    expect(m360.brandSize, 18.5);
    expect(m360.pageTitleSize, 24);

    expect(m390.isCompact, isFalse);
    expect(m390.isExpanded, isFalse);
    expect(m390.gutter, 16);
    expect(m390.chartHeight, 76);
    expect(m390.brandSize, 19.5);
    expect(m390.pageTitleSize, 26);

    expect(m430.isExpanded, isTrue);
    expect(m430.chartHeight, 82);
    expect(m430.heroAmountSize, 32.0);
    // Responsive preview constrains >430dp without global scaling
    expect(m1280.heroAmountSize, m430.heroAmountSize);

    expect(BbTypography.brand().fontFamily, BbTypography.wordmarkFamily);
    expect(
      BbTypography.heroAmount().fontFeatures,
      containsAll(BbTypography.financialFeatures),
    );
    expect(AppTheme.lightTheme.scaffoldBackgroundColor, BbColors.canvasMid);
    expect(AppTheme.darkTheme.scaffoldBackgroundColor, BbColors.darkCanvas);
    expect(
      BbCategoryBadgeStyle.resolve('Thực phẩm').fill,
      const Color(0xFFDCF2EE),
    );
    expect(
      BbCategoryBadgeStyle.resolve('Mua sắm').fill,
      const Color(0xFFF2E7F5),
    );
  });

  testWidgets(
    'Phase 2 shared Cool Luminous surfaces render all 7 variants with zero BackdropFilter and constrained 430px desktop preview',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      var cardTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          home: Scaffold(
            body: BbCanvasShell(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const BbLuminousTopBar(unreadCount: 2),
                  const SizedBox(height: 16),
                  LuminousSignatureCard(
                    key: const ValueKey('sig_card'),
                    onTap: () => cardTapped = true,
                    chartLayer: const ActivitySignatureChart(
                      series: ActivityChartSeries(
                        totals: [120000, 350000, 210000],
                        personal: [120000, 250000, 210000],
                        revisionKey: 'test',
                      ),
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Tổng chi theo bộ lọc'),
                        Text('−680.000 ₫'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  const UtilityGlassSurface(
                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Text('Utility Capsule'),
                  ),
                  const SizedBox(height: 12),
                  const SupportingGlassSurface(child: Text('Detail Card')),
                  const SizedBox(height: 12),
                  const InsightSurface(child: Text('Insight Aqua')),
                  const SizedBox(height: 12),
                  const InsightSurface(
                    useLavender: true,
                    child: Text('Insight Lavender'),
                  ),
                  const SizedBox(height: 12),
                  const ArchiveHeaderSurface(child: Text('LỊCH SỬ')),
                  const SizedBox(height: 12),
                  const PopupGlassSurface(child: Text('Popup')),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Desktop preview stays calibrated to maxWidth 430
      final cardWidth = tester
          .getRect(find.byKey(const ValueKey('sig_card')))
          .width;
      expect(cardWidth, lessThanOrEqualTo(BbSpacing.mobilePreviewMaxWidth));
      expect(find.byType(BackdropFilter), findsNothing);
      await tester.tap(find.byKey(const ValueKey('sig_card')));
      await tester.pump();
      expect(cardTapped, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Phase 3 canonical Activity page renders cleanly at 360x800, 390x844, 430x932 and handles interactions',
    (tester) async {
      for (final size in const [
        Size(360, 800),
        Size(390, 844),
        Size(430, 932),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(_buildDemoApp(key: ValueKey(size)));
        await tester.pump(const Duration(milliseconds: 1100));
        await tester.ensureVisible(find.text('Dùng thử ứng dụng · Demo'));
        await tester.tap(find.text('Dùng thử ứng dụng · Demo'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Hoạt động'));
        await tester.pumpAndSettle();

        expect(find.byType(LuminousSignatureCard), findsOneWidget);
        expect(find.text('Tổng chi theo bộ lọc'), findsOneWidget);
        expect(find.text('Chi cá nhân'), findsOneWidget);
        expect(find.text('Chi chia sẻ'), findsOneWidget);
        expect(tester.takeException(), isNull);

        if (const bool.fromEnvironment('SAVE_PREVIEWS')) {
          final element = tester.element(find.byType(Scaffold).first);
          await tester.runAsync(() async {
            final img = await captureImage(element);
            final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
            if (bytes != null) {
              await File(
                'C:/Users/Duy/.gemini/antigravity/brain/ff43040a-50a3-4aff-bd34-fbbd4f4e88ce/activity_${size.width.toInt()}x${size.height.toInt()}.png',
              ).writeAsBytes(bytes.buffer.asUint8List());
            }
          });
        }
      }

      // Test interactive filters, popups, row detail expansion, and scroll compact rail at 390x844
      await tester.tap(find.text('Chia sẻ'));
      await tester.pumpAndSettle();
      expect(find.byType(LuminousSignatureCard), findsOneWidget);

      await tester.tap(find.text('Tất cả').first);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Sắp xếp'));
      await tester.pumpAndSettle();
      expect(find.text('Sắp xếp giao dịch'), findsOneWidget);
      await tester.tap(find.text('Số tiền cao nhất'));
      await tester.pumpAndSettle();

      // Scroll past 155px hysteresis threshold to trigger compact header + collapsed search
      final scrollable = find.byType(CustomScrollView).first;
      await tester.drag(scrollable, const Offset(0, -320));
      await tester.pumpAndSettle();
      final searchToggle = find.bySemanticsLabel('Mở tìm kiếm');
      expect(searchToggle, findsOneWidget);

      // Expand first visible transaction row detail drawer
      final txRow = find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('activity_tx_row_'),
      );
      if (txRow.evaluate().isNotEmpty) {
        await tester.scrollUntilVisible(
          txRow.first,
          120,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(txRow.first);
        await tester.pumpAndSettle();
        expect(find.text('Đánh dấu giao dịch'), findsOneWidget);
        expect(find.text('Xóa'), findsOneWidget);
      }

      await tester.tap(searchToggle);
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsWidgets);

      expect(tester.takeException(), isNull);

      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
    },
  );

  testWidgets(
    'P2.4.2 shared responsive shell and dock align with gutters across 360, 390, 430, and 1280x800',
    (tester) async {
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final expectations = <(Size, double, double)>[
        (const Size(360, 800), 14.0, 346.0),
        (const Size(390, 844), 16.0, 374.0),
        (const Size(430, 932), 16.0, 414.0),
        (const Size(1280, 800), 441.0, 839.0),
      ];

      for (final (size, expectedLeft, expectedRight) in expectations) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(_buildDemoApp(key: ValueKey('shell_$size')));
        await tester.pump(const Duration(milliseconds: 1100));
        await tester.ensureVisible(find.text('Dùng thử ứng dụng · Demo'));
        await tester.tap(find.text('Dùng thử ứng dụng · Demo'));
        await tester.pumpAndSettle();

        final dockFinder = find.byType(FloatingNavigationDock);
        expect(dockFinder, findsOneWidget);
        final dockRowFinder = find.descendant(
          of: dockFinder,
          matching: find.byType(Row),
        );
        final dockRect = tester.getRect(dockRowFinder.first);
        expect(dockRect.left, closeTo(expectedLeft, 0.5));
        expect(dockRect.right, closeTo(expectedRight, 0.5));

        await tester.tap(find.text('Hoạt động'));
        await tester.pumpAndSettle();
        final dockActivityRect = tester.getRect(dockRowFinder.first);
        expect(dockActivityRect.left, closeTo(expectedLeft, 0.5));
        expect(dockActivityRect.right, closeTo(expectedRight, 0.5));

        await tester.tap(find.text('Cài đặt'));
        await tester.pumpAndSettle();
        final dockProfileRect = tester.getRect(dockRowFinder.first);
        expect(dockProfileRect.left, closeTo(expectedLeft, 0.5));
        expect(dockProfileRect.right, closeTo(expectedRight, 0.5));

        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'P2.4.3 Home uses LuminousSignatureCard hierarchy, high-contrast balance, and crisp responsive heading',
    (tester) async {
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      for (final size in const [
        Size(360, 800),
        Size(390, 844),
        Size(430, 932),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(_buildDemoApp(key: ValueKey('home_$size')));
        await tester.pump(const Duration(milliseconds: 1100));
        await tester.ensureVisible(find.text('Dùng thử ứng dụng · Demo'));
        await tester.tap(find.text('Dùng thử ứng dụng · Demo'));
        await tester.pumpAndSettle();

        final homeScope = find.byType(DashboardPage);
        expect(
          find.descendant(
            of: homeScope,
            matching: find.byType(LuminousSignatureCard),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: homeScope, matching: find.byType(GoldenWaveCard)),
          findsNothing,
        );
        expect(
          find.descendant(
            of: homeScope,
            matching: find.byType(UtilityGlassSurface),
          ),
          findsNWidgets(6),
        );
        expect(find.byType(BackdropFilter), findsNothing);

        final homeScrollable = find
            .descendant(of: homeScope, matching: find.byType(Scrollable))
            .first;

        // Scroll to bring Personal Finance & Upcoming Event into viewport
        await tester.scrollUntilVisible(
          find.byKey(const Key('personal_finance_card')),
          180,
          scrollable: homeScrollable,
        );
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: homeScope,
            matching: find.byType(SupportingGlassSurface),
          ),
          findsOneWidget,
        );

        await tester.scrollUntilVisible(
          find.descendant(of: homeScope, matching: find.byType(InsightSurface)),
          180,
          scrollable: homeScrollable,
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: homeScope, matching: find.byType(InsightSurface)),
          findsOneWidget,
        );

        // Toggle Tháng / Tuần works cleanly
        await tester.scrollUntilVisible(
          find.text('Tuần'),
          -180,
          scrollable: homeScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tuần'));
        await tester.pumpAndSettle();
        expect(find.text('Theo tuần'), findsOneWidget);
        await tester.tap(find.text('Tháng'));
        await tester.pumpAndSettle();
        expect(find.text('Theo tháng'), findsOneWidget);

        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'P2.4.4 Shared emerald leaf brand, quiet headers, and Luminous Login across 360, 390, 430, 1280x800',
    (tester) async {
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      for (final size in const [
        Size(360, 800),
        Size(390, 844),
        Size(430, 932),
        Size(1280, 800),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(_buildDemoApp(key: ValueKey('p244_$size')));
        await tester.pump();

        expect(find.byType(BbLeafMark), findsOneWidget);
        expect(find.text('Chào mừng trở lại.'), findsOneWidget);
        expect(find.text('Theo dõi'), findsOneWidget);
        expect(find.text('Lập ngân sách'), findsOneWidget);
        expect(find.text('Chạm đến'), findsOneWidget);
        expect(find.text('Email'), findsOneWidget);
        expect(find.text('Mật khẩu'), findsOneWidget);
        expect(find.text('Đăng nhập'), findsOneWidget);
        expect(find.text('Dùng thử ứng dụng · Demo'), findsOneWidget);
        expect(find.text('Đăng ký tài khoản'), findsOneWidget);
        expect(find.byType(BackdropFilter), findsNothing);
        expect(tester.takeException(), isNull);
      }

      // Verify password visibility toggle, remember me, recovery, validation error
      await tester.tap(find.byTooltip('Hiện mật khẩu'));
      await tester.pump();
      expect(find.byTooltip('Ẩn mật khẩu'), findsOneWidget);

      await tester.tap(find.text('Quên mật khẩu?'));
      await tester.pump();
      expect(
        find.textContaining('Khôi phục mật khẩu sẽ gửi liên kết'),
        findsOneWidget,
      );

      await tester.tap(find.text('Đăng nhập'));
      await tester.pump();
      expect(find.text('Vui lòng nhập email'), findsOneWidget);
      expect(find.text('Vui lòng nhập mật khẩu'), findsOneWidget);

      // Verify enlarged text scaling at 360dp compact width produces zero overflow
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.35)),
          child: _buildDemoApp(key: const ValueKey('p244_scaled_360')),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'P2.4.4b Surface-aware foreground contrast on GoldenWaveCard, Wallets, and Trips',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                const AmountText(amount: 100000),
                const CircularProgressRing(
                  ratio: 0.65,
                  centerSubtitle: 'Light',
                ),
                GoldenWaveCard(
                  child: Column(
                    children: [
                      const AmountText(amount: 5000000),
                      const CircularProgressRing(
                        ratio: 0.72,
                        centerSubtitle: 'Dark',
                      ),
                      Builder(
                        builder: (context) => Text(
                          'Hero',
                          style: BbTypography.heroAmount(
                            color: BbColors.heroAmountOn(
                              BbSurfaceTheme.isDark(context),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final lightAmount = tester.widget<Text>(find.text('100.000 ₫'));
      expect(lightAmount.style?.color, BbColors.ink);

      final darkAmount = tester.widget<Text>(find.text('5.000.000 ₫'));
      expect(darkAmount.style?.color, BbColors.onDarkPrimary);

      final lightPct = tester.widget<Text>(find.text('65%'));
      expect(lightPct.style?.color, BbColors.ink);

      final darkPct = tester.widget<Text>(find.text('72%'));
      expect(darkPct.style?.color, BbColors.onDarkPrimary);

      final heroText = tester.widget<Text>(find.text('Hero'));
      expect(heroText.style?.color, BbColors.onDarkPrimary);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'P3.1 Shared Chromatic Material System covers accents, card materials, surface variants, and interactive preview without BackdropFilter',
    (tester) async {
      // 1. Verify enums & token specs
      expect(BbAmbientAccent.values.length, 4);
      expect(BbCardMaterial.values.length, 4);
      expect(BbSurfaceVariant.values.length, 6);

      for (final accent in BbAmbientAccent.values) {
        final spec = BbAmbientSpec.resolve(accent);
        expect(spec.label, isNotEmpty);
        expect(spec.primaryBloom.a, greaterThan(0));
      }

      expect(
        BbFinancialCardSpec.resolve(BbCardMaterial.emeraldObsidian)
            .isDarkSurface,
        isTrue,
      );
      for (final lightMat in [
        BbCardMaterial.lavenderTitanium,
        BbCardMaterial.glacierPlatinum,
        BbCardMaterial.savingsPearl,
      ]) {
        expect(BbFinancialCardSpec.resolve(lightMat).isDarkSurface, isFalse);
      }

      // 2. Verify FinancialCardSurface polarity & AmountText contrast
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Column(
              children: const [
                FinancialCardSurface(
                  material: BbCardMaterial.emeraldObsidian,
                  child: AmountText(amount: 1200000),
                ),
                FinancialCardSurface(
                  material: BbCardMaterial.lavenderTitanium,
                  child: AmountText(amount: 850000),
                ),
              ],
            ),
          ),
        ),
      );

      final darkCardAmount = tester.widget<Text>(find.text('1.200.000 ₫'));
      expect(darkCardAmount.style?.color, BbColors.onDarkPrimary);

      final lightCardAmount = tester.widget<Text>(find.text('850.000 ₫'));
      expect(lightCardAmount.style?.color, BbColors.ink);
      expect(find.byType(BackdropFilter), findsNothing);

      // 3. Verify MaterialSystemPreviewPage renders cleanly at mobile & desktop widths
      for (final size in [
        const ui.Size(360, 800),
        const ui.Size(390, 844),
        const ui.Size(430, 932),
        const ui.Size(1280, 800),
      ]) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(size),
            theme: AppTheme.lightTheme,
            home: const MaterialSystemPreviewPage(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(ContextualAuroraSurface), findsWidgets);
        expect(find.byType(BackdropFilter), findsNothing);

        final scrollable = find.byType(Scrollable).first;
        for (final label in [
          'Emerald Obsidian',
          'Lavender Titanium',
          'Glacier Platinum',
          'Savings Pearl',
          'Signature Luminous',
          'Supporting Glass',
          'Insight Glass',
          'Emerald Action CTA',
        ]) {
          await tester.scrollUntilVisible(
            find.text(label),
            220,
            scrollable: scrollable,
          );
          await tester.pumpAndSettle();
          expect(find.text(label), findsWidgets);
        }

        expect(find.byType(BackdropFilter), findsNothing);
        expect(tester.takeException(), isNull);
      }

      // 4. Verify interactive ambient accent switching
      await tester.binding.setSurfaceSize(const ui.Size(390, 844));
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const MaterialSystemPreviewPage(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Lavender').first);
      await tester.pumpAndSettle();
      expect(find.text('Contextual Aurora Glass · Lavender'), findsOneWidget);

      await tester.tap(find.text('Pearl').first);
      await tester.pumpAndSettle();
      expect(find.text('Contextual Aurora Glass · Pearl'), findsOneWidget);

      await tester.binding.setSurfaceSize(null);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'P3.2 Production Wallet migration uses FinancialCardSurface, LuminousSignatureCard, hardware-appropriate emblems, and preserves deck mechanics',
    (tester) async {
      // 1. Material resolution covers all 4 canonical materials cleanly
      expect(
        resolveWalletCardMaterial(
          const Wallet(
            id: 1,
            userId: 1,
            name: 'Techcombank',
            walletType: 'BANK',
            provider: 'TECHCOMBANK',
          ),
          0,
        ),
        BbCardMaterial.emeraldObsidian,
      );
      expect(
        resolveWalletCardMaterial(
          const Wallet(
            id: 2,
            userId: 1,
            name: 'Ví MoMo',
            walletType: 'E_WALLET',
            provider: 'MOMO',
          ),
          1,
        ),
        BbCardMaterial.lavenderTitanium,
      );
      expect(
        resolveWalletCardMaterial(
          const Wallet(
            id: 3,
            userId: 1,
            name: 'Thẻ tín dụng',
            walletType: 'CREDIT_CARD',
            provider: 'VIB',
          ),
          2,
        ),
        BbCardMaterial.glacierPlatinum,
      );
      expect(
        resolveWalletCardMaterial(
          const Wallet(
            id: 4,
            userId: 1,
            name: 'Tiết kiệm dự phòng',
            walletType: 'CASH',
            provider: 'MANUAL',
          ),
          0,
        ),
        BbCardMaterial.savingsPearl,
      );

      // 2. Verify authentic symbols per wallet type (no fake wifi icon)
      final fourWallets = const [
        Wallet(
          id: 1,
          userId: 1,
          name: 'Ví chính',
          walletType: 'BANK',
          provider: 'TECHCOMBANK',
          balance: 8500000,
          maskedAccount: '**** 8912',
          defaultWallet: true,
        ),
        Wallet(
          id: 2,
          userId: 1,
          name: 'Ví điện tử',
          walletType: 'E_WALLET',
          provider: 'MOMO',
          balance: 2300000,
          maskedAccount: '**** 8842',
        ),
        Wallet(
          id: 3,
          userId: 1,
          name: 'Tài khoản',
          walletType: 'CREDIT_CARD',
          provider: 'ACB',
          balance: 4850000,
          maskedAccount: '**** 4019',
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 390,
                child: WalletCardStack(
                  wallets: fourWallets,
                  focusedIndex: 1,
                  onFocusedIndexChanged: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(FinancialCardSurface), findsNWidgets(3));
      expect(find.byType(BbEmvChipGraphic), findsNWidgets(2));
      expect(find.byType(BbWalletOutlineSymbol), findsOneWidget);
      expect(find.byType(BbCardLeafWatermark), findsNWidgets(3));
      expect(find.byIcon(Icons.wifi_rounded), findsNothing);
      expect(find.byType(BackdropFilter), findsNothing);

      final darkWalletAmount = tester.widget<Text>(find.text('8.500.000 ₫'));
      expect(darkWalletAmount.style?.color, BbColors.onDarkPrimary);

      final lightWalletAmount = tester.widget<Text>(find.text('2.300.000 ₫'));
      expect(lightWalletAmount.style?.color, const Color(0xFF231636));

      // 3. Full WalletsPage uses LuminousSignatureCard (0 GoldenWaveCard, 0 IvoryPanel) across viewports
      for (final size in [
        const ui.Size(360, 800),
        const ui.Size(390, 844),
        const ui.Size(430, 932),
        const ui.Size(1280, 800),
      ]) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpWidget(_buildDemoApp(key: ValueKey('p32_$size')));
        await tester.pump(const Duration(milliseconds: 1100));
        await tester.ensureVisible(find.text('Dùng thử ứng dụng · Demo'));
        await tester.tap(find.text('Dùng thử ứng dụng · Demo'));
        await tester.pumpAndSettle();

        final navContext = tester.element(find.text('Số dư khả dụng'));
        Navigator.of(navContext).pushNamed(AppRoutes.wallets);
        await tester.pumpAndSettle();

        expect(find.text('Ví & Thẻ'), findsOneWidget);
        expect(find.text('Tổng tài sản các ví'), findsOneWidget);
        expect(find.byType(GoldenWaveCard), findsNothing);
        expect(find.byType(IvoryPanel), findsNothing);
        // P3-FINAL-02: total sits unboxed on the Aurora Aqua canvas.
        expect(
          tester
              .widgetList<BbCanvasShell>(find.byType(BbCanvasShell))
              .any((w) => w.recipe == BbPageRecipe.wallet),
          isTrue,
        );
        expect(
          find.ancestor(
            of: find.text('Tổng tài sản các ví'),
            matching: find.byType(LuminousSignatureCard),
          ),
          findsNothing,
        );
        // 3 wallets wrap around: center + both neighbors are visible.
        expect(
          find.descendant(
            of: find.byType(WalletCardStack),
            matching: find.byType(FinancialCardSurface),
          ),
          findsNWidgets(3),
        );
        expect(find.byType(BackdropFilter), findsNothing);
        expect(tester.takeException(), isNull);
      }

      await tester.binding.setSurfaceSize(null);
      expect(tester.takeException(), isNull);
    },
  );
}
