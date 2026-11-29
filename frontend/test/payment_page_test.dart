import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:budget_buddy/core/services/api_client.dart';
import 'package:budget_buddy/domain/entities/user.dart';
import 'package:budget_buddy/domain/repos/auth_repo.dart';
import 'package:budget_buddy/features/auth/presentation/controllers/auth_controller.dart';
import 'package:budget_buddy/features/payments/payment_page.dart';

class AuthFixture extends AuthRepo {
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

class PaymentApi extends ApiClient {
  final writes = <Map<String, dynamic>>[];
  int failures = 1;
  bool failRefresh = false;
  int walletReads = 0;
  @override
  Future<dynamic> get(String url, {Map<String, String>? queryParams}) async {
    if (url.contains('/wallet-transfers/recipient')) {
      return {
        'userId': 2,
        'name': 'B',
        'walletId': 20,
        'walletName': 'Cash B',
        'routingVersion': '7',
      };
    }
    if (url.endsWith('/wallets')) {
      walletReads++;
      if (failRefresh && writes.isNotEmpty) {
        throw StateError('Refresh unavailable');
      }
      return [
        {
          'id': 10,
          'name': 'Cash A',
          'balance': writes.length > failures ? 60000 : 100000,
        },
        {'id': 11, 'name': 'Cash Y', 'balance': 100000},
      ];
    }
    if (url.endsWith('/wallet-transfers')) return [];
    if (url.endsWith('/debts/mine')) return [];
    throw StateError('Unexpected read $url');
  }

  @override
  Future<dynamic> post(
    String url, {
    Map<String, dynamic>? body,
    Duration? timeout,
  }) async {
    writes.add(Map<String, dynamic>.from(body!));
    if (writes.length <= failures) {
      throw StateError('Response lost after commit');
    }
    return {'id': 91, 'amount': body['amount']};
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  for (final failRefresh in [false, true]) {
    testWidgets(
      'successful payment refreshes data; refresh failure=$failRefresh never resends',
      (tester) async {
        final auth = AuthController(AuthFixture());
        await auth.checkAuth();
        final api = PaymentApi()
          ..failures = 0
          ..failRefresh = failRefresh;
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: auth),
              Provider<ApiClient>.value(value: api),
            ],
            child: const MaterialApp(home: PaymentPage()),
          ),
        );
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).at(0), 'b@test.invalid');
        await tester.enterText(find.byType(TextField).at(1), '40000');
        await tester.tap(find.text('Xem trước chuyển tiền'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Đồng ý và gửi / thử lại cùng yêu cầu'));
        await tester.pumpAndSettle();
        expect(api.writes.length, 1);
        expect(api.walletReads, 2);
        expect(find.textContaining('Biên nhận:'), findsOneWidget);
        expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
        if (failRefresh) {
          expect(
            find.textContaining('Đã lưu thành công; chưa tải được dữ liệu mới'),
            findsWidgets,
          );
          api.failRefresh = false;
          await tester.tap(find.byIcon(Icons.refresh));
          await tester.pumpAndSettle();
          expect(api.writes.length, 1);
        }
        expect(find.textContaining('60000'), findsWidgets);
      },
    );
  }
  testWidgets(
    'two independent screens keep separate journals and only clear their own request',
    (tester) async {
      final auth = AuthController(AuthFixture());
      await auth.checkAuth();
      final api = PaymentApi()..failures = 2;
      int tab = 0;
      late StateSetter select;
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: auth),
            Provider<ApiClient>.value(value: api),
          ],
          child: MaterialApp(
            home: StatefulBuilder(
              builder: (context, setState) {
                select = setState;
                return IndexedStack(
                  index: tab,
                  children: const [
                    PaymentPage(key: ValueKey('tab-a')),
                    PaymentPage(key: ValueKey('tab-b')),
                  ],
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> begin(String money) async {
        await tester.enterText(find.byType(TextField).at(0), 'b@test.invalid');
        await tester.enterText(find.byType(TextField).at(1), money);
        await tester.tap(find.text('Xem trước chuyển tiền'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Đồng ý và gửi / thử lại cùng yêu cầu'));
        await tester.pumpAndSettle();
      }

      await begin('40000');
      select(() => tab = 1);
      await tester.pumpAndSettle();
      await begin('60000');
      final storage = await SharedPreferences.getInstance();
      final keys = storage
          .getKeys()
          .where((k) => k.startsWith('pending-member-payment-'))
          .toSet();
      expect(keys.length, 2);
      expect(
        api.writes[0]['idempotencyKey'],
        isNot(api.writes[1]['idempotencyKey']),
      );
      select(() => tab = 0);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Đồng ý và gửi / thử lại cùng yêu cầu'));
      await tester.pumpAndSettle();
      expect(api.writes[2], api.writes[0]);
      expect(
        storage
            .getKeys()
            .where((k) => k.startsWith('pending-member-payment-'))
            .length,
        1,
      );
      expect(
        storage.getKeys().single,
        contains(api.writes[1]['idempotencyKey'] as String),
      );
      select(() => tab = 1);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Đồng ý và gửi / thử lại cùng yêu cầu'));
      await tester.pumpAndSettle();
      expect(api.writes[3], api.writes[1]);
      expect(storage.getKeys(), isEmpty);
    },
  );
  testWidgets(
    'changing amount email or source invalidates preview before sending',
    (tester) async {
      final auth = AuthController(AuthFixture());
      await auth.checkAuth();
      final api = PaymentApi();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: auth),
            Provider<ApiClient>.value(value: api),
          ],
          child: const MaterialApp(home: PaymentPage()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), 'b@test.invalid');
      await tester.enterText(find.byType(TextField).at(1), '40000');
      final send = find.text('Đồng ý và gửi / thử lại cùng yêu cầu');
      Future<void> preview() async {
        await tester.tap(find.text('Xem trước chuyển tiền'));
        await tester.pumpAndSettle();
        expect(send, findsOneWidget);
      }

      await preview();
      await tester.enterText(find.byType(TextField).at(1), '60000');
      await tester.pumpAndSettle();
      expect(send, findsNothing);
      await preview();
      await tester.enterText(find.byType(TextField).at(0), 'c@test.invalid');
      await tester.pumpAndSettle();
      expect(send, findsNothing);
      await preview();
      await tester.tap(find.byType(DropdownButtonFormField<int>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cash Y · 100000₫').last);
      await tester.pumpAndSettle();
      expect(send, findsNothing);
      await preview();
      await tester.tap(send);
      await tester.pumpAndSettle();
      expect(api.writes.single['fromWalletId'], 11);
      expect(api.writes.single['amount'], 60000);
    },
  );
  testWidgets(
    'review binds destination and retry retains exact payment key and payload',
    (tester) async {
      final auth = AuthController(AuthFixture());
      await auth.checkAuth();
      final api = PaymentApi();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: auth),
            Provider<ApiClient>.value(value: api),
          ],
          child: const MaterialApp(home: PaymentPage()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), 'b@test.invalid');
      await tester.enterText(find.byType(TextField).at(1), '40000');
      await tester.tap(find.text('Xem trước chuyển tiền'));
      await tester.pumpAndSettle();
      expect(api.writes, isEmpty);
      final send = find.text('Đồng ý và gửi / thử lại cùng yêu cầu');
      await tester.tap(send);
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: auth),
            Provider<ApiClient>.value(value: api),
          ],
          child: const MaterialApp(home: PaymentPage()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(send);
      await tester.pumpAndSettle();
      expect(api.writes.length, 2);
      expect(api.writes[0], api.writes[1]);
      expect(api.writes[0]['expectedRoutingVersion'], '7');
      expect(api.writes[0]['toWalletId'], 20);
      expect(api.writes[0]['amount'], 40000);
      expect(find.textContaining('Biên nhận:'), findsOneWidget);
    },
  );
}
