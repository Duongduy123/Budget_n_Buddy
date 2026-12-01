// FDI-02 / T01 slice S3: Buddy account isolation (FDI-006).
// Held repo replies stand in for slow AI answers; SharedPreferences is mocked.
import 'dart:async';
import 'dart:convert';

import 'package:budget_buddy/core/services/api_client.dart';
import 'package:budget_buddy/features/ai_buddy/data/models/buddy_chat_message.dart';
import 'package:budget_buddy/features/ai_buddy/data/repos/api_buddy_repo.dart';
import 'package:http/testing.dart' as http_testing;
import 'package:budget_buddy/features/ai_buddy/domain/repos/buddy_repo.dart';
import 'package:budget_buddy/features/ai_buddy/presentation/controllers/buddy_controller.dart';
import 'package:budget_buddy/features/ai_buddy/presentation/widgets/buddy_action_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/controlled_prefs_store.dart';

class _Sent {
  final int userId;
  final String message;
  final List<String> history;
  final Completer<BuddyChatMessage> reply = Completer();
  _Sent(this.userId, this.message, this.history);
}

class _HeldBuddyRepo implements BuddyRepo {
  final sent = <_Sent>[];
  final actions = <int>[];
  Completer<Map<String, dynamic>>? holdAction;
  Object? actionThrows; // e.g. a timeout: outcome unknown

  @override
  Future<BuddyChatMessage> sendMessage({
    required int userId,
    required String message,
    required String currentStep,
    int? dailyBudget,
    String? selectedPlan,
    String? selectedSubOption,
    required List<BuddyChatMessage> history,
    String? imageBase64,
    String? replyToText,
  }) {
    final s = _Sent(userId, message, history.map((m) => m.text).toList());
    sent.add(s);
    return s.reply.future;
  }

  @override
  Future<BuddyChatMessage> recommendActivities({
    required int userId,
    required int budget,
    required int groupSize,
    required String setting,
    String? preferences,
  }) => throw UnimplementedError();

  @override
  Future<Map<String, dynamic>> executeAction({
    required int userId,
    required String actionType,
    required Map<String, dynamic> payload,
  }) {
    actions.add(userId);
    if (actionThrows != null) return Future.error(actionThrows!);
    return holdAction?.future ??
        Future.value({'success': true, 'message': 'done'});
  }
}

BuddyChatMessage _reply(String text) =>
    BuddyChatMessage(sender: 'buddy', text: text, timestamp: DateTime.now());

Future<void> _tick() => Future<void>.delayed(const Duration(milliseconds: 5));

Future<Map<String, dynamic>?> _stored(int user) async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString('buddy_session_user_$user');
  return raw == null ? null : jsonDecode(raw) as Map<String, dynamic>;
}

List<String> _texts(Map<String, dynamic>? stored) => [
  for (final m in (stored?['messages'] as List? ?? const []))
    (m as Map)['text'].toString(),
];

void main() {
  late _HeldBuddyRepo repo;
  int? actor;
  late BuddyController ctrl;

  Future<void> until(bool Function() cond) async {
    for (var i = 0; i < 400 && !cond(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(cond(), isTrue, reason: 'condition not reached');
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    repo = _HeldBuddyRepo();
    actor = 1;
    ctrl = BuddyController(repo: repo, getUserId: () => actor);
  });

  group('FINAL P1: unsupported actions never execute', () {
    test('SET_BUDGET / TRANSFER_WALLET / SAVE_PLAN / CREATE_TRANSACTION / unknown: no request, no submitted marker', () async {
      await ctrl.initSession();
      for (final t in [
        'SET_BUDGET',
        'TRANSFER_WALLET',
        'SAVE_PLAN',
        'CREATE_TRANSACTION',
        'something_else',
        '',
      ]) {
        final a = BuddyActionData(
          actionType: t,
          description: 'd',
          payload: const {},
        );
        expect(await ctrl.executeAction(a), isFalse, reason: t);
        expect(a.isSubmitted, isFalse, reason: t);
        expect(a.isExecuted, isFalse, reason: t);
      }
      expect(repo.actions, isEmpty);
    });

    test(
      'the repository refuses unsupported types before any request',
      () async {
        var requests = 0;
        final api = ApiBuddyRepo(
          client: ApiClient(
            client: http_testing.MockClient((r) async {
              requests++;
              throw StateError('must not be called');
            }),
          ),
        );
        for (final t in [
          'SET_BUDGET',
          'TRANSFER_WALLET',
          'SAVE_PLAN',
          'CREATE_TRANSACTION',
          'x',
        ]) {
          await expectLater(
            api.executeAction(userId: 1, actionType: t, payload: const {}),
            throwsA(isA<UnsupportedError>()),
            reason: t,
          );
        }
        expect(requests, 0);
      },
    );

    testWidgets('an unsupported proposal shows no confirm button', (
      tester,
    ) async {
      final a = BuddyActionData(
        actionType: 'TRANSFER_WALLET',
        description: 'Chuyển tiền',
        payload: const {},
      );
      await tester.pumpWidget(
        MaterialApp(
          home: ChangeNotifierProvider<BuddyController>.value(
            value: ctrl,
            child: Scaffold(body: BuddyActionCard(action: a)),
          ),
        ),
      );
      expect(find.text('Xác nhận thực hiện'), findsNothing);
      expect(
        find.byKey(const ValueKey('buddy_action_unavailable')),
        findsOneWidget,
      );
    });
  });

  group('deferred completions (B1)', () {
    test(
      'A reply arriving after B login is not added to B and not saved under B',
      () async {
        await ctrl.initSession();
        final sending = ctrl.sendUserMessage('A secret question');
        await _tick();
        expect(repo.sent.single.userId, 1);

        actor = 2; // logout + B login
        ctrl.onAccountChanged(2);
        expect(ctrl.messages, isEmpty); // memory reset immediately
        expect(ctrl.isThinking, isFalse);

        repo.sent.single.reply.complete(_reply('A private answer'));
        await sending;
        await _tick();

        expect(
          ctrl.messages.map((m) => m.text),
          isNot(contains('A private answer')),
        );
        expect(ctrl.messages, isEmpty);
        expect(_texts(await _stored(2)), isEmpty); // nothing written under B
        expect(await _stored(2), isNull);
        // A's conversation (without the dropped reply) is kept under A's key.
        expect(_texts(await _stored(1)), contains('A secret question'));
        expect(_texts(await _stored(1)), isNot(contains('A private answer')));
      },
    );

    test(
      'A failure arriving after B login does not add an error to B',
      () async {
        await ctrl.initSession();
        final sending = ctrl.sendUserMessage('hello');
        await _tick();
        ctrl.onAccountChanged(2);
        repo.sent.single.reply.completeError(Exception('down'));
        await sending;
        expect(ctrl.messages, isEmpty);
        expect(ctrl.isThinking, isFalse);
      },
    );

    test(
      'B can chat while A\'s request is pending; history sent is B\'s only',
      () async {
        await ctrl.initSession();
        final aSend = ctrl.sendUserMessage('A message');
        await _tick();
        actor = 2;
        ctrl.onAccountChanged(2);
        await ctrl.initSession();
        final bSend = ctrl.sendUserMessage('B message');
        await _tick();
        final b = repo.sent.last;
        expect(b.userId, 2);
        expect(b.history, isNot(contains('A message')));
        repo.sent.first.reply.complete(_reply('A answer'));
        b.reply.complete(_reply('B answer'));
        await Future.wait([aSend, bSend]);
        final texts = ctrl.messages.map((m) => m.text).toList();
        expect(texts, contains('B answer'));
        expect(texts, isNot(contains('A answer')));
        expect(texts, isNot(contains('A message')));
      },
    );

    test(
      'a late A executeAction result is not recorded in B\'s chat',
      () async {
        await ctrl.initSession();
        repo.holdAction = Completer();
        final done = ctrl.executeAction(
          BuddyActionData(
            actionType: 'CREATE_EVENT_BUDGET',
            description: 'd',
            payload: const {
              'name': 'n',
              'totalLimit': 1000,
              'startDate': '2026-12-20',
              'endDate': '2026-12-21',
            },
          ),
        );
        await _tick();
        ctrl.onAccountChanged(2);
        repo.holdAction!.complete({'success': true, 'message': 'A did it'});
        expect(await done, isTrue); // reported to the caller
        expect(repo.actions.single, 1); // executed as A
        expect(ctrl.messages, isEmpty);
      },
    );
  });

  group('restoration (B2)', () {
    test(
      'B opens chat and gets B\'s own saved history, not skipped, not A\'s',
      () async {
        final today = DateTime.now().toIso8601String().substring(0, 10);
        SharedPreferences.setMockInitialValues({
          'buddy_session_user_2': jsonEncode({
            'ownerId': 2,
            'sessionDate': today,
            'currentStep': 'ASK_PLAN',
            'messages': [_reply('B saved greeting').toJson()],
          }),
        });
        await ctrl.initSession(); // A
        final send = ctrl.sendUserMessage('A text');
        await _tick();
        repo.sent.single.reply.complete(_reply('A reply'));
        await send;

        actor = 2;
        ctrl.onAccountChanged(2);
        await ctrl.initSession(); // skipped by the old _isInitialized flag
        expect(ctrl.messages.map((m) => m.text), ['B saved greeting']);
        expect(ctrl.currentStep, 'ASK_PLAN');
      },
    );

    test('A\'s history is restored when A returns', () async {
      await ctrl.initSession();
      final send = ctrl.sendUserMessage('A first');
      await _tick();
      repo.sent.single.reply.complete(_reply('A answer'));
      await send;
      actor = 2;
      ctrl.onAccountChanged(2);
      await ctrl.initSession();
      actor = 1;
      ctrl.onAccountChanged(1);
      await ctrl.initSession();
      final texts = ctrl.messages.map((m) => m.text);
      expect(texts, containsAll(['A first', 'A answer']));
    });

    test('legacy history without an owner stamp is never imported', () async {
      final today = DateTime.now().toIso8601String().substring(0, 10);
      SharedPreferences.setMockInitialValues({
        // Written by the old fallback-to-user-1 code: owner unknown.
        'buddy_session_user_1': jsonEncode({
          'sessionDate': today,
          'currentStep': 'ASK_PLAN',
          'messages': [_reply('ambiguous legacy history').toJson()],
        }),
      });
      await ctrl.initSession(); // actor 1 signs in
      final texts = ctrl.messages.map((m) => m.text).join('|');
      expect(texts, isNot(contains('ambiguous legacy history')));
      expect(ctrl.messages, isNotEmpty); // fresh greeting instead
    });

    test('a slow disk load for A cannot fill B\'s memory', () async {
      // A had history on disk; A's initSession is in flight when B takes over.
      final today = DateTime.now().toIso8601String().substring(0, 10);
      SharedPreferences.setMockInitialValues({
        'buddy_session_user_1': jsonEncode({
          'ownerId': 1,
          'sessionDate': today,
          'currentStep': 'ASK_PLAN',
          'messages': [_reply('A disk history').toJson()],
        }),
      });
      final aInit = ctrl.initSession(); // awaits prefs
      actor = 2;
      ctrl.onAccountChanged(2);
      await aInit;
      await _tick();
      expect(
        ctrl.messages.map((m) => m.text),
        isNot(contains('A disk history')),
      );
      expect(ctrl.ownerId, 2);
    });
  });

  group('null actor (B3)', () {
    test(
      'no load, send, save or action without an authenticated actor',
      () async {
        actor = null;
        await ctrl.initSession();
        await ctrl.sendUserMessage('hello');
        expect(
          await ctrl.executeAction(
            BuddyActionData(
              actionType: 'X',
              description: 'd',
              payload: const {},
            ),
          ),
          isFalse,
        );
        await ctrl.resetSession();
        expect(repo.sent, isEmpty);
        expect(repo.actions, isEmpty);
        expect(ctrl.messages, isEmpty);
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getKeys(), isEmpty); // nothing under key 1 or 0 either
      },
    );

    test(
      'logout (actor -> null) saves A, clears memory and stops pending work',
      () async {
        await ctrl.initSession();
        final send = ctrl.sendUserMessage('before logout');
        await _tick();
        actor = null;
        ctrl.onAccountChanged(null);
        repo.sent.single.reply.complete(_reply('late'));
        await send;
        expect(ctrl.messages, isEmpty);
        expect(ctrl.ownerId, isNull);
        expect(ctrl.isThinking, isFalse);
        expect(_texts(await _stored(1)), contains('before logout'));
        final prefs = await SharedPreferences.getInstance();
        expect(
          prefs.getKeys().where((k) => k.endsWith('_0') || k.endsWith('_null')),
          isEmpty,
        );
      },
    );
  });

  group('lifecycle', () {
    test('the progress timer of A never posts a notice into B', () async {
      await ctrl.initSession();
      ctrl.sendUserMessage('slow'); // timer armed
      await _tick();
      ctrl.onAccountChanged(2);
      // Timer was cancelled by the account change; nothing can appear later.
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(ctrl.messages, isEmpty);
    });

    test(
      'actor that changes without an explicit notification is detected',
      () async {
        await ctrl.initSession();
        final send = ctrl.sendUserMessage('as A');
        await _tick();
        actor = 2; // wiring forgot to notify
        final bSend = ctrl.sendUserMessage('as B'); // self-healing owner sync
        await _tick();
        expect(repo.sent.last.userId, 2);
        expect(repo.sent.last.history, isNot(contains('as A')));
        repo.sent.first.reply.complete(_reply('A late'));
        repo.sent.last.reply.complete(_reply('B answer'));
        await Future.wait([send, bSend]);
        final texts = ctrl.messages.map((m) => m.text);
        expect(texts, isNot(contains('A late')));
        expect(texts, contains('B answer'));
      },
    );

    test('same actor re-notification is a no-op', () async {
      await ctrl.initSession();
      final before = ctrl.messages.length;
      ctrl.onAccountChanged(1);
      expect(ctrl.messages.length, before);
      expect(ctrl.ownerId, 1);
    });
  });

  // ---------------------------------------------------------------------------
  // FDI-02 / T01.1 regressions (R3 submitted-action state, R5 ordered storage)
  // ---------------------------------------------------------------------------
  const keyA = 'buddy_session_user_1';

  BuddyActionData proposal() => BuddyActionData(
    actionType: 'CREATE_EVENT_BUDGET',
    description: 'Tạo ngân sách sự kiện thử',
    // A complete, valid typed Event-budget proposal (no server defaults).
    payload: const {
      'name': 'Thử',
      'totalLimit': 50000,
      'startDate': '2026-12-20',
      'endDate': '2026-12-21',
    },
  );

  /// A signs in, receives a proposal, and the proposal is in A's chat.
  Future<BuddyActionData> receiveProposal() async {
    await ctrl.initSession();
    final send = ctrl.sendUserMessage('plan');
    await _tick();
    repo.sent.last.reply.complete(
      BuddyChatMessage(
        sender: 'buddy',
        text: 'proposal',
        timestamp: DateTime.now(),
        action: proposal(),
      ),
    );
    await send;
    return ctrl.messages.lastWhere((m) => m.action != null).action!;
  }

  BuddyActionData restoredAction() =>
      ctrl.messages.lastWhere((m) => m.action != null).action!;

  Future<void> goToBAndBackToA() async {
    actor = 2;
    ctrl.onAccountChanged(2);
    await ctrl.initSession();
    actor = 1;
    ctrl.onAccountChanged(1);
    await ctrl.initSession();
  }

  group('R3: a submitted action is never offered as a fresh proposal', () {
    late ControlledPrefsStore store;
    setUp(() => store = ControlledPrefsStore.install());

    test('A submits, B logs in, A\'s action succeeds late, A returns: no second submission', () async {
      final action = await receiveProposal();
      repo.holdAction = Completer();
      final exec = ctrl.executeAction(action);
      await _tick();
      expect(repo.actions, [1]); // dispatched once, as A

      actor = 2;
      ctrl.onAccountChanged(2); // A leaves; its snapshot carries the marker
      repo.holdAction!.complete({'success': true, 'message': 'created'});
      expect(await exec, isTrue);

      await goToBAndBackToA();
      final restored = restoredAction();
      expect(restored.isExecuted, isTrue); // known success recorded under A
      expect(restored.isSubmitted, isTrue);
      expect(await ctrl.executeAction(restored), isFalse);
      expect(repo.actions, [1]); // exactly one submission
      expect(
        ctrl.messages.map((m) => m.text).join('|'),
        contains('Đã thực hiện thành công'),
      );
    });

    test(
      'A returns before the answer: the restored action is non-executable',
      () async {
        final action = await receiveProposal();
        repo.holdAction = Completer();
        final exec = ctrl.executeAction(action);
        await _tick();
        await goToBAndBackToA(); // outcome still unknown
        final restored = restoredAction();
        expect(restored.isUnresolved, isTrue);
        expect(await ctrl.executeAction(restored), isFalse);
        expect(repo.actions, [1]);

        repo.holdAction!.complete({'success': true, 'message': 'late'});
        expect(await exec, isTrue); // the original request completes
        await _tick();
        // Reload A's history: the late success was recorded under A.
        actor = 2;
        ctrl.onAccountChanged(2);
        actor = 1;
        ctrl.onAccountChanged(1);
        await ctrl.initSession();
        expect(restoredAction().isExecuted, isTrue);
        expect(await ctrl.executeAction(restoredAction()), isFalse);
        expect(repo.actions, [1]);
      },
    );

    test('an unknown outcome (timeout) is never inferred as failure', () async {
      final action = await receiveProposal();
      repo.actionThrows = TimeoutException('slow');
      expect(await ctrl.executeAction(action), isFalse);
      expect(action.isSubmitted, isTrue);
      expect(action.isExecuted, isFalse);
      expect(await ctrl.executeAction(action), isFalse); // no resubmission
      expect(repo.actions, [1]);

      await goToBAndBackToA();
      expect(restoredAction().isUnresolved, isTrue);
      expect(await ctrl.executeAction(restoredAction()), isFalse);
      expect(repo.actions, [1]);
    });

    test('a non-success answer is also left unresolved, not retried', () async {
      final action = await receiveProposal();
      repo.holdAction = Completer()..complete({'success': false});
      expect(await ctrl.executeAction(action), isFalse);
      expect(action.isUnresolved, isTrue);
      expect(await ctrl.executeAction(action), isFalse);
      expect(repo.actions, [1]);
    });

    test('duplicate confirmation while in flight dispatches once', () async {
      final action = await receiveProposal();
      repo.holdAction = Completer();
      final first = ctrl.executeAction(action);
      await _tick();
      expect(await ctrl.executeAction(action), isFalse);
      expect(repo.actions, [1]);
      repo.holdAction!.complete({'success': true, 'message': 'ok'});
      expect(await first, isTrue);
      expect(repo.actions, [1]);
    });

    test(
      'if the submitted marker cannot be persisted nothing is dispatched',
      () async {
        final action = await receiveProposal();
        await _tick();
        store.failWrites = true;
        expect(await ctrl.executeAction(action), isFalse);
        expect(repo.actions, isEmpty);
        expect(action.isSubmitted, isFalse); // still a fresh proposal
        expect(action.isExecuted, isFalse);

        store.failWrites =
            false; // storage recovers: the user may confirm again
        expect(await ctrl.executeAction(action), isTrue);
        expect(repo.actions, [1]);
      },
    );

    test('A leaves while the marker is being persisted: not dispatched, marker rolled back', () async {
      final action = await receiveProposal();
      await _tick();
      store.holdWhere = (k) => k == keyA;
      final exec = ctrl.executeAction(action);
      await until(() => store.callsFor(keyA).isNotEmpty);

      actor = 2;
      ctrl.onAccountChanged(
        2,
      ); // departure snapshot queued behind the held write
      store.releaseAll();
      expect(await exec, isFalse);
      expect(repo.actions, isEmpty); // never sent under B's credentials
      final saved = jsonDecode(
        (await store.stored(keyA))! as String,
      ) as Map<String, dynamic>;
      final storedAction =
          ((saved['messages'] as List).cast<Map<String, dynamic>>().lastWhere(
                (m) => m['action'] != null,
              ))['action']
              as Map<String, dynamic>;
      expect(storedAction['isSubmitted'], isFalse);
      expect(storedAction['isExecuted'], isFalse);
    });

    testWidgets(
      'the restored card shows no confirm button for a submitted action',
      (tester) async {
        final submitted = proposal()..isSubmitted = true;
        Widget host(BuddyActionData a) =>
            ChangeNotifierProvider<BuddyController>.value(
              value: ctrl,
              child: MaterialApp(
                home: Scaffold(body: BuddyActionCard(action: a)),
              ),
            );
        await tester.pumpWidget(host(submitted));
        expect(find.text('Xác nhận thực hiện'), findsNothing);
        expect(
          find.text('Đã gửi yêu cầu, chưa xác nhận kết quả'),
          findsOneWidget,
        );

        await tester.pumpWidget(
          host(proposal()),
        ); // a fresh proposal still works
        expect(find.text('Xác nhận thực hiện'), findsOneWidget);
      },
    );
  });

  group('R5: ordered persistence per account key', () {
    late ControlledPrefsStore store;
    setUp(() => store = ControlledPrefsStore.install());

    Future<void> send(String text, String reply) async {
      final s = ctrl.sendUserMessage(text);
      await _tick();
      repo.sent.last.reply.complete(_reply(reply));
      await s;
    }

    Future<List<String>> storedTexts() async {
      final raw = await store.stored(keyA);
      return raw == null
          ? []
          : _texts(jsonDecode(raw as String) as Map<String, dynamic>);
    }

    test('save/save: an older snapshot cannot overwrite a newer one', () async {
      await ctrl.initSession();
      await _tick();
      store.holdWhere = (k) => k == keyA;
      await send('one', 'r1'); // snapshot S1 starts and is held at the store
      await until(() => store.callsFor(keyA).length == 2);
      await send('two', 'r2'); // snapshot S2 issued while S1 is still pending
      await Future<void>.delayed(const Duration(milliseconds: 40));
      // S2 has not been handed to the store: it waits behind S1.
      expect(store.callsFor(keyA).length, 2);

      store.releaseAll();
      await until(() => store.callsFor(keyA).length == 3);
      await _tick();
      final texts = await storedTexts();
      expect(texts, containsAll(['one', 'r1', 'two', 'r2'])); // the newest wins
      expect(store.callsFor(keyA).every((c) => c.kind == 'set'), isTrue);
    });

    test(
      'save then reset: the reset snapshot replaces the old history',
      () async {
        await ctrl.initSession();
        await _tick();
        store.holdWhere = (k) => k == keyA;
        await send('old message', 'old reply'); // older save held
        await until(() => store.callsFor(keyA).length == 2);
        final reset = ctrl.resetSession(); // newer snapshot queued behind it
        store.releaseAll();
        await reset;
        final texts = await storedTexts();
        expect(texts.length, 1); // only the fresh greeting survives
        expect(texts.join(), isNot(contains('old message')));
        expect(store.callsFor(keyA).where((c) => c.kind == 'remove'), isEmpty);
      },
    );

    test('reset then save: the later save is kept', () async {
      await ctrl.initSession();
      await ctrl.resetSession();
      await send('after reset', 'reply');
      await _tick();
      expect(await storedTexts(), containsAll(['after reset', 'reply']));
    });

    test(
      'expiry cleanup cannot erase a newer same-owner save (remove/save race)',
      () async {
        final yesterday = jsonEncode({
          'ownerId': 1,
          'sessionDate': '2000-01-01',
          'currentStep': 'ASK_PLAN',
          'messages': [_reply('expired').toJson()],
        });
        store = ControlledPrefsStore.install({keyA: yesterday});
        final init = ctrl.initSession(); // reads the expired entry
        await ctrl.resetSession(); // a newer snapshot is issued meanwhile
        await init;
        await _tick();
        expect(store.callsFor(keyA).where((c) => c.kind == 'remove'), isEmpty);
        final raw = jsonDecode(
          (await store.stored(keyA))! as String,
        ) as Map<String, dynamic>;
        expect(
          raw['sessionDate'],
          DateTime.now().toIso8601String().substring(0, 10),
        );
        expect(_texts(raw).join(), isNot(contains('expired')));
      },
    );

    test('a removal runs before a later save, and the save is kept', () async {
      final yesterday = jsonEncode({
        'ownerId': 1,
        'sessionDate': '2000-01-01',
        'messages': [_reply('expired').toJson()],
      });
      store = ControlledPrefsStore.install({keyA: yesterday});
      store.holdWhere = (k) => k == keyA;
      final init = ctrl.initSession();
      await until(() => store.callsFor(keyA).any((c) => c.kind == 'remove'));
      final sending = send(
        'new',
        'new reply',
      ); // save issued behind the removal
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(store.callsFor(keyA).where((c) => c.kind == 'set'), isEmpty);
      store.releaseAll();
      await Future.wait([init, sending]);
      await until(() => store.callsFor(keyA).any((c) => c.kind == 'set'));
      await _tick();
      expect(await storedTexts(), containsAll(['new', 'new reply']));
      final kinds = store.callsFor(keyA).map((c) => c.kind).toList();
      expect(kinds.indexOf('remove'), lessThan(kinds.indexOf('set')));
    });

    test('account isolation and legacy rejection are preserved', () async {
      store = ControlledPrefsStore.install({
        'buddy_session_user_1': jsonEncode({
          'sessionDate': DateTime.now().toIso8601String().substring(0, 10),
          'messages': [_reply('ownerless legacy').toJson()],
        }),
      });
      await ctrl.initSession();
      expect(
        ctrl.messages.map((m) => m.text).join(),
        isNot(contains('ownerless')),
      );
      await send('mine', 'r');
      actor = 2;
      ctrl.onAccountChanged(2);
      await ctrl.initSession();
      await _tick();
      expect(ctrl.messages.map((m) => m.text).join(), isNot(contains('mine')));
      expect(await store.stored('buddy_session_user_2'), isNotNull);
    });
  });
}
