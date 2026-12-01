// FINAL P3 (items 3-5): own debts, member payments, receiving route, recovery.
// Test-only HTTP stubs with dummy data; no network. Backend replay behavior is
// SOURCE-based (MemberPaymentService); nothing here claims a live replay.
import 'dart:async';
import 'dart:convert';

import 'package:budget_buddy/core/services/api_client.dart';
import 'package:budget_buddy/core/utils/api_fields.dart';
import 'package:budget_buddy/data/local/member_payment_store.dart';
import 'package:budget_buddy/data/repos/api_payment_repo.dart';
import 'package:budget_buddy/domain/entities/member_payment.dart';
import 'package:budget_buddy/features/payments/presentation/controllers/payment_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart' as http_testing;

import 'support/controlled_prefs_store.dart';

const maxSafe = 9007199254740991;

class _Net {
  final List<http.Request> requests = [];
  final Future<http.Response> Function(http.Request) handler;
  _Net(this.handler);
  late final ApiClient client = ApiClient(
    client: http_testing.MockClient((r) async {
      requests.add(r);
      return handler(r);
    }),
  );
  List<http.Request> get posts =>
      requests.where((r) => r.method == 'POST').toList();
  List<Map<String, dynamic>> get postBodies =>
      posts.map((r) => jsonDecode(r.body) as Map<String, dynamic>).toList();
  List<http.Request> get puts =>
      requests.where((r) => r.method == 'PUT').toList();
}

http.Response _json(Object? body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map<String, dynamic> _debt({
  int id = 10,
  int debtor = 2,
  int creditor = 7,
  int original = 90000,
  int paid = 0,
  int remaining = 90000,
  int count = 0,
  int version = 4,
}) => {
  'id': id,
  'transactionId': 5,
  'eventId': 3,
  'debtorUserId': debtor,
  'creditorUserId': creditor,
  'originalAmount': original,
  'paidAmount': paid,
  'offsetAmount': 0,
  'legacySettledAmount': 0,
  'remainingAmount': remaining,
  'paymentCount': count,
  'receivingWalletId': null,
  'version': version,
  'groupBudgetId': 8,
  'status': remaining == 0
      ? 'SETTLED'
      : (remaining == original ? 'OPEN' : 'PARTIALLY_SETTLED'),
};

Map<String, dynamic> _dest({String routing = 'r1:2'}) => {
  'userId': 7,
  'name': 'Lan',
  'walletId': 19,
  'walletName': 'Ví Lan',
  'routingVersion': routing,
};

Map<String, dynamic> _receiptFor(
  Map<String, dynamic> body, {
  int? debtId,
  int? installment,
  int id = 501,
  String? type,
}) => {
  'id': id,
  'senderUserId': 2,
  'recipientUserId': body['recipientUserId'],
  'fromWalletId': body['fromWalletId'],
  'toWalletId': body['toWalletId'],
  'amount': body['amount'],
  'paymentType': type ?? (debtId == null ? 'DIRECT_TRANSFER' : 'DEBT_PAYMENT'),
  'debtId': debtId,
  'installmentNumber': installment,
  'createdAt': '2026-12-01T10:00:00',
};

bool _isPay(http.Request r) =>
    r.method == 'POST' &&
    (r.url.path.endsWith('/debts/10/payments') ||
        r.url.path.endsWith('/wallet-transfers'));

/// A server: debts/receipts/destinations are reads; [pay] answers the POST and
/// [byKey] the lookup.
_Net _server({
  List<Map<String, dynamic>>? debts,
  Future<http.Response> Function(http.Request)? pay,
  Future<http.Response> Function(http.Request)? byKey,
  bool failReads = false,
}) {
  var debtList = debts ?? [_debt()];
  return _Net((r) async {
    final p = r.url.path;
    if (_isPay(r)) {
      return pay != null
          ? pay(r)
          : _json(
              _receiptFor(
                jsonDecode(r.body) as Map<String, dynamic>,
                debtId: p.contains('/debts/') ? 10 : null,
                installment: p.contains('/debts/') ? 1 : null,
              ),
              p.contains('/debts/') ? 200 : 200,
            );
    }
    if (r.method == 'PUT') return _json(_dest(routing: 'r1:3'));
    if (p.contains('/by-request-key/')) {
      return byKey != null ? byKey(r) : http.Response('{"message":"x"}', 404);
    }
    if (failReads &&
        (p.endsWith('/debts/mine') || p.endsWith('/wallet-transfers'))) {
      return http.Response('boom', 500);
    }
    if (p.endsWith('/debts/mine')) return _json(debtList);
    if (p.endsWith('/wallet-transfers')) return _json([]);
    if (p.endsWith('/receiving-wallet') ||
        p.endsWith('/wallet-transfers/recipient')) {
      return _json(_dest());
    }
    if (p.endsWith('/payments')) return _json([]);
    return http.Response('not found', 404);
  });
}

PaymentController _ctrl(_Net net, {MemberPaymentStore? store}) =>
    PaymentController(ApiPaymentRepo(client: net.client), store: store);

Future<PaymentController> _loaded(
  _Net net, {
  MemberPaymentStore? store,
  int user = 2,
}) async {
  final c = _ctrl(net, store: store);
  await c.loadAll(user);
  return c;
}

Future<bool> _payDebt(
  PaymentController c, {
  int amount = 90000,
  DebtBalance? debt,
}) async {
  final p = await c.prepareDebtPayment(
    debt: debt ?? c.debts.single,
    fromWalletId: 4,
    fromWalletName: 'Ví của tôi',
    amount: amount,
  );
  if (p == null) return false;
  return c.confirmPayment();
}

String _raw({
  String amount = '40000',
  String user = '2',
  String debtVersion = '4',
  String from = '4',
}) =>
    '{"v":1,"key":"mp-${'a' * 32}","userId":$user,"debtId":10,'
    '"recipientUserId":7,"fromWalletId":$from,"toWalletId":19,'
    '"amount":$amount,"expectedRoutingVersion":"r1:2",'
    '"expectedDebtVersion":$debtVersion,"recipientName":"Lan",'
    '"fromWalletName":"V","toWalletName":"W","createdAtMs":1,'
    '"state":"unresolved"}';

void main() {
  group('entities are strict', () {
    test('debt balance must be internally consistent', () {
      expect(DebtBalance.fromJson(_debt()).remainingAmount, 90000);
      expect(
        () => DebtBalance.fromJson({..._debt(), 'remainingAmount': 1}),
        throwsA(isA<ApiDataException>()),
      );
      expect(
        () => DebtBalance.fromJson({..._debt(), 'paymentCount': 4}),
        throwsA(isA<ApiDataException>()),
      );
      expect(
        () => DebtBalance.fromJson({..._debt(), 'id': 0}),
        throwsA(isA<ApiDataException>()),
      );
    });

    test(
      'receipt shape: debt payment needs debt + installment; direct has none',
      () {
        final base = _receiptFor({
          'recipientUserId': 7,
          'fromWalletId': 4,
          'toWalletId': 19,
          'amount': 5,
        });
        expect(PaymentReceipt.fromJson(base).isDebtPayment, isFalse);
        expect(
          () => PaymentReceipt.fromJson({...base, 'debtId': 10}),
          throwsA(isA<ApiDataException>()),
        );
        expect(
          () =>
              PaymentReceipt.fromJson({...base, 'paymentType': 'DEBT_PAYMENT'}),
          throwsA(isA<ApiDataException>()),
        );
        expect(
          () => PaymentReceipt.fromJson({...base, 'amount': 0}),
          throwsA(isA<ApiDataException>()),
        );
      },
    );

    test('the repository decodes with exact numbers: 1e3 in a debt is a data error', () async {
      final net = _Net(
        (r) async => http.Response(
          jsonEncode(_debt())
              .replaceFirst('"remainingAmount":90000', '"remainingAmount":9e4'),
          200,
        ),
      );
      await expectLater(
        ApiPaymentRepo(client: net.client).myDebts(),
        throwsA(isA<ApiDataException>()),
      );
    });
  });

  group('payment confirmation and the frozen request', () {
    test(
      'a new payment/transfer form starts without the previous flows receipt or notice (live finding)',
      () async {
        final c = await _loaded(_server());
        expect(await _payDebt(c, amount: 30000), isTrue);
        expect(c.lastReceipt, isNotNull);
        expect(c.notice, isNotNull);
        c.forgetPreviousOutcome();
        expect(c.lastReceipt, isNull);
        expect(c.notice, isNull);
        expect(c.error, isNull);
      },
    );

    test('one reviewed payment sends ONE immutable request, then clears the record', () async {
      final store = InMemoryMemberPaymentStore();
      final net = _server();
      final c = await _loaded(net, store: store);
      expect(c.debts.single.id, 10);
      final preview = await c.prepareDebtPayment(
        debt: c.debts.single,
        fromWalletId: 4,
        fromWalletName: 'Ví của tôi',
        amount: 30000,
      );
      expect(preview, isNotNull);
      expect(net.posts, isEmpty); // review sends nothing
      expect(await c.confirmPayment(), isTrue);
      final b = net.postBodies.single;
      expect(b.keys.toSet(), {
        'recipientUserId',
        'fromWalletId',
        'toWalletId',
        'amount',
        'idempotencyKey',
        'expectedRoutingVersion',
        'expectedDebtVersion',
      });
      expect(b['recipientUserId'], 7);
      expect(b['fromWalletId'], 4);
      expect(b['toWalletId'], 19);
      expect(b['amount'], 30000);
      expect(b['expectedRoutingVersion'], 'r1:2');
      expect(b['expectedDebtVersion'], 4);
      expect(b['idempotencyKey'], matches(RegExp(r'^mp-[0-9a-f]{32}$')));
      expect(net.posts.single.url.path.endsWith('/debts/10/payments'), isTrue);
      expect(c.pending, isEmpty);
      expect(c.lastReceipt?.installmentNumber, 1);
      expect((await store.read(2)).ops, isEmpty);
      expect(c.preview, isNull);
    });

    test(
      'a changed input invalidates the review: confirm then sends nothing',
      () async {
        final net = _server();
        final c = await _loaded(net);
        await c.prepareDebtPayment(
          debt: c.debts.single,
          fromWalletId: 4,
          fromWalletName: 'V',
          amount: 1000,
        );
        c.invalidatePreview();
        expect(await c.confirmPayment(), isFalse);
        expect(net.posts, isEmpty);
      },
    );

    test(
      'only the debtor reviews a debt payment; the creditor sends nothing',
      () async {
        final net = _server(debts: [_debt(debtor: 7, creditor: 2)]);
        final c = await _loaded(net);
        expect(await _payDebt(c), isFalse);
        expect(net.posts, isEmpty);
        expect(
          net.requests.where((r) => r.url.path.endsWith('/receiving-wallet')),
          isEmpty,
        );
      },
    );
  });

  group('third-installment rule (UX validation backed by the server)', () {
    test('amount rules per payment count', () async {
      final d0 = DebtBalance.fromJson(_debt());
      expect(d0.validatePayment(90001), isNotNull);
      expect(d0.validatePayment(0), isNotNull);
      expect(d0.validatePayment(1), isNull);
      final d2 = DebtBalance.fromJson(
        _debt(paid: 60000, remaining: 30000, count: 2),
      );
      expect(d2.validatePayment(10000), isNotNull); // third must clear it
      expect(d2.validatePayment(30000), isNull);
      final d3 = DebtBalance.fromJson(
        _debt(paid: 90000, remaining: 0, count: 3),
      );
      expect(d3.validatePayment(1), isNotNull);
    });

    test(
      'a non-clearing third payment is refused locally: no request',
      () async {
        final net = _server(
          debts: [_debt(paid: 60000, remaining: 30000, count: 2)],
        );
        final c = await _loaded(net);
        expect(await _payDebt(c, amount: 10000), isFalse);
        expect(c.error, contains('phải trả hết'));
        expect(net.posts, isEmpty);
        expect(
          net.requests.where((r) => r.url.path.endsWith('/receiving-wallet')),
          isEmpty,
        );
        expect(await _payDebt(c, amount: 30000), isTrue);
      },
    );
  });

  group('loss, recovery and lookup', () {
    test('timeout: no automatic replay; explicit recovery resends the identical key and body', () async {
      var n = 0;
      final store = InMemoryMemberPaymentStore();
      final net = _server(
        pay: (r) async {
          n++;
          if (n == 1) throw TimeoutException('lost');
          return _json(
            _receiptFor(
              jsonDecode(r.body) as Map<String, dynamic>,
              debtId: 10,
              installment: 1,
            ),
          );
        },
      );
      final c = await _loaded(net, store: store);
      expect(await _payDebt(c, amount: 30000), isFalse);
      expect(c.pending.single.state, PaymentOpState.unresolved);
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(net.posts.length, 1);
      // a NEW payment (even a different amount) is refused while unresolved
      expect(await _payDebt(c, amount: 10000), isFalse);
      expect(net.posts.length, 1);
      await c.refresh(); // a refresh is not proof
      expect(c.pending, isNotEmpty);

      expect(await c.recoverPayment(c.pending.single.key), isTrue);
      expect(net.postBodies.length, 2);
      expect(net.postBodies[1], net.postBodies[0]);
      expect(c.pending, isEmpty);
      expect(c.lastReceipt?.amount, 30000);
      expect((await store.read(2)).ops, isEmpty);
    });

    test(
      'receipt lookup 404 stays unresolved; a matching receipt confirms',
      () async {
        var found = false;
        final net = _server(
          pay: (r) async => throw TimeoutException('lost'),
          byKey: (r) async => found
              ? _json(
                  _receiptFor(
                    {
                      'recipientUserId': 7,
                      'fromWalletId': 4,
                      'toWalletId': 19,
                      'amount': 30000,
                    },
                    debtId: 10,
                    installment: 1,
                  ),
                )
              : http.Response('{"message":"Payment receipt not found"}', 404),
        );
        final c = await _loaded(net);
        await _payDebt(c, amount: 30000);
        final key = c.pending.single.key;
        expect(await c.lookupPayment(key), isFalse);
        expect(c.pending.single.key, key);
        expect(c.error, contains('chưa chứng minh'));
        expect(net.posts.length, 1);
        found = true;
        expect(await c.lookupPayment(key), isTrue);
        expect(c.pending, isEmpty);
        expect(net.posts.length, 1); // lookup never POSTs
      },
    );

    test('a receipt for a DIFFERENT payment is never a confirmation', () async {
      final net = _server(
        pay: (r) async => _json(
          _receiptFor(
            {
              'recipientUserId': 7,
              'fromWalletId': 4,
              'toWalletId': 19,
              'amount': 1,
            },
            debtId: 10,
            installment: 1,
          ),
        ),
      );
      final c = await _loaded(net);
      expect(await _payDebt(c, amount: 30000), isFalse);
      expect(c.lastReceipt, isNull);
      expect(c.pending.single.state, PaymentOpState.unresolved);
    });
  });

  group('rejections and routing changes', () {
    test('routing 409 on the FIRST send is definitive: record removed, review again with a new key', () async {
      final store = InMemoryMemberPaymentStore();
      final net = _server(
        pay: (r) async => http.Response(
          '{"message":"Receiving wallet changed; review the destination again"}',
          409,
        ),
      );
      final c = await _loaded(net, store: store);
      expect(await _payDebt(c, amount: 30000), isFalse);
      expect(c.pending, isEmpty);
      expect((await store.read(2)).ops, isEmpty);
      expect(c.error, contains('xem lại'));
    });

    test(
      'key-conflict 409 is kept as a conflict: no replacement key, no resend',
      () async {
        final store = InMemoryMemberPaymentStore();
        final net = _server(
          pay: (r) async => http.Response(
            '{"message":"Request key already used with different payment details"}',
            409,
          ),
        );
        final c = await _loaded(net, store: store);
        expect(await _payDebt(c, amount: 30000), isFalse);
        final key = c.pending.single.key;
        expect(c.pending.single.state, PaymentOpState.conflict);
        expect((await store.read(2)).ops.single.state, PaymentOpState.conflict);
        expect(await c.recoverPayment(key), isFalse);
        expect(await _payDebt(c, amount: 30000), isFalse);
        expect(net.posts.length, 1);
        await c.acknowledgeConflict(key);
        expect(c.pending, isEmpty);
      },
    );

    test('a rejected RECOVERY keeps the intent (it does not prove the first send failed)', () async {
      var n = 0;
      final net = _server(
        pay: (r) async {
          n++;
          if (n == 1) throw TimeoutException('lost');
          return http.Response(
            '{"message":"Debt changed; reload before paying"}',
            409,
          );
        },
      );
      final c = await _loaded(net);
      await _payDebt(c, amount: 30000);
      final key = c.pending.single.key;
      expect(await c.recoverPayment(key), isFalse);
      expect(c.pending.single.key, key);
      expect(c.pending.single.state, PaymentOpState.unresolved);
      expect(await _payDebt(c, amount: 30000), isFalse);
      expect(net.posts.length, 2); // no third POST with a new key
    });

    test('receiving wallet: creditor PUT carries walletId + debt version, discards the review', () async {
      final net = _server(debts: [_debt(debtor: 3, creditor: 2)]);
      final c = await _loaded(net);
      expect(await c.setReceivingWallet(c.debts.single, 21), isTrue);
      final body = jsonDecode(net.puts.single.body) as Map<String, dynamic>;
      expect(body, {'walletId': 21, 'expectedVersion': 4});
      expect(c.preview, isNull);
    });

    test('stale receiving-wallet change (409) is reported; a debtor cannot change it', () async {
      final net = _Net((r) async {
        if (r.method == 'PUT') {
          return http.Response(
            '{"message":"Debt changed; reload before updating"}',
            409,
          );
        }
        if (r.url.path.endsWith('/debts/mine')) {
          return _json([_debt(debtor: 3, creditor: 2)]);
        }
        return _json([]);
      });
      final c = await _loaded(net);
      expect(await c.setReceivingWallet(c.debts.single, 21), isFalse);
      expect(c.error, contains('thay đổi'));
      final net2 = _server();
      final c2 = await _loaded(net2);
      expect(await c2.setReceivingWallet(c2.debts.single, 21), isFalse);
      expect(net2.puts, isEmpty);
    });

    test('routing change after review: a payment on a NEW preview carries the NEW version', () async {
      var routing = 'r1:2';
      final net = _Net((r) async {
        final p = r.url.path;
        if (_isPay(r)) {
          return _json(
            _receiptFor(
              jsonDecode(r.body) as Map<String, dynamic>,
              debtId: 10,
              installment: 1,
            ),
          );
        }
        if (p.endsWith('/debts/mine')) return _json([_debt()]);
        if (p.endsWith('/receiving-wallet')) {
          return _json(_dest(routing: routing));
        }
        return _json([]);
      });
      final c = await _loaded(net);
      final p1 = await c.prepareDebtPayment(
        debt: c.debts.single,
        fromWalletId: 4,
        fromWalletName: 'V',
        amount: 1000,
      );
      expect(p1!.routingVersion, 'r1:2');
      routing = 'r1:4'; // X -> Y -> X changes the version
      c.invalidatePreview();
      final p2 = await c.prepareDebtPayment(
        debt: c.debts.single,
        fromWalletId: 4,
        fromWalletName: 'V',
        amount: 1000,
      );
      expect(p2!.routingVersion, 'r1:4');
      await c.confirmPayment();
      expect(net.postBodies.single['expectedRoutingVersion'], 'r1:4');
    });
  });

  group('storage', () {
    test('a failed save sends NOTHING', () async {
      final store = InMemoryMemberPaymentStore()..failSaves = true;
      final net = _server();
      final c = await _loaded(net, store: store);
      expect(await _payDebt(c, amount: 1000), isFalse);
      expect(net.posts, isEmpty);
      expect(c.pending, isEmpty);
      expect(c.error, contains('chưa gửi'));
    });

    test('confirmed payment + failed cleanup: stays confirmed, blocks new payments, cleanup retried separately', () async {
      final store = InMemoryMemberPaymentStore()..failClears = true;
      final net = _server();
      final c = await _loaded(net, store: store);
      expect(await _payDebt(c, amount: 1000), isTrue);
      expect(c.lastReceipt, isNotNull);
      final key = c.pending.single.key;
      expect(c.pending.single.state, PaymentOpState.confirmed);
      expect(await c.recoverPayment(key), isFalse); // never sent again
      expect(await _payDebt(c, amount: 500), isFalse);
      expect(net.posts.length, 1);
      store.failClears = false;
      await c.retryCleanup(key);
      expect(c.pending, isEmpty);
      expect((await store.read(2)).ops, isEmpty);
    });

    test('restart: the stored intent returns, nothing is sent by restoring, recovery is identical', () async {
      ControlledPrefsStore.install();
      var failing = true;
      final net = _server(
        pay: (r) async {
          if (failing) throw TimeoutException('lost');
          return _json(
            _receiptFor(
              jsonDecode(r.body) as Map<String, dynamic>,
              debtId: 10,
              installment: 1,
            ),
          );
        },
      );
      final c1 = await _loaded(net, store: SharedPrefsMemberPaymentStore());
      await _payDebt(c1, amount: 30000);
      final original = net.postBodies.single;
      failing = false;
      final c2 = await _loaded(net, store: SharedPrefsMemberPaymentStore());
      expect(c2.pending.single.key, original['idempotencyKey']);
      expect(net.posts.length, 1);
      expect(await c2.recoverPayment(c2.pending.single.key), isTrue);
      expect(net.postBodies[1], original);
      final c3 = await _loaded(net, store: SharedPrefsMemberPaymentStore());
      expect(c3.pending, isEmpty);
    });

    test(
      'account switch: B never sees or sends A\'s intent; A gets it back',
      () async {
        ControlledPrefsStore.install();
        final net = _server(pay: (r) async => throw TimeoutException('lost'));
        final store = SharedPrefsMemberPaymentStore();
        final c = await _loaded(net, store: store);
        await _payDebt(c, amount: 30000);
        final key = c.pending.single.key;
        c.clear();
        c.activate();
        await c.loadAll(9);
        expect(c.pending, isEmpty);
        final posts = net.posts.length;
        expect(await c.recoverPayment(key), isFalse);
        expect(net.posts.length, posts);
        expect((await store.read(2)).ops, hasLength(1)); // A's record intact
        c.clear();
        c.activate();
        await c.loadAll(2);
        expect(c.pending.single.key, key);
      },
    );

    test('a late completion cannot touch the next account; A\'s own record is settled', () async {
      final gate = Completer<http.Response>();
      final store = InMemoryMemberPaymentStore();
      final net = _server(pay: (r) => gate.future);
      final c = await _loaded(net, store: store);
      final done = _payDebt(c, amount: 30000);
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(c.pending, isNotEmpty);
      c.clear();
      c.activate();
      await c.loadAll(9);
      gate.complete(
        _json(
          _receiptFor(
            {
              'recipientUserId': 7,
              'fromWalletId': 4,
              'toWalletId': 19,
              'amount': 30000,
            },
            debtId: 10,
            installment: 1,
          ),
        ),
      );
      await done;
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(c.currentUserId, 9);
      expect(c.lastReceipt, isNull);
      expect(c.pending, isEmpty);
      expect((await store.read(2)).ops, isEmpty); // settled under A's key
    });

    test('raw stored exponent / fractional / unsafe tokens are untrusted: zero requests, bytes kept', () async {
      for (final bad in [
        _raw(amount: '1e3'),
        _raw(amount: '40000.0'),
        _raw(amount: '9007199254740990.5'),
        _raw(amount: '9007199254740992'),
        _raw(debtVersion: '4.0'),
        _raw(user: '2.0'),
        _raw(from: '4e0'),
        '{not json',
      ]) {
        final prefs = ControlledPrefsStore.install();
        final k = 'flutter.member_payment_u2_mp-${'a' * 32}';
        await prefs.setValue('String', k, bad);
        final net = _server();
        final c = await _loaded(net, store: SharedPrefsMemberPaymentStore());
        expect(c.pending, isEmpty, reason: bad);
        expect(c.storageUnreadable, isTrue, reason: bad);
        expect(await _payDebt(c, amount: 1000), isFalse, reason: bad);
        expect(net.posts, isEmpty, reason: bad);
        final all = await prefs.getAll();
        expect(all[k], bad, reason: 'never repaired');
      }
      // a valid exact record (max-safe amount) is accepted with its own key
      final prefs = ControlledPrefsStore.install();
      await prefs.setValue(
        'String',
        'flutter.member_payment_u2_mp-${'a' * 32}',
        _raw(amount: '$maxSafe'),
      );
      final net = _server();
      final c = await _loaded(net, store: SharedPrefsMemberPaymentStore());
      expect(c.pending.single.amount, maxSafe);
      expect(c.pending.single.key, 'mp-${'a' * 32}');
    });
  });

  group('confirmed payments and refresh', () {
    test('success + failed refresh read: stays confirmed, no resubmit, GET-only retry', () async {
      var failReads = false;
      final net = _Net((r) async {
        final p = r.url.path;
        if (_isPay(r)) {
          failReads = true;
          return _json(
            _receiptFor(
              jsonDecode(r.body) as Map<String, dynamic>,
              debtId: 10,
              installment: 1,
            ),
          );
        }
        if (failReads &&
            (p.endsWith('/debts/mine') || p.endsWith('/wallet-transfers'))) {
          return http.Response('boom', 500);
        }
        if (p.endsWith('/debts/mine')) return _json([_debt()]);
        if (p.endsWith('/wallet-transfers')) return _json([]);
        if (p.endsWith('/receiving-wallet')) return _json(_dest());
        return _json([]);
      });
      var confirmedFor = 0;
      final c = await _loaded(net);
      c.onConfirmed = (u) => confirmedFor = u;
      expect(await _payDebt(c, amount: 30000), isTrue);
      expect(c.lastReceipt, isNotNull);
      expect(c.pending, isEmpty);
      expect(c.refreshError, isNotNull);
      expect(c.debts, isNotEmpty); // previous same-account data kept (stale)
      expect(confirmedFor, 2);
      failReads = false;
      final posts = net.posts.length;
      await c.refresh();
      expect(net.posts.length, posts); // refresh never writes
      expect(c.refreshError, isNull);
      expect(c.lastReceipt, isNotNull);
    });

    test(
      'a direct transfer is not a debt repayment and the debts are untouched',
      () async {
        final net = _server();
        final c = await _loaded(net);
        final before = c.debts.single.remainingAmount;
        final p = await c.prepareDirectTransfer(
          email: '  lan@example.com ',
          fromWalletId: 4,
          fromWalletName: 'V',
          amount: 5000,
        );
        expect(p!.debtId, isNull);
        expect(
          net.requests.any(
            (r) =>
                r.url.path.endsWith('/wallet-transfers/recipient') &&
                r.url.queryParameters['email'] == 'lan@example.com',
          ),
          isTrue,
        );
        expect(await c.confirmPayment(), isTrue);
        final b = net.postBodies.single;
        expect(b.containsKey('expectedDebtVersion'), isFalse);
        expect(net.posts.single.url.path.endsWith('/wallet-transfers'), isTrue);
        expect(c.lastReceipt?.isDebtPayment, isFalse);
        expect(c.lastReceipt?.debtId, isNull);
        expect(c.debts.single.remainingAmount, before);
        expect(c.debts.single.paymentCount, 0);
      },
    );

    test(
      'a direct transfer answered with a DEBT receipt is not a confirmation',
      () async {
        final net = _server(
          pay: (r) async => _json(
            _receiptFor(
              jsonDecode(r.body) as Map<String, dynamic>,
              debtId: 10,
              installment: 1,
            ),
          ),
        );
        final c = await _loaded(net);
        await c.prepareDirectTransfer(
          email: 'lan@example.com',
          fromWalletId: 4,
          fromWalletName: 'V',
          amount: 5000,
        );
        expect(await c.confirmPayment(), isFalse);
        expect(c.lastReceipt, isNull);
        expect(c.pending.single.state, PaymentOpState.unresolved);
      },
    );

    test('invalid recipient email sends nothing', () async {
      final net = _server();
      final c = await _loaded(net);
      for (final bad in ['', 'nam', 'a@b', 'a b@x.com']) {
        expect(
          await c.prepareDirectTransfer(
            email: bad,
            fromWalletId: 4,
            fromWalletName: 'V',
            amount: 5000,
          ),
          isNull,
        );
      }
      expect(
        net.requests.where((r) => r.url.path.contains('recipient')),
        isEmpty,
      );
    });

    test(
      'former member: own debts and history load without any event membership',
      () async {
        final net = _server(
          debts: [
            _debt(creditor: 2, debtor: 3, paid: 90000, remaining: 0, count: 1),
          ],
        );
        final c = await _loaded(net);
        expect(c.debts.single.isSettled, isTrue);
        await c.loadDebtPayments(10);
        expect(
          net.requests.any((r) => r.url.path.endsWith('/debts/10/payments')),
          isTrue,
        );
        expect(
          net.requests.where((r) => r.url.path.contains('/events/')),
          isEmpty,
        );
      },
    );
  });
}
