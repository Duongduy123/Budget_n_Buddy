import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:budget_buddy/core/services/api_client.dart';
import 'package:budget_buddy/core/services/push_notification_service.dart';
import 'package:budget_buddy/data/repos/api_auth_repo.dart';
import 'package:budget_buddy/data/repos/api_notification_repo.dart';
import 'package:budget_buddy/domain/entities/notification_item.dart';
import 'package:budget_buddy/features/auth/presentation/controllers/auth_controller.dart';
import 'package:budget_buddy/features/notifications/presentation/controllers/notification_controller.dart';

/// In-memory mock HTTP client for testing Notification API endpoints.
class MockHttpClient extends http.BaseClient {
  final Future<http.Response> Function(http.Request request) handler;

  MockHttpClient(this.handler);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request.url.path == '/api/auth/csrf') {
      return http.StreamedResponse(Stream.value(
        '{"token":"test-csrf","headerName":"X-XSRF-TOKEN"}'.codeUnits), 200,
        headers: {'content-type': 'application/json'});
    }
    final bodyBytes = await request.finalize().toBytes();
    final httpRequest = http.Request(request.method, request.url)
      ..headers.addAll(request.headers);
    if (bodyBytes.isNotEmpty) {
      httpRequest.bodyBytes = bodyBytes;
    }
    final response = await handler(httpRequest);
    return http.StreamedResponse(
      Stream.value(response.bodyBytes),
      response.statusCode,
      headers: response.headers,
    );
  }
}

void main() {
  group('NotificationItem Serialization & Deserialization Tests', () {
    test('parses full backend NotificationDto JSON correctly', () {
      final json = {
        'id': 101,
        'userId': 1,
        'title': 'Cảnh báo vượt ngân sách Ăn uống',
        'message': 'Bạn đã chi 1.200.000 đ vượt quá ngân sách 1.000.000 đ',
        'notificationType': 'BUDGET_EXCEEDED',
        'budgetId': 5,
        'groupBudgetId': null,
        'tripId': null,
        'categoryId': 2,
        'observedAmount': 1200000,
        'thresholdAmount': 1000000,
        'createdAt': '2026-11-14T10:00:00Z',
        'readAt': null,
      };

      final item = NotificationItem.fromJson(json);

      expect(item.id, equals(101));
      expect(item.title, equals('Cảnh báo vượt ngân sách Ăn uống'));
      expect(item.type, equals(NotificationType.budgetAlert));
      expect(item.budgetId, equals(5));
      expect(item.categoryId, equals(2));
      expect(item.observedAmount, equals(1200000));
      expect(item.thresholdAmount, equals(1000000));
      expect(item.isRead, isFalse);
      expect(item.createdAt.isUtc, isFalse); // Converted to local
    });

    test('correctly identifies read state when readAt is present', () {
      final json = {
        'id': 102,
        'title': 'Đã đọc',
        'message': 'Nội dung',
        'createdAt': '2026-11-14T08:00:00Z',
        'readAt': '2026-11-14T09:00:00Z',
      };

      final item = NotificationItem.fromJson(json);
      expect(item.isRead, isTrue);
    });

    test('serializes to JSON correctly', () {
      final now = DateTime.now();
      final item = NotificationItem(
        id: 200,
        title: 'Nhắc nhở',
        message: 'Kiểm tra chi tiêu',
        createdAt: now,
        isRead: false,
        type: NotificationType.system,
        budgetId: 12,
        observedAmount: 500000,
      );

      final json = item.toJson();
      expect(json['id'], equals(200));
      expect(json['title'], equals('Nhắc nhở'));
      expect(json['isRead'], isFalse);
      expect(json['type'], equals('system'));
      expect(json['budgetId'], equals(12));
      expect(json['observedAmount'], equals(500000));
    });

    test('copyWith produces updated immutable copy', () {
      final original = NotificationItem(
        id: 1,
        title: 'Title',
        message: 'Msg',
        createdAt: DateTime.now(),
        isRead: false,
      );

      final updated = original.copyWith(isRead: true, title: 'Updated Title');
      expect(updated.id, equals(original.id));
      expect(updated.isRead, isTrue);
      expect(updated.title, equals('Updated Title'));
      expect(original.isRead, isFalse);
    });
  });

  group('ApiNotificationRepo Tests', () {
    test('getNotifications parses list from backend', () async {
      final mockHttp = MockHttpClient((request) async {
        expect(request.method, equals('GET'));
        expect(request.url.path, equals('/api/notifications'));

        final responseBody = jsonEncode([
          {
            'id': 1,
            'title': 'Cảnh báo 1',
            'message': 'Vượt mức',
            'notificationType': 'BUDGET_EXCEEDED',
            'createdAt': '2026-11-14T07:00:00Z',
            'readAt': null,
          },
          {
            'id': 2,
            'title': 'Cảnh báo 2',
            'message': 'Dự báo',
            'notificationType': 'FORECAST_OVERRUN',
            'createdAt': '2026-11-14T08:00:00Z',
            'readAt': '2026-11-14T08:30:00Z',
          }
        ]);

        return http.Response(responseBody, 200, headers: {'content-type': 'application/json'});
      });

      final client = ApiClient(client: mockHttp);
      final repo = ApiNotificationRepo(client: client);

      final items = await repo.getNotifications(1);
      expect(items.length, equals(2));
      // Sorted descending by createdAt (newest first: 08:00 before 07:00)
      expect(items[0].id, equals(2));
      expect(items[0].isRead, isTrue);
      expect(items[1].id, equals(1));
      expect(items[1].isRead, isFalse);
    });

    test('getUnreadCount parses integer count from backend', () async {
      final mockHttp = MockHttpClient((request) async {
        expect(request.method, equals('GET'));
        expect(request.url.path, equals('/api/notifications/unread-count'));

        final responseBody = jsonEncode({'unreadCount': 5});
        return http.Response(responseBody, 200, headers: {'content-type': 'application/json'});
      });

      final client = ApiClient(client: mockHttp);
      final repo = ApiNotificationRepo(client: client);

      final count = await repo.getUnreadCount(1);
      expect(count, equals(5));
    });

    test('markAsRead calls PATCH /api/notifications/{id}/read', () async {
      bool patchCalled = false;
      final mockHttp = MockHttpClient((request) async {
        expect(request.method, equals('PATCH'));
        expect(request.url.path, equals('/api/notifications/42/read'));
        patchCalled = true;

        final responseBody = jsonEncode({
          'id': 42,
          'title': 'Test',
          'message': 'Msg',
          'readAt': '2026-11-14T10:00:00Z',
        });
        return http.Response(responseBody, 200, headers: {'content-type': 'application/json'});
      });

      final client = ApiClient(client: mockHttp);
      final repo = ApiNotificationRepo(client: client);

      await repo.markAsRead(42);
      expect(patchCalled, isTrue);
    });

    test('markAllAsRead calls PATCH /api/notifications/read-all', () async {
      bool patchAllCalled = false;
      final mockHttp = MockHttpClient((request) async {
        expect(request.method, equals('PATCH'));
        expect(request.url.path, equals('/api/notifications/read-all'));
        patchAllCalled = true;

        final responseBody = jsonEncode({'status': 'SUCCESS'});
        return http.Response(responseBody, 200, headers: {'content-type': 'application/json'});
      });

      final client = ApiClient(client: mockHttp);
      final repo = ApiNotificationRepo(client: client);

      await repo.markAllAsRead(1);
      expect(patchAllCalled, isTrue);
    });
  });

  group('NotificationController Lifecycle & State Tests', () {
    test('load populates state and unread count', () async {
      final mockHttp = MockHttpClient((request) async {
        if (request.url.path == '/api/notifications') {
          return http.Response(
            jsonEncode([
              {
                'id': 10,
                'title': 'T1',
                'message': 'M1',
                'createdAt': '2026-11-14T01:00:00Z',
                'readAt': null,
              }
            ]),
            200,
            headers: {'content-type': 'application/json'},
          );
        } else if (request.url.path == '/api/notifications/unread-count') {
          return http.Response(
            jsonEncode({'unreadCount': 1}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not Found', 404);
      });

      final client = ApiClient(client: mockHttp);
      final repo = ApiNotificationRepo(client: client);
      final ctrl = NotificationController(repo);

      expect(ctrl.isLoading, isFalse);
      expect(ctrl.notifications.isEmpty, isTrue);
      expect(ctrl.unreadCount, equals(0));

      await ctrl.load(1);

      expect(ctrl.isLoading, isFalse);
      expect(ctrl.notifications.length, equals(1));
      expect(ctrl.notifications[0].id, equals(10));
      expect(ctrl.unreadCount, equals(1));
      expect(ctrl.currentUserId, equals(1));
    });

    test('markAsRead updates item state and recalculates unread count', () async {
      final mockHttp = MockHttpClient((request) async {
        if (request.url.path == '/api/notifications') {
          return http.Response(
            jsonEncode([
              {'id': 10, 'title': 'T1', 'message': 'M1', 'createdAt': '2026-11-14T01:00:00Z', 'readAt': null},
              {'id': 11, 'title': 'T2', 'message': 'M2', 'createdAt': '2026-11-14T01:00:00Z', 'readAt': null},
            ]),
            200,
            headers: {'content-type': 'application/json'},
          );
        } else if (request.url.path == '/api/notifications/unread-count') {
          return http.Response(jsonEncode({'unreadCount': 2}), 200, headers: {'content-type': 'application/json'});
        } else if (request.url.path == '/api/notifications/10/read') {
          return http.Response(jsonEncode({'id': 10, 'readAt': '2026-11-14T02:00:00Z'}), 200, headers: {'content-type': 'application/json'});
        }
        return http.Response('Not Found', 404);
      });

      final client = ApiClient(client: mockHttp);
      final repo = ApiNotificationRepo(client: client);
      final ctrl = NotificationController(repo);

      await ctrl.load(1);
      expect(ctrl.unreadCount, equals(2));

      await ctrl.markAsRead(10);
      expect(ctrl.notifications[0].isRead, isTrue);
      expect(ctrl.notifications[1].isRead, isFalse);
      expect(ctrl.unreadCount, equals(1));
    });

    test('markAllAsRead sets all items as read and zeroes unread count', () async {
      final mockHttp = MockHttpClient((request) async {
        if (request.url.path == '/api/notifications') {
          return http.Response(
            jsonEncode([
              {'id': 1, 'title': 'T1', 'message': 'M1', 'createdAt': '2026-11-14T01:00:00Z', 'readAt': null},
              {'id': 2, 'title': 'T2', 'message': 'M2', 'createdAt': '2026-11-14T01:00:00Z', 'readAt': null},
            ]),
            200,
            headers: {'content-type': 'application/json'},
          );
        } else if (request.url.path == '/api/notifications/unread-count') {
          return http.Response(jsonEncode({'unreadCount': 2}), 200, headers: {'content-type': 'application/json'});
        } else if (request.url.path == '/api/notifications/read-all') {
          return http.Response(jsonEncode({'status': 'SUCCESS'}), 200, headers: {'content-type': 'application/json'});
        }
        return http.Response('Not Found', 404);
      });

      final client = ApiClient(client: mockHttp);
      final repo = ApiNotificationRepo(client: client);
      final ctrl = NotificationController(repo);

      await ctrl.load(1);
      expect(ctrl.unreadCount, equals(2));

      await ctrl.markAllAsRead(1);
      expect(ctrl.notifications.every((n) => n.isRead), isTrue);
      expect(ctrl.unreadCount, equals(0));
    });

    test('addForegroundNotification prepends item and increments unread count', () async {
      final client = ApiClient(client: MockHttpClient((_) async => http.Response(jsonEncode([]), 200, headers: {'content-type': 'application/json'})));
      final repo = ApiNotificationRepo(client: client);
      final ctrl = NotificationController(repo);
      await ctrl.load(1);

      final incoming = NotificationItem(
        id: 999,
        title: 'New Foreground Notification',
        message: 'Alert incoming',
        createdAt: DateTime.now(),
        isRead: false,
      );

      ctrl.addForegroundNotification(incoming);
      expect(ctrl.notifications.length, equals(1));
      expect(ctrl.notifications[0].id, equals(999));
      expect(ctrl.unreadCount, equals(1));

      // Duplicate addition with same id should be ignored
      ctrl.addForegroundNotification(incoming);
      expect(ctrl.notifications.length, equals(1));
    });

    test('clear wipes notifications and unread count on logout', () async {
      final mockHttp = MockHttpClient((request) async {
        if (request.url.path == '/api/notifications') {
          return http.Response(
            jsonEncode([{'id': 1, 'title': 'T1', 'message': 'M1', 'createdAt': '2026-11-14T01:00:00Z', 'readAt': null}]),
            200,
            headers: {'content-type': 'application/json'},
          );
        } else if (request.url.path == '/api/notifications/unread-count') {
          return http.Response(jsonEncode({'unreadCount': 1}), 200, headers: {'content-type': 'application/json'});
        }
        return http.Response('Not Found', 404);
      });

      final client = ApiClient(client: mockHttp);
      final repo = ApiNotificationRepo(client: client);
      final ctrl = NotificationController(repo);

      await ctrl.load(1);
      expect(ctrl.notifications.isNotEmpty, isTrue);

      ctrl.clear();
      expect(ctrl.notifications.isEmpty, isTrue);
      expect(ctrl.unreadCount, equals(0));
      expect(ctrl.currentUserId, isNull);
    });
  });

  group('PushNotificationService Logic & Remote Message Parsing Tests', () {
    test('parseRemoteMessage converts FCM RemoteMessage to NotificationItem correctly', () {
      final remoteMessage = RemoteMessage(
        messageId: 'fcm-msg-123',
        data: {
          'id': '77',
          'title': 'Cảnh báo Ngân sách',
          'message': 'Đã chi 850.000 đ',
          'notificationType': 'BUDGET_EXCEEDED',
          'budgetId': '15',
          'categoryId': '3',
          'observedAmount': '850000',
          'thresholdAmount': '800000',
          'createdAt': '2026-11-14T11:00:00Z',
        },
      );

      final item = PushNotificationService.parseRemoteMessage(remoteMessage);

      expect(item.id, equals(77));
      expect(item.title, equals('Cảnh báo Ngân sách'));
      expect(item.message, equals('Đã chi 850.000 đ'));
      expect(item.type, equals(NotificationType.budgetAlert));
      expect(item.budgetId, equals(15));
      expect(item.categoryId, equals(3));
      expect(item.observedAmount, equals(850000));
      expect(item.thresholdAmount, equals(800000));
      expect(item.isRead, isFalse);
    });

    test('parseRemoteMessage handles trip and group budget payloads', () {
      final remoteMessage = RemoteMessage(
        messageId: 'fcm-msg-456',
        data: {
          'id': '88',
          'title': 'Chuyến đi Đà Lạt',
          'message': 'Chi phí mới đã được thêm vào quỹ chung',
          'notificationType': 'TRIP_UPDATE',
          'tripId': '9',
          'groupBudgetId': '4',
        },
      );

      final item = PushNotificationService.parseRemoteMessage(remoteMessage);

      expect(item.id, equals(88));
      expect(item.type, equals(NotificationType.tripUpdate));
      expect(item.tripId, equals(9));
      expect(item.groupBudgetId, equals(4));
    });

    test('syncTokenWithBackend skips when user is not authenticated', () async {
      int postCallCount = 0;
      final mockHttp = MockHttpClient((request) async {
        postCallCount++;
        return http.Response('', 200);
      });

      final client = ApiClient(client: mockHttp);
      // No auth token set
      final service = PushNotificationService(apiClient: client);

      final success = await service.syncTokenWithBackend(userId: 1, tokenOverride: 'dummy-token');
      expect(success, isFalse);
      expect(postCallCount, equals(0));
    });

    test('clearSession resets cached token association', () {
      final client = ApiClient(client: MockHttpClient((_) async => http.Response('', 200)));
      final service = PushNotificationService(apiClient: client);

      service.clearSession();
      expect(service.currentToken, isNull);
    });
  });

  group('Focused Remediation & Concurrency Regression Tests', () {
    test('1. Logout during in-flight notification request discards stale response', () async {
      // Completer to control async response completion
      final completer = Completer<http.Response>();

      final mockHttp = MockHttpClient((request) async {
        if (request.url.path == '/api/notifications') {
          return await completer.future;
        } else if (request.url.path == '/api/notifications/unread-count') {
          return http.Response(jsonEncode({'unreadCount': 5}), 200, headers: {'content-type': 'application/json'});
        }
        return http.Response('Not Found', 404);
      });

      final client = ApiClient(client: mockHttp);
      final repo = ApiNotificationRepo(client: client);
      final ctrl = NotificationController(repo);

      // Start loading for User 1
      final loadFuture = ctrl.load(1);
      expect(ctrl.isLoading, isTrue);

      // User 1 logs out while request is still pending
      ctrl.clear();
      expect(ctrl.currentUserId, isNull);
      expect(ctrl.notifications.isEmpty, isTrue);
      expect(ctrl.unreadCount, equals(0));

      // Now complete the backend response for User 1
      completer.complete(
        http.Response(
          jsonEncode([
            {
              'id': 1001,
              'title': 'User 1 Notification',
              'message': 'Secret data',
              'createdAt': '2026-11-14T09:00:00Z',
              'readAt': null,
            }
          ]),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );

      await loadFuture;

      // Stale response MUST be discarded: state remains completely clean
      expect(ctrl.notifications.isEmpty, isTrue);
      expect(ctrl.unreadCount, equals(0));
      expect(ctrl.currentUserId, isNull);
    });

    test('2. User A to User B account switching isolates notifications immediately', () async {
      final user1Completer = Completer<http.Response>();
      int getNotificationsCount = 0;

      final mockHttp = MockHttpClient((request) async {
        if (request.url.path == '/api/notifications') {
          getNotificationsCount++;
          // First call is User 1 (slow)
          if (getNotificationsCount == 1) {
            return await user1Completer.future;
          }
          // Second call is User 2 (immediate)
          return http.Response(
            jsonEncode([
              {
                'id': 2001,
                'title': 'User 2 Notification',
                'message': 'User 2 data only',
                'createdAt': '2026-11-14T09:30:00Z',
                'readAt': null,
              }
            ]),
            200,
            headers: {'content-type': 'application/json'},
          );
        } else if (request.url.path == '/api/notifications/unread-count') {
          return http.Response(jsonEncode({'unreadCount': 1}), 200, headers: {'content-type': 'application/json'});
        }
        return http.Response('Not Found', 404);
      });

      final client = ApiClient(client: mockHttp);
      final repo = ApiNotificationRepo(client: client);
      final ctrl = NotificationController(repo);

      // Load User 1 (slow)
      final user1Future = ctrl.load(1);

      // Switch to User 2
      final user2Future = ctrl.load(2);
      expect(ctrl.currentUserId, equals(2));
      expect(ctrl.notifications.isEmpty, isTrue); // Wiped immediately

      await user2Future;

      // Now complete User 1's late response
      user1Completer.complete(
        http.Response(
          jsonEncode([
            {'id': 1001, 'title': 'User 1 Late Data', 'message': 'Msg', 'createdAt': '2026-11-14T09:00:00Z', 'readAt': null}
          ]),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      await user1Future;

      // Assert only User 2's data is present
      expect(ctrl.currentUserId, equals(2));
      expect(ctrl.notifications.length, equals(1));
      expect(ctrl.notifications[0].id, equals(2001));
      expect(ctrl.notifications[0].title, equals('User 2 Notification'));
    });

    test('3. Failed device unregistration does not block logout or throw', () async {
      final mockHttp = MockHttpClient((request) async {
        if (request.method == 'DELETE' && request.url.path.contains('/api/push-subscriptions')) {
          // Simulate 500 Internal Server Error from backend
          return http.Response('Internal Server Error', 500);
        }
        return http.Response('', 200);
      });

      final client = ApiClient(client: mockHttp);
      client.setAuthToken('valid-token-for-user-1');
      final service = PushNotificationService(apiClient: client);

      // Device was registered with token
      await service.syncTokenWithBackend(userId: 1, tokenOverride: 'fcm-device-token-123');

      // Unregister fails on network/server error
      final success = await service.unregisterCurrentDevice();
      expect(success, isFalse);

      // In-memory token is cleared regardless of network failure to prevent cross-account leak
      expect(service.currentToken, isNull);
    });

    test('4. Duplicate foreground FCM messages are deduplicated by persisted ID', () {
      final client = ApiClient(client: MockHttpClient((_) async => http.Response('', 200)));
      final repo = ApiNotificationRepo(client: client);
      final ctrl = NotificationController(repo);
      ctrl.load(1); // Set active user

      final item = NotificationItem(
        id: 777,
        title: 'Budget Alert',
        message: 'Overspent 500k',
        createdAt: DateTime.now(),
        isRead: false,
      );

      ctrl.addForegroundNotification(item);
      expect(ctrl.notifications.length, equals(1));
      expect(ctrl.unreadCount, equals(1));

      // Duplicate FCM event received with identical ID
      ctrl.addForegroundNotification(item);
      expect(ctrl.notifications.length, equals(1));
      expect(ctrl.unreadCount, equals(1));
    });

    test('5. FCM arrival during in-flight API refresh is preserved without loss', () async {
      final completer = Completer<http.Response>();

      final mockHttp = MockHttpClient((request) async {
        if (request.url.path == '/api/notifications') {
          return await completer.future;
        } else if (request.url.path == '/api/notifications/unread-count') {
          return http.Response(jsonEncode({'unreadCount': 1}), 200, headers: {'content-type': 'application/json'});
        }
        return http.Response('Not Found', 404);
      });

      final client = ApiClient(client: mockHttp);
      final repo = ApiNotificationRepo(client: client);
      final ctrl = NotificationController(repo);

      // Start loading
      final loadFuture = ctrl.load(1);

      // While request is in flight, an urgent FCM foreground notification arrives
      final urgentItem = NotificationItem(
        id: 9999,
        title: 'Urgent Overrun',
        message: 'Just now',
        createdAt: DateTime.now(),
        isRead: false,
      );
      ctrl.addForegroundNotification(urgentItem);
      expect(ctrl.notifications.length, equals(1));

      // Now backend response returns with persisted database items
      completer.complete(
        http.Response(
          jsonEncode([
            {
              'id': 500,
              'title': 'Older Alert',
              'message': 'From earlier',
              'createdAt': '2026-11-14T08:00:00Z',
              'readAt': null,
            }
          ]),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );

      await loadFuture;

      // Both the newly arrived FCM item (9999) and the backend item (500) must be present
      expect(ctrl.notifications.length, equals(2));
      expect(ctrl.notifications.any((n) => n.id == 9999), isTrue);
      expect(ctrl.notifications.any((n) => n.id == 500), isTrue);
      // Unread count accounts for both
      expect(ctrl.unreadCount, equals(2));
    });

    test('6. Unread count synchronization remains consistent across read operations', () async {
      final mockHttp = MockHttpClient((request) async {
        if (request.url.path == '/api/notifications') {
          return http.Response(
            jsonEncode([
              {'id': 1, 'title': 'T1', 'message': 'M1', 'createdAt': '2026-11-14T01:00:00Z', 'readAt': null},
              {'id': 2, 'title': 'T2', 'message': 'M2', 'createdAt': '2026-11-14T01:00:00Z', 'readAt': null},
              {'id': 3, 'title': 'T3', 'message': 'M3', 'createdAt': '2026-11-14T01:00:00Z', 'readAt': null},
            ]),
            200,
            headers: {'content-type': 'application/json'},
          );
        } else if (request.url.path == '/api/notifications/unread-count') {
          return http.Response(jsonEncode({'unreadCount': 3}), 200, headers: {'content-type': 'application/json'});
        } else if (request.url.path == '/api/notifications/1/read') {
          return http.Response(jsonEncode({'id': 1, 'readAt': '2026-11-14T02:00:00Z'}), 200, headers: {'content-type': 'application/json'});
        } else if (request.url.path == '/api/notifications/read-all') {
          return http.Response(jsonEncode({'status': 'SUCCESS'}), 200, headers: {'content-type': 'application/json'});
        }
        return http.Response('Not Found', 404);
      });

      final client = ApiClient(client: mockHttp);
      final repo = ApiNotificationRepo(client: client);
      final ctrl = NotificationController(repo);

      await ctrl.load(1);
      expect(ctrl.unreadCount, equals(3));

      // Mark single item read
      await ctrl.markAsRead(1);
      expect(ctrl.unreadCount, equals(2));
      expect(ctrl.notifications.firstWhere((n) => n.id == 1).isRead, isTrue);

      // Mark all read
      await ctrl.markAllAsRead(1);
      expect(ctrl.unreadCount, equals(0));
      expect(ctrl.notifications.every((n) => n.isRead), isTrue);
    });
  });

  group('Slice 4E.3 Final FCM Lifecycle Remediation Tests', () {
    test('A. currentToken == null -> Firebase resolves token T -> DELETE fails -> POST logout includes T', () async {
      bool deleteAttempted = false;
      String? deleteTokenPassed;
      String? logoutUrlCalled;

      final mockHttp = MockHttpClient((request) async {
        if (request.method == 'DELETE' && request.url.path == '/api/push-subscriptions') {
          deleteAttempted = true;
          deleteTokenPassed = request.url.queryParameters['token'];
          return http.Response('Server Error', 500);
        } else if (request.method == 'POST' && request.url.path == '/api/auth/logout') {
          logoutUrlCalled = request.url.toString();
          return http.Response('', 204);
        }
        return http.Response('', 200);
      });

      final client = ApiClient(client: mockHttp);
      client.setAuthToken('bearer-token-user-a');
      final pushService = PushNotificationService(apiClient: client);
      pushService.setAvailableForTesting(true);
      pushService.tokenAcquirerForTesting = () async => 'token-resolved-by-firebase-T';

      // Current token is explicitly null (uncached)
      expect(pushService.currentToken, isNull);

      final authRepo = ApiAuthRepo(client: client);
      final authCtrl = AuthController(
        authRepo,
        deviceTokenProvider: () => pushService.currentToken ?? pushService.lastResolvedToken,
        onPreLogout: () async {
          return await pushService.unregisterCurrentDevice(userId: 1);
        },
      );

      await authCtrl.logout();

      expect(deleteAttempted, isTrue);
      expect(deleteTokenPassed, equals('token-resolved-by-firebase-T'));
      expect(logoutUrlCalled, isNotNull);
      expect(logoutUrlCalled, contains('deviceToken=token-resolved-by-firebase-T'));
    });

    test('B. currentToken == null -> Firebase resolves token T -> DELETE times out -> POST logout includes T', () async {
      final hangCompleter = Completer<http.Response>();
      String? deleteTokenPassed;
      String? logoutUrlCalled;

      final mockHttp = MockHttpClient((request) async {
        if (request.method == 'DELETE' && request.url.path == '/api/push-subscriptions') {
          deleteTokenPassed = request.url.queryParameters['token'];
          return await hangCompleter.future; // Hangs to trigger 3s timeout
        } else if (request.method == 'POST' && request.url.path == '/api/auth/logout') {
          logoutUrlCalled = request.url.toString();
          return http.Response('', 204);
        }
        return http.Response('', 200);
      });

      final client = ApiClient(client: mockHttp);
      client.setAuthToken('bearer-token-user-a');
      final pushService = PushNotificationService(apiClient: client);
      pushService.setAvailableForTesting(true);
      pushService.tokenAcquirerForTesting = () async => 'token-resolved-by-firebase-T';

      // Current token is explicitly null (uncached)
      expect(pushService.currentToken, isNull);

      final authRepo = ApiAuthRepo(client: client);
      final authCtrl = AuthController(
        authRepo,
        deviceTokenProvider: () => pushService.currentToken ?? pushService.lastResolvedToken,
        onPreLogout: () async {
          return await pushService.unregisterCurrentDevice(userId: 1);
        },
      );

      await authCtrl.logout();

      expect(deleteTokenPassed, equals('token-resolved-by-firebase-T'));
      expect(logoutUrlCalled, isNotNull);
      expect(logoutUrlCalled, contains('deviceToken=token-resolved-by-firebase-T'));
    });

    test('C. Both backend logout and Firebase deleteToken() fail -> application does not falsely report successful remote revocation', () async {
      final mockHttp = MockHttpClient((request) async {
        if (request.method == 'DELETE') {
          return http.Response('Server Error', 500);
        }
        return http.Response('', 200);
      });

      final client = ApiClient(client: mockHttp);
      client.setAuthToken('bearer-token-user-a');
      final service = PushNotificationService(apiClient: client);
      service.setAvailableForTesting(true);
      service.tokenAcquirerForTesting = () async => 'token-user-a';
      service.tokenDeleterForTesting = () async {
        throw Exception('Firebase SDK delete error');
      };

      final result = await service.unregisterCurrentDevice(userId: 1);

      expect(result.status, equals(UnregisterTokenStatus.deleteFailed));
      expect(result.isRemoteSuccess, isFalse);
    });

    test('1. Logout POST carries the original deviceToken', () async {
      String? logoutUrlCalled;
      final mockHttp = MockHttpClient((request) async {
        if (request.method == 'POST' && request.url.path == '/api/push-subscriptions') {
          return http.Response(jsonEncode({'id': 1, 'userId': 1}), 201, headers: {'content-type': 'application/json'});
        } else if (request.method == 'DELETE' && request.url.path == '/api/push-subscriptions') {
          return http.Response('', 204);
        } else if (request.method == 'POST' && request.url.path == '/api/auth/logout') {
          logoutUrlCalled = request.url.toString();
          return http.Response('', 204);
        }
        return http.Response('', 200);
      });

      final client = ApiClient(client: mockHttp);
      client.setAuthToken('bearer-token-123');
      final pushService = PushNotificationService(apiClient: client);
      pushService.setAvailableForTesting(true);
      await pushService.syncTokenWithBackend(userId: 1, tokenOverride: 'fcm-device-token-123');
      expect(pushService.currentToken, equals('fcm-device-token-123'));

      final authRepo = ApiAuthRepo(client: client);
      final authCtrl = AuthController(
        authRepo,
        deviceTokenProvider: () => pushService.currentToken,
        onPreLogout: () async {
          await pushService.unregisterCurrentDevice(userId: 1);
        },
      );

      await authCtrl.logout();

      expect(logoutUrlCalled, isNotNull);
      expect(logoutUrlCalled, contains('/api/auth/logout?deviceToken=fcm-device-token-123'));
    });

    test('2. Failed DELETE followed by successful authenticated logout revokes the correct subscription', () async {
      bool deleteAttempted = false;
      String? logoutUrlCalled;

      final mockHttp = MockHttpClient((request) async {
        if (request.method == 'DELETE' && request.url.path == '/api/push-subscriptions') {
          deleteAttempted = true;
          // Initial DELETE fails (e.g. 500 or network drop)
          return http.Response('Server Error', 500);
        } else if (request.method == 'POST' && request.url.path == '/api/auth/logout') {
          logoutUrlCalled = request.url.toString();
          return http.Response('', 204);
        }
        return http.Response('', 200);
      });

      final client = ApiClient(client: mockHttp);
      client.setAuthToken('bearer-token-user-a');
      final pushService = PushNotificationService(apiClient: client);
      pushService.setAvailableForTesting(true);
      await pushService.syncTokenWithBackend(userId: 1, tokenOverride: 'fcm-token-user-a');

      final authRepo = ApiAuthRepo(client: client);
      final authCtrl = AuthController(
        authRepo,
        deviceTokenProvider: () => pushService.currentToken,
        onPreLogout: () async {
          final unregOk = await pushService.unregisterCurrentDevice(userId: 1);
          expect(unregOk, isFalse); // Explicit failure on DELETE
        },
      );

      await authCtrl.logout();

      expect(deleteAttempted, isTrue);
      // Even though DELETE failed, the original device token was preserved and passed to logout POST
      expect(logoutUrlCalled, isNotNull);
      expect(logoutUrlCalled, contains('deviceToken=fcm-token-user-a'));
    });

    test('3. Logout timeout does not imply successful revocation', () async {
      final hangCompleter = Completer<http.Response>();

      final mockHttp = MockHttpClient((request) async {
        if (request.method == 'DELETE') {
          // Never completes within 3-second bounded timeout
          return await hangCompleter.future;
        }
        return http.Response('', 200);
      });

      final client = ApiClient(client: mockHttp);
      client.setAuthToken('bearer-token-user-a');
      final service = PushNotificationService(apiClient: client);
      service.setAvailableForTesting(true);
      await service.syncTokenWithBackend(userId: 1, tokenOverride: 'token-user-a');

      final stopwatch = Stopwatch()..start();
      final success = await service.unregisterCurrentDevice(userId: 1);
      stopwatch.stop();

      // Timeout is treated as unknown/failure, NEVER as success
      expect(success, isFalse);
      expect(stopwatch.elapsed.inSeconds, lessThanOrEqualTo(4));
      expect(service.currentToken, isNull);
    });

    test('4. Cross-user revocation remains forbidden', () async {
      final mockHttp = MockHttpClient((request) async {
        if (request.method == 'DELETE' && request.url.path == '/api/push-subscriptions') {
          final auth = request.headers['Authorization'] ?? '';
          if (auth.contains('user-b')) {
            return http.Response(jsonEncode({'message': 'Forbidden'}), 403, headers: {'content-type': 'application/json'});
          }
          return http.Response('', 204);
        }
        return http.Response('', 200);
      });

      final client = ApiClient(client: mockHttp);
      client.setAuthToken('bearer-token-user-b');
      final service = PushNotificationService(apiClient: client);
      service.setAvailableForTesting(true);

      // Attempting to delete another user's token fails with false
      final success = await service.unregisterCurrentDevice(userId: 2);
      expect(success, isFalse);
    });

    test('5. Failed Firebase deleteToken() does not falsely report successful remote revocation', () async {
      bool localDeleterCalled = false;
      final mockHttp = MockHttpClient((request) async {
        if (request.method == 'DELETE') {
          return http.Response('Server Error', 500);
        }
        return http.Response('', 200);
      });

      final client = ApiClient(client: mockHttp);
      client.setAuthToken('bearer-token-user-a');
      final service = PushNotificationService(apiClient: client);
      service.setAvailableForTesting(true);
      service.tokenDeleterForTesting = () async {
        localDeleterCalled = true;
        throw Exception('Firebase SDK storage error');
      };

      await service.syncTokenWithBackend(userId: 1, tokenOverride: 'token-user-a');
      final success = await service.unregisterCurrentDevice(userId: 1);

      expect(localDeleterCalled, isTrue);
      // Remote revocation failed (500), so remote success is false regardless of local deletion state
      expect(success, isFalse);
    });

    test('6. HTTP 409 recovery succeeds only when: valid new token obtained, differs from conflicting token, backend registration succeeds', () async {
      int postAttempt = 0;
      bool localDeleted = false;

      final mockHttp = MockHttpClient((request) async {
        if (request.method == 'POST' && request.url.path == '/api/push-subscriptions') {
          postAttempt++;
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final token = body['token'] as String;

          // First attempt sends stale token owned by User A -> 409 Conflict
          if (token == 'stale-token-owned-by-user-a') {
            return http.Response(
              jsonEncode({'message': 'Device token is already registered by another user'}),
              409,
              headers: {'content-type': 'application/json'},
            );
          }

          // Recovery attempt with freshly generated token -> 201 Created
          if (token == 'fresh-token-user-b') {
            return http.Response(
              jsonEncode({'id': 200, 'userId': 2, 'token': token}),
              201,
              headers: {'content-type': 'application/json'},
            );
          }
        }
        return http.Response('', 200);
      });

      final client = ApiClient(client: mockHttp);
      client.setAuthToken('bearer-token-user-b');
      final service = PushNotificationService(apiClient: client);
      service.setAvailableForTesting(true);

      // Inject test delegates
      service.tokenDeleterForTesting = () async {
        localDeleted = true;
      };
      service.tokenAcquirerForTesting = () async {
        return 'fresh-token-user-b';
      };

      // User B attempts to register stale token
      final result = await service.syncTokenWithBackend(
        userId: 2,
        tokenOverride: 'stale-token-owned-by-user-a',
      );

      expect(result, isTrue, reason: 'Recovery must succeed when a valid different token is registered');
      expect(postAttempt, equals(2), reason: 'Must attempt initial stale registration, then retry with fresh token');
      expect(localDeleted, isTrue, reason: 'Local stale token must be deleted upon 409');
      expect(service.currentToken, equals('fresh-token-user-b'));
    });

    test('7. HTTP 409 recovery correctly reports failure when any requirement is unmet', () async {
      // 7A: Newly acquired token is null
      {
        int postAttempt = 0;
        final mockHttp = MockHttpClient((request) async {
          if (request.method == 'POST' && request.url.path == '/api/push-subscriptions') {
            postAttempt++;
            return http.Response(jsonEncode({'message': 'Conflict'}), 409, headers: {'content-type': 'application/json'});
          }
          return http.Response('', 200);
        });

        final client = ApiClient(client: mockHttp);
        client.setAuthToken('bearer-token-user-b');
        final service = PushNotificationService(apiClient: client);
        service.setAvailableForTesting(true);
        service.tokenDeleterForTesting = () async {};
        service.tokenAcquirerForTesting = () async => null; // Returns null

        final result = await service.syncTokenWithBackend(userId: 2, tokenOverride: 'stale-token');
        expect(result, isFalse);
        expect(postAttempt, equals(1), reason: 'Must not retry backend POST with null token');
      }

      // 7B: Newly acquired token is identical to the conflicting token
      {
        int postAttempt = 0;
        final mockHttp = MockHttpClient((request) async {
          if (request.method == 'POST' && request.url.path == '/api/push-subscriptions') {
            postAttempt++;
            return http.Response(jsonEncode({'message': 'Conflict'}), 409, headers: {'content-type': 'application/json'});
          }
          return http.Response('', 200);
        });

        final client = ApiClient(client: mockHttp);
        client.setAuthToken('bearer-token-user-b');
        final service = PushNotificationService(apiClient: client);
        service.setAvailableForTesting(true);
        service.tokenDeleterForTesting = () async {};
        service.tokenAcquirerForTesting = () async => 'stale-token'; // Returns identical token

        final result = await service.syncTokenWithBackend(userId: 2, tokenOverride: 'stale-token');
        expect(result, isFalse);
        expect(postAttempt, equals(1), reason: 'Must not retry backend POST with identical conflicting token');
      }

      // 7C: Backend registration retry fails (e.g. 500 Server Error)
      {
        int postAttempt = 0;
        final mockHttp = MockHttpClient((request) async {
          if (request.method == 'POST' && request.url.path == '/api/push-subscriptions') {
            postAttempt++;
            if (postAttempt == 1) {
              return http.Response(jsonEncode({'message': 'Conflict'}), 409, headers: {'content-type': 'application/json'});
            }
            return http.Response('Internal Server Error', 500);
          }
          return http.Response('', 200);
        });

        final client = ApiClient(client: mockHttp);
        client.setAuthToken('bearer-token-user-b');
        final service = PushNotificationService(apiClient: client);
        service.setAvailableForTesting(true);
        service.tokenDeleterForTesting = () async {};
        service.tokenAcquirerForTesting = () async => 'fresh-token-user-b';

        final result = await service.syncTokenWithBackend(userId: 2, tokenOverride: 'stale-token');
        expect(result, isFalse);
        expect(postAttempt, equals(2), reason: 'Attempted retry but backend failed');
      }
    });

    test('8. User B registers cleanly after User A confirmed logout', () async {
      final registeredTokens = <String, int>{}; // token -> userId

      final mockHttp = MockHttpClient((request) async {
        if (request.method == 'POST' && request.url.path == '/api/push-subscriptions') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final token = body['token'] as String;
          final auth = request.headers['Authorization'] ?? '';
          final uid = auth.contains('user-a') ? 1 : 2;

          if (registeredTokens.containsKey(token) && registeredTokens[token] != uid) {
            return http.Response(jsonEncode({'message': 'Device token is already registered by another user'}), 409);
          }
          registeredTokens[token] = uid;
          return http.Response(jsonEncode({'id': 100, 'userId': uid, 'token': token}), 201, headers: {'content-type': 'application/json'});
        } else if (request.method == 'DELETE' && request.url.path == '/api/push-subscriptions') {
          final token = request.url.queryParameters['token'];
          registeredTokens.remove(token);
          return http.Response('', 204);
        }
        return http.Response('', 200);
      });

      final client = ApiClient(client: mockHttp);
      final service = PushNotificationService(apiClient: client);
      service.setAvailableForTesting(true);

      // User A signs in and registers
      client.setAuthToken('bearer-token-user-a');
      final aSuccess = await service.syncTokenWithBackend(userId: 1, tokenOverride: 'shared-device-token');
      expect(aSuccess, isTrue);
      expect(registeredTokens['shared-device-token'], equals(1));

      // User A logs out and unregisters device
      final unregSuccess = await service.unregisterCurrentDevice(userId: 1);
      expect(unregSuccess, isTrue);
      expect(registeredTokens.containsKey('shared-device-token'), isFalse);

      // User B signs in on same device
      client.setAuthToken('bearer-token-user-b');
      final bSuccess = await service.syncTokenWithBackend(userId: 2, tokenOverride: 'shared-device-token');
      expect(bSuccess, isTrue);
      expect(registeredTokens['shared-device-token'], equals(2));
    });
  });
}
