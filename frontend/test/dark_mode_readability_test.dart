import 'package:budget_buddy/core/design/design_tokens.dart';
import 'package:budget_buddy/core/widgets/luminous_surfaces.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Live smoke (P3-INT-01): the shared top-bar wordmark was dark green on the
/// dark canvas (unreadable). It must follow the theme brightness; light mode is
/// unchanged.
void main() {
  Future<Color?> wordmarkColor(WidgetTester tester, ThemeMode mode) async {
    await tester.pumpWidget(
      MaterialApp(
        themeMode: mode,
        theme: ThemeData(brightness: Brightness.light),
        darkTheme: ThemeData(brightness: Brightness.dark),
        home: const Scaffold(body: BbLuminousTopBar()),
      ),
    );
    await tester.pump();
    return tester.widget<Text>(find.text('Budget&Buddy')).style?.color;
  }

  testWidgets('wordmark is light on the dark theme', (tester) async {
    expect(await wordmarkColor(tester, ThemeMode.dark), BbColors.darkInk);
  });

  testWidgets('wordmark keeps the brand colour on the light theme', (
    tester,
  ) async {
    expect(await wordmarkColor(tester, ThemeMode.light), BbColors.brand);
  });
}
