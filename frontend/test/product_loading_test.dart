import 'dart:async';

import 'package:budget_buddy/core/widgets/skeleton/skeleton.dart';
import 'package:budget_buddy/domain/entities/notification_item.dart';
import 'package:budget_buddy/domain/repos/notification_repo.dart';
import 'package:budget_buddy/features/notifications/presentation/controllers/notification_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class Inbox extends NotificationRepo {
  Completer<List<NotificationItem>> next = Completer();
  int calls = 0;
  @override
  Future<List<NotificationItem>> getNotifications(int id) {
    calls++;
    return next.future;
  }

  @override
  Future<int> getUnreadCount(int id) async =>
      throw StateError('malformed count');
  @override
  Future<void> markAsRead(int id) async {}
  @override
  Future<void> markAllAsRead(int id) async {}
  @override
  Future<void> addNotification(NotificationItem item) async {}
}

NotificationItem item(int id) => NotificationItem(
  id: id,
  title: 'Authoritative',
  message: 'Data',
  createdAt: DateTime(2026),
  isRead: false,
);
void main() {
  test('initial loading, coalescing, background refresh and account switch remain distinct', () async {
    final repo = Inbox();
    final ctrl = NotificationController(repo);
    addTearDown(ctrl.dispose);
    final first = ctrl.load(1), joined = ctrl.load(1);
    expect(repo.calls, 1);
    expect(ctrl.isInitialLoading, isTrue);
    expect(ctrl.isLoaded, isFalse);
    repo.next.complete([item(1)]);
    await Future.wait([first, joined]);
    expect(ctrl.unreadCount, 1);
    expect(ctrl.isLoaded, isTrue);
    repo.next = Completer();
    final refresh = ctrl.refresh(1);
    expect(ctrl.isRefreshing, isTrue);
    expect(ctrl.isInitialLoading, isFalse);
    expect(ctrl.notifications.single.id, 1);
    repo.next.completeError(StateError('offline'));
    await refresh;
    expect(ctrl.hasLoadError, isTrue);
    expect(ctrl.notifications.single.id, 1);
    repo.next = Completer();
    final switched = ctrl.load(2);
    expect(ctrl.notifications, isEmpty);
    expect(ctrl.isInitialLoading, isTrue);
    repo.next.complete([]);
    await switched;
    expect(ctrl.isLoaded, isTrue);
    expect(ctrl.hasLoadError, isFalse);
    expect(ctrl.notifications, isEmpty);
  });
  test('first-load error is not a successfully loaded empty inbox', () async {
    final repo = Inbox();
    final ctrl = NotificationController(repo);
    addTearDown(ctrl.dispose);
    final load = ctrl.load(1);
    repo.next.completeError(StateError('offline'));
    await load;
    expect(ctrl.isLoaded, isFalse);
    expect(ctrl.hasLoadError, isTrue);
    expect(ctrl.isInitialLoading, isFalse);
    repo.next = Completer();
    final retry = ctrl.refresh(1);
    repo.next.complete([]);
    await retry;
    expect(ctrl.isLoaded, isTrue);
    expect(ctrl.hasLoadError, isFalse);
  });
  test('late old-account loading cannot repopulate new account', () async {
    final repo = Inbox();
    final ctrl = NotificationController(repo);
    addTearDown(ctrl.dispose);
    final old = repo.next;
    final a = ctrl.load(1);
    repo.next = Completer();
    final b = ctrl.load(2);
    repo.next.complete([item(2)]);
    await b;
    old.complete([item(1)]);
    await a;
    expect(ctrl.currentUserId, 2);
    expect(ctrl.notifications.single.id, 2);
  });
  testWidgets(
    'reduced-motion skeleton has no fake amount or animation and fits narrow viewport',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              disableAnimations: true,
              textScaler: TextScaler.linear(1.5),
            ),
            child: Scaffold(body: SkeletonRows(count: 2)),
          ),
        ),
      );
      expect(find.byType(SkeletonSection), findsOneWidget);
      expect(find.byType(SkeletonBone), findsWidgets);
      expect(
        find.descendant(
          of: find.byType(SkeletonSection),
          matching: find.byType(FadeTransition),
        ),
        findsNothing,
      );
      await tester.pump(const Duration(seconds: 3));
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('refresh strip reserves the same height with loaded content', (
    tester,
  ) async {
    Widget page(bool active) => MaterialApp(
      home: Column(
        children: [
          const Text('Authoritative balance'),
          RefreshBar(active: active),
        ],
      ),
    );
    await tester.pumpWidget(page(false));
    final before = tester.getSize(find.byType(RefreshBar)).height;
    await tester.pumpWidget(page(true));
    expect(tester.getSize(find.byType(RefreshBar)).height, before);
    expect(find.text('Authoritative balance'), findsOneWidget);
  });
}
