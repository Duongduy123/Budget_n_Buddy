// Test-only: the REAL Api* repositories running against a recording in-memory
// HTTP client that serves small canned documents. No network, no backend; it
// proves request COUNTS and rendering, never latency or live behaviour.
import 'dart:convert';

import 'package:budget_buddy/app.dart';
import 'package:budget_buddy/core/services/api_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart' as http_testing;
import 'package:shared_preferences/shared_preferences.dart';

import 'mock_auth_repo.dart';
import 'test_session.dart';

class RecordingApi {
  final Map<String, int> counts = {};

  /// No budget at all: `/budgets` is empty and `/budgets/month` answers 204.
  final bool noBudget;
  RecordingApi({this.noBudget = false});

  void reset() => counts.clear();
  int of(String key) => counts[key] ?? 0;

  static Map<String, dynamic> budget() {
    final now = DateTime.now();
    return {
      'id': 41,
      'userId': 1,
      'year': now.year,
      'month': now.month,
      'totalLimit': 5000000,
      'categoryLimits': [
        {'categoryId': 1, 'limitAmount': 1000000},
      ],
    };
  }

  http.Response handle(http.Request r) {
    final path = r.url.path.replaceFirst(RegExp(r'^.*?/api'), '');
    counts.update('${r.method} $path', (v) => v + 1, ifAbsent: () => 1);
    Object body;
    if (r.method != 'GET') {
      body = {};
    } else if (path == '/budgets') {
      body = noBudget ? [] : [budget()];
    } else if (path == '/budgets/month') {
      if (noBudget) return http.Response('', 204);
      body = budget();
    } else if (path == '/transactions/summary') {
      body = {
        'totalSpending': 1200000,
        'categorySpending': {'1': 700000},
      };
    } else if (path == '/transactions/analytics') {
      body = {'monthlyTrend': []};
    } else if (path == '/notifications/unread-count') {
      body = {'unreadCount': 0};
    } else {
      body = [];
    }
    return http.Response(
      jsonEncode(body),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }

  String dump() {
    final keys = counts.keys.toList()..sort();
    return keys.map((k) => '$k x${counts[k]}').join(', ');
  }
}

/// Boots the whole app on the recording API and signs the seeded fake account
/// in (auth itself is the test fake).
Future<RecordingApi> bootRecordingApp(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double textScale = 1.0,
  bool dark = false,
  bool noBudget = false,
}) async {
  SharedPreferences.setMockInitialValues({
    if (dark) 'bb_theme_mode': 'dark',
  });
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });
  final rec = RecordingApi(noBudget: noBudget);
  await tester.pumpWidget(
    BudgetBuddyApp(
      authRepo: MockAuthRepo(),
      apiClient: ApiClient(
        client: http_testing.MockClient((r) async => rec.handle(r)),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 1100));
  await signInSeededUser(tester);
  await tester.pumpAndSettle();
  return rec;
}
