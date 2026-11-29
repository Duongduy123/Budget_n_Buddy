import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:budget_buddy/core/services/api_client.dart';
import 'package:budget_buddy/core/utils/image_picker_helper.dart';
import 'package:budget_buddy/features/ai_buddy/data/models/buddy_chat_message.dart';
import 'package:budget_buddy/features/ai_buddy/domain/repos/buddy_repo.dart';
import 'package:budget_buddy/features/ai_buddy/presentation/controllers/buddy_controller.dart';
import 'package:budget_buddy/features/ai_buddy/presentation/widgets/buddy_action_card.dart';
import 'package:budget_buddy/features/auth/presentation/controllers/auth_controller.dart';
import 'package:budget_buddy/domain/repos/auth_repo.dart';
import 'package:budget_buddy/domain/entities/user.dart';

class PlanAuth extends AuthRepo {
  @override
  Future<User?> getCurrentUser() async => User(
    id: 1,
    name: 'A',
    email: 'a@test.invalid',
    createdAt: DateTime(2026),
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class PlanApi extends ApiClient {
  @override
  Future<dynamic> get(String url, {Map<String, String>? queryParams}) async => {
    'plan': {'id': 1, 'version': 3, 'totalBudget': 500},
    'items': [
      {'activityTitle': 'Old', 'timeSlot': '12:00', 'estimatedAmount': 100},
    ],
  };
}

class PlanRepo implements BuddyRepo {
  final writes = <Map<String, dynamic>>[];
  bool loseResponse = false;
  @override
  Future<Map<String, dynamic>> executeAction({
    required int userId,
    required String actionType,
    required Map<String, dynamic> payload,
  }) async {
    writes.add(Map<String, dynamic>.from(payload));
    if (loseResponse && writes.length == 1) throw StateError('response lost');
    return {'success': true};
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  for (final choice in ['APPEND', 'REPLACE']) {
    testWidgets(
      'existing plan asks consent for $choice; retry retains request',
      (tester) async {
        final auth = AuthController(PlanAuth());
        await auth.checkAuth();
        final repo = PlanRepo()..loseResponse = true;
        final ctrl = BuddyController(repo: repo, getUserId: () => 1);
        final action = BuddyActionData(
          actionType: 'SAVE_PLAN',
          description: 'Save',
          payload: {
            'idempotencyKey': 'untrusted-model-key',
            'mode': 'REPLACE',
            'planDate': '2026-11-29',
            'title': 'Day',
            'totalBudget': 500,
            'items': [
              {
                'activityTitle': 'New',
                'timeSlot': '15:00',
                'estimatedAmount': 150,
                'categoryId': 1,
              },
            ],
          },
        );
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: auth),
              ChangeNotifierProvider.value(value: ctrl),
              Provider<ApiClient>.value(value: PlanApi()),
            ],
            child: MaterialApp(
              home: Scaffold(body: BuddyActionCard(action: action)),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Xem và lưu kế hoạch'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(repo.writes, isEmpty);
        expect(find.text('Bạn đã có kế hoạch ngày 2026-11-29'), findsOneWidget);
        await tester.tap(
          find.text(
            choice == 'APPEND' ? 'Thêm hoạt động' : 'Thay thế kế hoạch',
          ),
        );
        await tester.pumpAndSettle();
        expect(repo.writes.single['mode'], choice);
        expect(repo.writes.single['expectedVersion'], 3);
        expect(
          repo.writes.single['idempotencyKey'],
          isNot('untrusted-model-key'),
        );
        final prefs = await SharedPreferences.getInstance();
        expect(
          prefs.getString('pending-plan-1-${action.payload['idempotencyKey']}'),
          jsonEncode({'state': 'PENDING', 'payload': action.payload}),
        );
        await tester.tap(find.text('Xem và lưu kế hoạch'));
        await tester.pumpAndSettle();
        expect(repo.writes.length, 2);
        expect(repo.writes[0], repo.writes[1]);
        final stored = jsonDecode(
          prefs.getString(
            'pending-plan-1-${action.payload['idempotencyKey']}',
          )!,
        ) as Map;
        expect(stored['state'], 'SUCCEEDED');
        // Simulate stale chat cache after process restart: completion comes from journal.
        final recovered = BuddyActionData.fromJson(
          action.toJson()..['isExecuted'] = false,
        );
        final restarted = BuddyController(repo: repo, getUserId: () => 1);
        expect(await restarted.executeAction(recovered), isTrue);
        expect(recovered.isExecuted, isTrue);
        expect(repo.writes.length, 2);
        restarted.dispose();
        ctrl.dispose();
      },
    );
  }
  test(
    'invalid action money is rejected before POST and journal creation',
    () async {
      final repo = PlanRepo();
      final ctrl = BuddyController(repo: repo, getUserId: () => 1);
      for (final value in [40000.9, '40000', -1, 9007199254740992]) {
        final action = BuddyActionData(
          actionType: 'CREATE_TRANSACTION',
          description: 'Expense',
          payload: {'amount': value},
        );
        expect(await ctrl.executeAction(action), isFalse);
      }
      expect(repo.writes, isEmpty);
      expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
      ctrl.dispose();
    },
  );
  test(
    'picker uses bytes rather than filename for supported image formats',
    () {
      expect(
        ImagePickerHelper.detectMime(Uint8List.fromList([255, 216, 255])),
        'image/jpeg',
      );
      expect(
        ImagePickerHelper.detectMime(
          Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]),
        ),
        'image/png',
      );
      expect(
        ImagePickerHelper.detectMime(Uint8List.fromList([82, 73, 70, 70])),
        'application/octet-stream',
      );
    },
  );
}
