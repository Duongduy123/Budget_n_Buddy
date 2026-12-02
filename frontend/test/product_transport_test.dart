import 'dart:async';
import 'dart:convert';

import 'package:budget_buddy/core/services/api_client.dart';
import 'package:budget_buddy/core/utils/api_fields.dart';
import 'package:budget_buddy/data/repos/api_notification_repo.dart';
import 'package:budget_buddy/domain/entities/notification_item.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const origin = 'https://api.example.test/api';
Future<dynamic> upload(ApiClient client, [String? url]) => client.postMultipart(
  url ?? '$origin/auth/me/avatar',
  field: 'file',
  bytes: [137, 80, 78, 71],
  filename: 'fictional.png',
  contentType: 'image/png',
);
void main() {
  test('multipart cookie transport sends one boundary and CSRF without JSON header', () async {
    final requests = <http.Request>[];
    final client = ApiClient(
      manageSession: true,
      csrfUrl: '$origin/auth/csrf',
      client: MockClient((r) async {
        requests.add(r);
        return http.Response(
          r.method == 'GET' ? '{"token":"fictional-csrf"}' : '{"id":1}',
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    await upload(client);
    final post = requests.last;
    expect(requests.length, 2);
    expect(post.headers['X-XSRF-TOKEN'], 'fictional-csrf');
    expect(
      post.headers['content-type'],
      startsWith('multipart/form-data; boundary='),
    );
    expect(post.followRedirects, isFalse);
    expect(
      utf8.decode(post.bodyBytes, allowMalformed: true),
      contains('name="file"'),
    );
    expect(post.headers.containsKey('authorization'), isFalse);
  });
  test('valid Bearer multipart uses no CSRF bootstrap', () async {
    final requests = <http.Request>[];
    final client = ApiClient(
      manageSession: true,
      csrfUrl: '$origin/auth/csrf',
      client: MockClient((r) async {
        requests.add(r);
        return http.Response('{"id":1}', 200);
      }),
    )..setAuthToken('fictional-a');
    await upload(client);
    expect(requests.length, 1);
    expect(requests.single.headers['authorization'], 'Bearer fictional-a');
    expect(requests.single.headers.containsKey('X-XSRF-TOKEN'), isFalse);
  });
  test('multipart refuses a foreign origin before any request', () async {
    int calls = 0;
    final client = ApiClient(
      manageSession: true,
      csrfUrl: '$origin/auth/csrf',
      client: MockClient((r) async {
        calls++;
        return http.Response('{}', 200);
      }),
    );
    await expectLater(
      upload(client, 'https://foreign.invalid/avatar'),
      throwsException,
    );
    expect(calls, 0);
  });
  for (final code in [302, 403, 502, 503]) {
    test('multipart status $code is not replayed', () async {
      int calls = 0;
      final client = ApiClient(
        client: MockClient((r) async {
          calls++;
          return http.Response('{}', code);
        }),
      );
      await expectLater(upload(client), throwsException);
      expect(calls, 1);
    });
  }
  test('unreadable multipart success is unknown outcome', () async {
    final client = ApiClient(
      client: MockClient((r) async => http.Response('broken JSON', 200)),
    );
    await expectLater(
      upload(client),
      throwsA(
        isA<ApiDataException>().having(
          (e) => e.writeOutcomeUnknown,
          'unknown write',
          isTrue,
        ),
      ),
    );
  });
  test('late avatar answer after account switch is discarded', () async {
    final held = Completer<http.Response>(), started = Completer<void>();
    int calls = 0;
    final client = ApiClient(
      client: MockClient((r) {
        calls++;
        started.complete();
        return held.future;
      }),
    )..setAuthToken('fictional-a');
    final pending = upload(client);
    await started.future;
    client.setAuthToken('fictional-b');
    final expectation = expectLater(pending, throwsStateError);
    held.complete(http.Response('{"id":1}', 200));
    await expectation;
    expect(client.authToken, 'fictional-b');
    expect(calls, 1);
  });
  for (final body in [
    null,
    {},
    {'unreadCount': -1},
    {'unreadCount': '2'},
    {'unreadCount': 1.5},
  ]) {
    test(
      'malformed unread count ${jsonEncode(body)} throws instead of zero',
      () async {
        final repo = ApiNotificationRepo(
          client: ApiClient(
            client: MockClient(
              (r) async => http.Response(jsonEncode(body), 200),
            ),
          ),
        );
        await expectLater(
          repo.getUnreadCount(1),
          throwsA(isA<ApiDataException>()),
        );
      },
    );
  }
  test('notification preserves receipt and offset targets', () {
    final item = NotificationItem.fromJson({
      'id': 1,
      'title': 'Payment',
      'message': 'Confirmed',
      'notificationType': 'PAYMENT_RECEIVED',
      'paymentId': 41,
      'offsetProposalId': 52,
      'createdAt': '2026-12-01T00:00:00Z',
    });
    expect(item.paymentId, 41);
    expect(item.offsetProposalId, 52);
  });
}
