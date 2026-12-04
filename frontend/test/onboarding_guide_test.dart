import 'package:budget_buddy/features/onboarding/onboarding_guide.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('the pending flag is per account and cleared when done', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await OnboardingStore.isPending(7), isFalse);
    await OnboardingStore.markPending(7);
    expect(await OnboardingStore.isPending(7), isTrue);
    expect(await OnboardingStore.isPending(8), isFalse);
    await OnboardingStore.markDone(7);
    expect(await OnboardingStore.isPending(7), isFalse);
  });

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(onPressed: () => OnboardingGuide.show(context), child: const Text('open')),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('walks through the five steps and closes on the last one', (tester) async {
    await open(tester);
    expect(find.byKey(const ValueKey('onboarding_guide')), findsOneWidget);
    expect(find.text('Tạo ví của bạn'), findsOneWidget);
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byKey(const ValueKey('onboarding_next')));
      await tester.pumpAndSettle();
    }
    expect(find.text('Hỏi Buddy bất cứ lúc nào'), findsOneWidget);
    expect(find.text('Bắt đầu'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('onboarding_next')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('onboarding_guide')), findsNothing);
  });

  testWidgets('skip closes the guide immediately', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('onboarding_skip')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('onboarding_guide')), findsNothing);
  });
}
