import 'package:budget_buddy/features/wallets/presentation/pages/wallets_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/recording_api.dart';

void main() {
  testWidgets('tapping the home balance card opens the wallets page', (tester) async {
    await bootRecordingApp(tester, noBudget: true);
    final card = find.byKey(const ValueKey('home_balance_card'));
    expect(card, findsOneWidget);
    expect(find.byType(WalletsPage), findsNothing);
    // Tap the card body (top-left area), not one of its inner buttons.
    await tester.tapAt(tester.getTopLeft(card) + const Offset(24, 60));
    await tester.pumpAndSettle();
    expect(find.byType(WalletsPage), findsOneWidget);
  });
}
