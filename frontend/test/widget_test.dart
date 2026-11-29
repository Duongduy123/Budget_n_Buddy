import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:budget_buddy/app.dart';
import 'package:budget_buddy/data/repos/mock_auth_repo.dart';
import 'package:budget_buddy/data/repos/mock_category_repo.dart';
import 'package:budget_buddy/data/repos/mock_transaction_repo.dart';
import 'package:budget_buddy/data/repos/mock_budget_repo.dart';
import 'package:budget_buddy/core/services/ai_parser_service.dart';

void main() {
  testWidgets('App launch, login screen and demo navigation to dashboard smoke test', (WidgetTester tester) async {
    // 1. Launch the application with isolated mock repositories
    await tester.pumpWidget(BudgetBuddyApp(
      authRepo: MockAuthRepo(),
      categoryRepo: MockCategoryRepo(),
      transactionRepo: MockTransactionRepo(),
      budgetRepo: MockBudgetRepo(),
      aiParser: MockAiParserService(),
    ));
    await tester.pumpAndSettle();

    // 2. Verify LoginPage renders
    expect(find.text('Budget&Buddy'), findsWidgets);
    expect(find.text('Đăng nhập'), findsWidgets);
    expect(find.text('Dùng thử (Demo)'), findsOneWidget);

    // 3. Tap "Dùng thử (Demo)" to trigger mock auth flow
    await tester.tap(find.text('Dùng thử (Demo)'));

    // Wait for mock login delay (800ms) and navigation transition
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pumpAndSettle();

    // 4. Verify that we have navigated to Dashboard / HomeShell
    expect(find.text('Trang chủ'), findsOneWidget);
    expect(find.text('Giao dịch'), findsOneWidget);
    expect(find.text('Ngân sách'), findsWidgets);
    expect(find.text('Cá nhân'), findsOneWidget);

    // Verify Dashboard sections exist
    expect(find.byType(FloatingActionButton), findsOneWidget);
    expect(find.text('Tổng chi tiêu tháng này'), findsOneWidget);
  });

  testWidgets('Navigation to Profile and Trips prototype smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(BudgetBuddyApp(
      authRepo: MockAuthRepo(),
      categoryRepo: MockCategoryRepo(),
      transactionRepo: MockTransactionRepo(),
      budgetRepo: MockBudgetRepo(),
      aiParser: MockAiParserService(),
    ));
    await tester.pumpAndSettle();

    // Tap Demo
    await tester.tap(find.text('Dùng thử (Demo)'));
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pumpAndSettle();

    // Tap "Cá nhân" tab
    await tester.tap(find.text('Cá nhân'));
    await tester.pumpAndSettle();

    // Verify Profile page loaded with user info and Event Budget & Wallets tiles
    expect(find.text('Thông tin cá nhân'), findsOneWidget);
    expect(find.text('Ví & Tích hợp ví'), findsOneWidget);
    expect(find.text('Event Budget'), findsOneWidget);

    // Scroll and tap Event Budget tile
    await tester.ensureVisible(find.text('Event Budget'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Event Budget'));
    await tester.pumpAndSettle();

    // Verify Event Budget page loaded
    expect(find.text('Event Budget'), findsWidgets);
    expect(find.textContaining('Đà Lạt'), findsOneWidget);

    // Tap first event to open detail page
    await tester.ensureVisible(find.textContaining('Đà Lạt'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Đà Lạt'));
    await tester.pumpAndSettle();

    // Verify TripDetailPage (Event Budget detail) loaded
    expect(find.text('Ngân sách & Định mức chi tiêu nhóm'), findsOneWidget);
    expect(find.text('Thành viên'), findsOneWidget);
    expect(find.text('Chi tiêu theo sự kiện'), findsOneWidget);
  });
}
