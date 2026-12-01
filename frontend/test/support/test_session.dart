// Test-only: signs in through the REAL AuthController using the seeded fake
// account of the test MockAuthRepo (replaces the removed runtime demo button).
import 'dart:async';

import 'package:budget_buddy/features/auth/presentation/controllers/auth_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

const seededEmail = 'demo@budgetbuddy.vn';
const seededPassword = 'demo123';

/// Logs the seeded fake account in via [AuthController.login] and lets the
/// fake repository's delay and the app's post-login navigation play out.
Future<void> signInSeededUser(WidgetTester tester) async {
  final ctx = tester.element(find.byType(MaterialApp).first);
  final auth = ctx.read<AuthController>();
  unawaited(auth.login(seededEmail, seededPassword));
  await tester.pump(const Duration(milliseconds: 900));
  await tester.pump();
}
