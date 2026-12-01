// FDI-BATCH-03: T03 member identity, T04 wallet metadata, T05 own-wallet
// transfer idempotency. Test-only HTTP stubs and dummy data; no network. Backend
// guarantees are SOURCE-based (clarification T06-B02); nothing here claims that
// a live backend replay was executed.
import 'dart:async';
import 'dart:convert';

import 'package:budget_buddy/core/services/api_client.dart';
import 'package:budget_buddy/data/local/transfer_operation_store.dart';
import 'package:budget_buddy/data/repos/api_trip_repo.dart';
import 'package:budget_buddy/data/repos/api_wallet_repo.dart';
import 'package:budget_buddy/domain/entities/trip.dart';
import 'package:budget_buddy/domain/entities/wallet.dart';
import 'package:budget_buddy/domain/entities/wallet_transfer_operation.dart';
import 'package:budget_buddy/features/trips/presentation/controllers/trip_controller.dart';
import 'package:budget_buddy/features/trips/presentation/widgets/add_trip_member_dialog.dart';
import 'package:budget_buddy/features/wallets/presentation/controllers/wallet_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:budget_buddy/features/auth/presentation/controllers/auth_controller.dart';
import 'package:budget_buddy/features/notifications/presentation/controllers/notification_controller.dart';
import 'package:budget_buddy/features/wallets/presentation/pages/wallets_page.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart' as http_testing;

import 'support/mock_auth_repo.dart';
import 'support/mock_notification_repo.dart';
import 'support/test_session.dart';
import 'support/controlled_prefs_store.dart';

const maxSafe = 9007199254740991;

class _Net {
  final List<http.Request> requests = [];
  final Future<http.Response> Function(http.Request) handler;
  _Net(this.handler);
  factory _Net.sync(http.Response Function(http.Request) h) =>
      _Net((r) async => h(r));
  late final ApiClient client = ApiClient(
    client: http_testing.MockClient((r) async {
      requests.add(r);
      return handler(r);
    }),
  );
  List<http.Request> get posts =>
      requests.where((r) => r.method == 'POST').toList();
  List<Map<String, dynamic>> get postBodies => posts
      .where((r) => r.url.path.endsWith('/wallets/transfer'))
      .map((r) => jsonDecode(r.body) as Map<String, dynamic>)
      .toList();
}

http.Response _json(Object? body, [int status = 200]) =>
    http.Response(jsonEncode(body), status);

Map<String, dynamic> _wallet(int id, [Map<String, dynamic>? o]) => {
  'id': id,
  'userId': 2,
  'name': 'W$id',
  'walletType': 'CASH',
  'balance': 100,
  'currency': 'VND',
  'linked': false,
  'defaultWallet': false,
  ...?o,
};

List<Map<String, dynamic>> _two() => [_wallet(1), _wallet(3)];

WalletController _ctrl(_Net net, {TransferOperationStore? store}) =>
    WalletController(ApiWalletRepo(client: net.client), store: store);

/// Loads the account's wallets first (a transfer needs the actor's real
/// wallets), then starts one transfer 1 -> 3.
Future<bool> _transfer(
  WalletController c, {
  int user = 2,
  int amount = 40000,
}) async {
  if (c.currentUserId != user) await c.loadWallets(user);
  return c.transfer(
    userId: user,
    fromWalletId: 1,
    toWalletId: 3,
    amount: amount,
  );
}

bool _isTransferPost(http.Request r) =>
    r.method == 'POST' && r.url.path.endsWith('/wallets/transfer');

void main() {
  // ===================================================================== T03
  group(
    'T03: member identity comes from the entered email or a real server id',
    () {
      test(
        'addMemberByEmail sends exactly the trimmed email (no id, no name)',
        () async {
          final net = _Net.sync((r) => http.Response('', 201));
          await ApiTripRepo(client: net.client)
              .addMemberByEmail(5, '  nam@example.com ');
          final body =
              jsonDecode(net.requests.single.body) as Map<String, dynamic>;
          expect(body, {'email': 'nam@example.com'});
          expect(net.requests.single.url.path.endsWith('/5/members'), isTrue);
        },
      );

      test('invalid emails send nothing', () async {
        final net = _Net.sync((r) => http.Response('', 201));
        final repo = ApiTripRepo(client: net.client);
        for (final bad in [
          '',
          '  ',
          'nam',
          'nam@',
          '@x.com',
          'a b@x.com',
          'a@b',
        ]) {
          await expectLater(
            repo.addMemberByEmail(5, bad),
            throwsArgumentError,
            reason: bad,
          );
        }
        expect(net.requests, isEmpty);
      });

      test('addMember by real id sends that id; non-positive/unsafe ids send nothing', () async {
        final net = _Net.sync((r) => http.Response('', 201));
        final repo = ApiTripRepo(client: net.client);
        await repo.addMember(5, const TripMember(userId: 88, name: 'x'));
        expect(jsonDecode(net.requests.single.body), {'userId': 88});
        for (final id in [0, -4]) {
          await expectLater(
            repo.addMember(5, TripMember(userId: id, name: 'x')),
            throwsArgumentError,
          );
        }
        expect(net.requests.length, 1);
      });

      Future<(TripController, _Net)> tripCtrl(
        http.Response Function(http.Request) members, {
        http.Response Function(http.Request)? post,
      }) async {
        final net = _Net.sync((r) {
          if (r.method == 'POST') {
            return (post ?? (_) => http.Response('', 201))(r);
          }
          if (r.url.path.endsWith('/members')) return members(r);
          if (r.url.path.endsWith('/budget')) {
            return _json({'totalLimit': null});
          }
          return _json([
            {
              'id': 5,
              'name': 'T',
              'createdBy': 2,
              'startDate': '2026-12-01',
              'endDate': '2026-12-02',
              'totalLimit': 1000,
              'members': [],
            },
          ]);
        });
        final c = TripController(ApiTripRepo(client: net.client));
        await c.load(2);
        return (c, net);
      }

      test('after a confirmed add, members are the SERVER list (nothing local is invented)', () async {
        final (c, net) = await tripCtrl(
          (r) => _json([
            {'userId': 2, 'name': 'Owner', 'isOwner': true},
            {'userId': 77, 'name': 'Server Name', 'email': 'nam@example.com'},
          ]),
        );
        expect(await c.addMemberByEmail(5, 'nam@example.com'), isTrue);
        expect(c.trips.single.members.map((m) => m.userId), [2, 77]);
        expect(c.trips.single.members.last.name, 'Server Name');
        expect(net.posts.length, 1);
      });

      test('a failed add (404/400) adds nobody and does not reload', () async {
        final (c, net) = await tripCtrl(
          (r) => _json([]),
          post: (_) => http.Response('{"code":"MEMBER_NOT_FOUND"}', 404),
        );
        final gets = net.requests.length;
        expect(await c.addMemberByEmail(5, 'nobody@example.com'), isFalse);
        expect(c.errorMessage, contains('Không tìm thấy'));
        expect(c.trips.single.members, isEmpty);
        expect(net.requests.length, gets + 1); // only the POST, no member GET
      });

      test('confirmed mutation + failed member reload: true, honest message, no fake member', () async {
        final (c, _) = await tripCtrl((r) => http.Response('boom', 500));
        expect(await c.addMemberByEmail(5, 'nam@example.com'), isTrue);
        expect(c.errorMessage, contains('chưa tải được'));
        expect(c.trips.single.members, isEmpty);
      });

      test('malformed member reload is not turned into members', () async {
        final (c, _) = await tripCtrl((r) => _json({'wrong': true}));
        expect(await c.addMemberByEmail(5, 'nam@example.com'), isTrue);
        expect(c.trips.single.members, isEmpty);
      });

      testWidgets('the dialog collects only an email and returns it trimmed', (
        tester,
      ) async {
        String? result = 'unset';
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (ctx) => Scaffold(
                body: TextButton(
                  onPressed: () async =>
                      result = await AddTripMemberDialog.show(ctx, 5),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        expect(find.byType(TextFormField), findsOneWidget); // no name field
        await tester.tap(find.text('Thêm vào nhóm'));
        await tester.pump();
        expect(find.text('Vui lòng nhập email'), findsOneWidget);
        await tester.enterText(find.byType(TextFormField), 'not-an-email');
        await tester.tap(find.text('Thêm vào nhóm'));
        await tester.pump();
        expect(find.text('Email không hợp lệ'), findsOneWidget);
        await tester.enterText(
          find.byType(TextFormField),
          '  nam@example.com ',
        );
        await tester.tap(find.text('Thêm vào nhóm'));
        await tester.pumpAndSettle();
        expect(result, 'nam@example.com');
      });
    },
  );

  // ===================================================================== T04
  group('T04: wallet metadata updates never carry the balance', () {
    test('PUT contains only the contracted metadata fields', () async {
      final net = _Net.sync(
        (r) => _json(_wallet(1, {'name': 'Renamed', 'defaultWallet': true})),
      );
      await ApiWalletRepo(client: net.client).updateWallet(
        const Wallet(
          id: 1,
          userId: 2,
          name: 'Renamed',
          walletType: 'E_WALLET',
          provider: 'MOMO',
          balance: 777,
          linked: true,
          maskedAccount: '0900',
          defaultWallet: true,
        ),
      );
      final req = net.requests.single;
      expect(req.method, 'PUT');
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      expect(body.keys.toSet(), {
        'name',
        'walletType',
        'provider',
        'maskedAccount',
        'defaultWallet',
      });
      for (final forbidden in [
        'balance',
        'currency',
        'linked',
        'id',
        'userId',
      ]) {
        expect(body.containsKey(forbidden), isFalse, reason: forbidden);
      }
    });

    test('opening balance is still sent on creation (zero allowed) and transfers are unchanged', () async {
      final net = _Net.sync((r) => _json(_wallet(1, {'balance': 0})));
      await ApiWalletRepo(client: net.client)
          .createWallet(const Wallet(userId: 2, name: 'New', balance: 0));
      expect(jsonDecode(net.requests.single.body)['balance'], 0);
      final t = _Net.sync((r) => _json(_two()));
      await ApiWalletRepo(client: t.client)
          .transfer(userId: 2, fromWalletId: 1, toWalletId: 3, amount: 5);
      expect(jsonDecode(t.requests.single.body)['amount'], 5);
    });

    test(
      'a changed balance cannot be saved or shown as confirmed (no request)',
      () async {
        final net = _Net.sync(
          (r) => r.method == 'GET' ? _json([_wallet(1)]) : _json(_wallet(1)),
        );
        final c = _ctrl(net);
        await c.loadWallets(2);
        final before = net.requests.length;
        final ok = await c.updateWallet(
          const Wallet(
            id: 1,
            userId: 2,
            name: 'W1',
            walletType: 'CASH',
            balance: 5000,
          ),
        );
        expect(ok, isFalse);
        expect(c.error, contains('số dư'));
        expect(net.requests.length, before);
        expect(c.wallets.single.balance, 100);
      },
    );

    test('an unchanged-balance metadata edit is sent and the list reloaded from the server', () async {
      final net = _Net.sync(
        (r) => r.method == 'GET'
            ? _json([
                _wallet(1, {'name': 'Renamed'}),
              ])
            : _json(_wallet(1, {'name': 'Renamed'})),
      );
      final c = _ctrl(net);
      expect(
        await c.updateWallet(
          const Wallet(
            id: 1,
            userId: 2,
            name: 'Renamed',
            walletType: 'CASH',
            balance: 100,
          ),
        ),
        isTrue,
      );
      expect(c.wallets.single.name, 'Renamed');
      expect(net.requests.map((r) => r.method), ['PUT', 'GET']);
    });
  });

  // ===================================================================== T05
  group('T05: operation record', () {
    test('keys are random, short enough and unique per intent', () {
      final a = WalletTransferOperation.create(
        userId: 2,
        fromWalletId: 1,
        toWalletId: 3,
        amount: 5,
      );
      final b = WalletTransferOperation.create(
        userId: 2,
        fromWalletId: 1,
        toWalletId: 3,
        amount: 5,
      );
      expect(a.key, isNot(b.key));
      expect(a.key.length, lessThanOrEqualTo(100));
      expect(RegExp(r'^wt-[0-9a-f]{32}$').hasMatch(a.key), isTrue);
    });

    test(
      'JSON round trip is exact; malformed records are rejected, not repaired',
      () {
        final op = WalletTransferOperation.create(
          userId: 2,
          fromWalletId: 1,
          toWalletId: 3,
          amount: maxSafe,
        );
        final back = WalletTransferOperation.fromJson(
          jsonDecode(jsonEncode(op.toJson())),
        );
        expect(
          [back!.key, back.amount, back.state],
          [op.key, maxSafe, TransferOpState.unresolved],
        );
        for (final tweak in <void Function(Map<String, dynamic>)>[
          (m) => m['amount'] = 0,
          (m) => m['amount'] = maxSafe + 1,
          (m) => m['amount'] = 1.5,
          (m) => m['userId'] = 0,
          (m) => m['key'] = '',
          (m) => m['key'] = 'x' * 101,
          (m) => m['key'] = 'bad key!',
          (m) => m['state'] = 'weird',
          (m) => m['v'] = 2,
          (m) => m.remove('toWalletId'),
        ]) {
          final j = Map<String, dynamic>.from(op.toJson());
          tweak(j);
          expect(WalletTransferOperation.fromJson(j), isNull);
        }
      },
    );

    test(
      'repository: key must be 1-100 characters; absent key sends no field',
      () async {
        final net = _Net.sync((r) => _json(_two()));
        final repo = ApiWalletRepo(client: net.client);
        for (final bad in ['', '  ', 'x' * 101]) {
          await expectLater(
            repo.transfer(
              userId: 2,
              fromWalletId: 1,
              toWalletId: 3,
              amount: 5,
              idempotencyKey: bad,
            ),
            throwsArgumentError,
          );
        }
        expect(net.requests, isEmpty);
        await repo.transfer(
          userId: 2,
          fromWalletId: 1,
          toWalletId: 3,
          amount: 5,
        );
        expect(
          jsonDecode(net.requests.single.body).containsKey('idempotencyKey'),
          isFalse,
        );
      },
    );
  });

  group('T05: transfer intent, persistence and recovery', () {
    test('one stable key per intent; exact integer payload; success clears the record', () async {
      final store = InMemoryTransferOperationStore();
      final net = _Net.sync(
        (r) => r.method == 'POST' ? _json(_two()) : _json(_two()),
      );
      final c = _ctrl(net, store: store);
      expect(await _transfer(c, amount: maxSafe), isTrue);
      final b = net.postBodies.single;
      expect(b['amount'], maxSafe);
      expect(b['amount'], isA<int>());
      expect([b['fromWalletId'], b['toWalletId']], [1, 3]);
      expect(b['idempotencyKey'], matches(RegExp(r'^wt-[0-9a-f]{32}$')));
      expect(c.pendingTransfer, isNull);
      expect(await store.load(2), isNull);
      // a NEW intent gets a different key
      expect(await _transfer(c), isTrue);
      expect(net.postBodies.last['idempotencyKey'], isNot(b['idempotencyKey']));
    });

    test('persistence failure produces zero requests', () async {
      final store = InMemoryTransferOperationStore()..failSaves = true;
      final net = _Net.sync((r) => _json(_two()));
      final c = _ctrl(net, store: store);
      expect(await _transfer(c), isFalse);
      expect(net.posts, isEmpty);
      expect(c.pendingTransfer, isNull);
      expect(c.error, contains('chưa gửi'));
    });

    test(
      'persistence failure with the real preferences store: zero requests',
      () async {
        final prefs = ControlledPrefsStore.install()..failWrites = true;
        final net = _Net.sync((r) => _json(_two()));
        final c = _ctrl(net, store: SharedPrefsTransferOperationStore());
        expect(await _transfer(c), isFalse);
        expect(net.posts, isEmpty);
        expect(prefs.started, isNotEmpty); // it did try to persist first
      },
    );

    test('invalid amounts create no intent and send nothing', () async {
      final net = _Net.sync((r) => _json(_two()));
      final c = _ctrl(net);
      for (final a in [0, -1, maxSafe + 1]) {
        expect(await _transfer(c, amount: a), isFalse);
      }
      expect(net.posts, isEmpty);
    });

    test(
      'concurrent confirmations create ONE intent and ONE request',
      () async {
        final gate = Completer<http.Response>();
        final net = _Net(
          (r) async => _isTransferPost(r) ? gate.future : _json(_two()),
        );
        final c = _ctrl(net);
        await c.loadWallets(2);
        final first = _transfer(c);
        final second = _transfer(c);
        final third = _transfer(c);
        expect(await second, isFalse);
        expect(await third, isFalse);
        await Future<void>.delayed(Duration.zero);
        gate.complete(_json(_two()));
        expect(await first, isTrue);
        expect(net.posts.length, 1);
      },
    );

    test('timeout: no automatic replay; explicit recovery resends the identical key and body', () async {
      var n = 0;
      final net = _Net((r) async {
        if (!_isTransferPost(r)) return _json(_two());
        n++;
        if (n == 1) throw TimeoutException('lost response');
        return _json(_two());
      });
      final store = InMemoryTransferOperationStore();
      final c = _ctrl(net, store: store);
      expect(await _transfer(c), isFalse);
      expect(c.pendingTransfer?.state, TransferOpState.unresolved);
      expect(c.error, contains('Xác nhận lại'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(net.postBodies.length, 1); // nothing replayed on its own
      await c.loadWallets(2); // a refresh is not proof
      expect(c.pendingTransfer, isNotNull);

      expect(await c.recoverTransfer(), isTrue);
      expect(net.postBodies.length, 2);
      expect(net.postBodies[1], net.postBodies[0]); // identical request
      expect(c.pendingTransfer, isNull);
      expect(await store.load(2), isNull);
    });

    test(
      'a new transfer is refused while an intent is unresolved (no fresh key)',
      () async {
        final net = _Net((r) async {
          if (_isTransferPost(r)) throw TimeoutException('x');
          return _json(_two());
        });
        final c = _ctrl(net);
        await _transfer(c);
        final key = net.postBodies.single['idempotencyKey'];
        expect(await _transfer(c, amount: 1), isFalse);
        expect(net.postBodies.length, 1);
        expect(c.pendingTransfer!.key, key);
      },
    );

    test('a malformed successful response remains uncertain', () async {
      for (final body in [
        _json({'wrong': true}),
        http.Response('<html>', 200),
        _json([_wallet(1)]),
      ]) {
        final net = _Net.sync((r) => _isTransferPost(r) ? body : _json(_two()));
        final c = _ctrl(net);
        expect(await _transfer(c), isFalse);
        expect(c.pendingTransfer?.state, TransferOpState.unresolved);
        expect(net.postBodies.length, 1);
      }
    });

    test('a valid replay response confirms the operation without a historical receipt', () async {
      var n = 0;
      final net = _Net((r) async {
        if (!_isTransferPost(r)) {
          return _json([
            _wallet(1, {'balance': 60}),
            _wallet(3, {'balance': 140}),
          ]);
        }
        n++;
        if (n == 1) return http.Response('boom', 502);
        return _json([
          _wallet(1, {'balance': 60}),
          _wallet(3, {'balance': 140}),
        ]); // replay: current balances
      });
      final c = _ctrl(net);
      await c.loadWallets(2);
      expect(await _transfer(c), isFalse); // 5xx: unknown
      expect(c.pendingTransfer, isNotNull);
      expect(await c.recoverTransfer(), isTrue);
      expect(c.pendingTransfer, isNull);
      expect(c.wallets.map((w) => w.balance), [
        60,
        140,
      ]); // current server state only
    });

    test('409 conflict: persisted, no replacement key, no automatic resend; acknowledgement is explicit', () async {
      final store = InMemoryTransferOperationStore();
      final net = _Net.sync(
        (r) => _isTransferPost(r)
            ? http.Response(
                '{"message":"Transfer request key was already used for another transfer"}',
                409,
              )
            : _json(_two()),
      );
      final c = _ctrl(net, store: store);
      await c.loadWallets(2);
      expect(await _transfer(c), isFalse);
      final key = c.pendingTransfer!.key;
      expect(c.pendingTransfer!.state, TransferOpState.conflict);
      expect((await store.load(2))!.state, TransferOpState.conflict);
      expect(await c.recoverTransfer(), isFalse); // refused, no request
      expect(await _transfer(c, amount: 1), isFalse);
      expect(net.postBodies.length, 1);
      expect(c.pendingTransfer!.key, key);
      await c.acknowledgeTransferConflict();
      expect(c.pendingTransfer, isNull);
      expect(await store.load(2), isNull);
    });

    test('400 is a definitive rejection (record cleared, a new intent may start); 404 on first send too', () async {
      for (final status in [400, 404]) {
        final store = InMemoryTransferOperationStore();
        final net = _Net.sync(
          (r) => _isTransferPost(r)
              ? http.Response('{"message":"x"}', status)
              : _json(_two()),
        );
        final c = _ctrl(net, store: store);
        expect(await _transfer(c), isFalse);
        expect(c.pendingTransfer, isNull, reason: '$status');
        expect(await store.load(2), isNull);
        expect(await _transfer(c), isFalse);
        final keys = net.postBodies.map((b) => b['idempotencyKey']).toSet();
        expect(
          keys.length,
          2,
          reason: 'a new intent after a definitive rejection',
        );
      }
    });

    test(
      '404 during RECOVERY stays unresolved (the original may have applied)',
      () async {
        var n = 0;
        final net = _Net((r) async {
          if (!_isTransferPost(r)) return _json(_two());
          n++;
          if (n == 1) throw TimeoutException('x');
          return http.Response('{"message":"Wallet not found"}', 404);
        });
        final c = _ctrl(net);
        await c.loadWallets(2);
        await _transfer(c);
        expect(await c.recoverTransfer(), isFalse);
        expect(c.pendingTransfer?.state, TransferOpState.unresolved);
      },
    );

    test(
      'the pending operation survives an application restart (durable store)',
      () async {
        ControlledPrefsStore.install();
        var failing = true;
        final net = _Net((r) async {
          if (_isTransferPost(r) && failing) throw TimeoutException('x');
          return _json(_two());
        });
        final c1 = _ctrl(net, store: SharedPrefsTransferOperationStore());
        await c1.loadWallets(2);
        await _transfer(c1);
        final original = net.postBodies.single;

        // "Restart": a new controller and a new store instance over the same storage.
        failing = false;
        final c2 = _ctrl(net, store: SharedPrefsTransferOperationStore());
        await c2.loadWallets(2);
        expect(c2.pendingTransfer, isNotNull);
        expect(c2.pendingTransfer!.key, original['idempotencyKey']);
        expect(c2.pendingTransfer!.amount, 40000);
        expect(net.postBodies.length, 1); // nothing sent by merely restoring
        expect(await c2.recoverTransfer(), isTrue);
        expect(net.postBodies[1], original); // identical request
        final c3 = _ctrl(net, store: SharedPrefsTransferOperationStore());
        await c3.loadWallets(2);
        expect(c3.pendingTransfer, isNull); // confirmed: cleared durably
      },
    );

    test('account switch: B never sees or dispatches A\'s pending transfer; A gets it back', () async {
      ControlledPrefsStore.install();
      final net = _Net((r) async {
        if (_isTransferPost(r)) throw TimeoutException('x');
        return _json(_two());
      });
      final store = SharedPrefsTransferOperationStore();
      final c = _ctrl(net, store: store);
      await c.loadWallets(2);
      await _transfer(c);
      expect(c.pendingTransfer?.userId, 2);

      c.clear(); // logout
      c.activate();
      await c.loadWallets(9); // account B
      expect(c.pendingTransfer, isNull);
      final posts = net.postBodies.length;
      expect(await c.recoverTransfer(), isFalse);
      expect(net.postBodies.length, posts); // nothing dispatched for A under B
      expect(await store.load(2), isNotNull); // A's record intact

      c.clear();
      c.activate();
      await c.loadWallets(2); // A returns
      expect(c.pendingTransfer?.userId, 2);
    });

    test('a late completion cannot touch a newer account\'s state; A\'s own record is settled', () async {
      final store = InMemoryTransferOperationStore();
      final gate = Completer<http.Response>();
      final net = _Net(
        (r) async => _isTransferPost(r) ? gate.future : _json(_two()),
      );
      final c = _ctrl(net, store: store);
      await c.loadWallets(2);
      final inFlight = _transfer(c);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(c.pendingTransfer, isNotNull);

      c.clear(); // A logs out while the request is in flight
      c.activate();
      await c.loadWallets(9); // B signs in
      final bWallets = c.wallets.length;
      gate.complete(_json(_two())); // A's late success
      expect(await inFlight, isTrue); // reported to its own caller only
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(c.currentUserId, 9);
      expect(c.pendingTransfer, isNull);
      expect(c.wallets.length, bWallets);
      expect(
        await store.load(2),
        isNull,
      ); // A's confirmed record was cleared under A's key
    });

    test(
      'a record owned by another account or a corrupt record is never restored',
      () async {
        final prefs = ControlledPrefsStore.install();
        final foreign = WalletTransferOperation.create(
          userId: 5,
          fromWalletId: 1,
          toWalletId: 3,
          amount: 10,
        );
        await prefs.setValue(
          'String',
          'flutter.${SharedPrefsTransferOperationStore.keyFor(2)}',
          jsonEncode(foreign.toJson()),
        );
        final store = SharedPrefsTransferOperationStore();
        expect(
          await store.load(2),
          isNull,
        ); // stored under user 2's key but owned by 5
        await prefs.setValue(
          'String',
          'flutter.${SharedPrefsTransferOperationStore.keyFor(3)}',
          '{not json',
        );
        expect(await store.load(3), isNull);
      },
    );
  });

  // ------------------------------------------------------------ widgets (T04/T05)
  group('wallet page: pending transfer panel and read-only balance', () {
    Future<(_Net, WalletController)> pumpPage(
      WidgetTester tester,
      _Net net, {
      WalletController? ctrl,
    }) async {
      SharedPreferences.setMockInitialValues({});
      await tester.binding.setSurfaceSize(const Size(390, 1100));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final auth = AuthController(MockAuthRepo());
      unawaited(auth.login(seededEmail, seededPassword));
      await tester.pump(const Duration(milliseconds: 900));
      final wallets = ctrl ?? _ctrl(net);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthController>.value(value: auth),
            ChangeNotifierProvider<WalletController>.value(value: wallets),
            ChangeNotifierProvider(
              create: (_) => NotificationController(MockNotificationRepo()),
            ),
          ],
          child: const MaterialApp(home: WalletsPage()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 800));
      return (net, wallets);
    }

    testWidgets(
      'an unresolved transfer shows a recovery panel; recovery resends the same request',
      (tester) async {
        var n = 0;
        final net = _Net((r) async {
          if (_isTransferPost(r)) {
            n++;
            if (n == 1) throw TimeoutException('x');
          }
          return _json([
            _wallet(1, {'userId': 1}),
            _wallet(3, {'userId': 1}),
          ]);
        });
        final (_, c) = await pumpPage(tester, net);
        await c.loadWallets(1);
        await tester.runAsync(
          () => c.transfer(
            userId: 1,
            fromWalletId: 1,
            toWalletId: 3,
            amount: 5000,
          ),
        );
        await tester.pump();
        expect(
          find.byKey(const ValueKey('pending_transfer_panel')),
          findsOneWidget,
        );
        expect(find.text('Xác nhận lại'), findsOneWidget);
        expect(
          find.textContaining('wt-'),
          findsNothing,
        ); // internal key never shown
        await tester.runAsync(() async {
          await tester.tap(find.text('Xác nhận lại'));
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        await tester.pump();
        expect(net.postBodies.length, 2);
        expect(net.postBodies[1], net.postBodies[0]);
        expect(
          find.byKey(const ValueKey('pending_transfer_panel')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'the edit dialog shows the balance read-only and the saved PUT omits it',
      (tester) async {
        final net = _Net.sync(
          (r) => r.method == 'PUT'
              ? _json(_wallet(1, {'userId': 1, 'name': 'Renamed'}))
              : _json([
                  _wallet(1, {'userId': 1}),
                  _wallet(3, {'userId': 1}),
                ]),
        );
        final (_, c) = await pumpPage(tester, net);
        await tester.runAsync(() => c.loadWallets(1));
        await tester.pump();
        await tester.tap(find.text('Chỉnh sửa'));
        await tester.pump(const Duration(milliseconds: 500));
        final balance = find.widgetWithText(
          TextField,
          'Số dư (do hệ thống quản lý, không chỉnh sửa)',
        );
        expect(balance, findsOneWidget);
        expect(tester.widget<TextField>(balance).enabled, isFalse);
        await tester.runAsync(() async {
          await tester.tap(find.text('Lưu'));
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        await tester.pump(const Duration(milliseconds: 300));
        final put = net.requests.where((r) => r.method == 'PUT').single;
        expect(jsonDecode(put.body).containsKey('balance'), isFalse);
      },
    );
  });

  // =============================================== FINAL P1: B03-R1 ... B03-R5
  group('P1 (B03-R1..R5): counterexample regressions', () {
    String rawRecord({
      String amount = '40000',
      String from = '1',
      String to = '3',
    }) =>
        '{"v":1,"key":"wt-${'a' * 32}","userId":2,"fromWalletId":$from,'
        '"toWalletId":$to,"amount":$amount,"createdAtMs":1,"state":"unresolved"}';

    test(
      'R1: recovery 400 keeps the record; no replacement key is ever minted',
      () async {
        var n = 0;
        final store = InMemoryTransferOperationStore();
        final net = _Net((r) async {
          if (!_isTransferPost(r)) return _json(_two());
          n++;
          if (n == 1) throw TimeoutException('lost');
          return http.Response(
            '{"message":"Wallet currencies must match"}',
            400,
          );
        });
        final c = _ctrl(net, store: store);
        expect(await _transfer(c), isFalse);
        final original = net.postBodies.single;
        expect(await c.recoverTransfer(), isFalse); // recovery -> 400
        expect(c.pendingTransfer?.state, TransferOpState.unresolved);
        expect((await store.load(2))?.key, original['idempotencyKey']);
        expect(c.error, isNot(contains('không được thực hiện.')));
        // a NEW transfer is refused (no third POST, no new key) ...
        expect(await _transfer(c, amount: 7), isFalse);
        expect(net.postBodies.length, 2);
        // ... and another explicit recovery resends the ORIGINAL request
        expect(await c.recoverTransfer(), isFalse);
        expect(net.postBodies.length, 3);
        for (final b in net.postBodies) {
          expect(b, original);
        }
      },
    );

    test(
      'R1: recovery 404 keeps the record (storage and request count)',
      () async {
        var n = 0;
        final store = InMemoryTransferOperationStore();
        final net = _Net((r) async {
          if (!_isTransferPost(r)) return _json(_two());
          n++;
          if (n == 1) throw TimeoutException('lost');
          return http.Response('{"message":"Wallet not found"}', 404);
        });
        final c = _ctrl(net, store: store);
        await _transfer(c);
        expect(await c.recoverTransfer(), isFalse);
        expect(await store.load(2), isNotNull);
        expect(net.postBodies.length, 2);
      },
    );

    test('R2: a transfer cannot overtake a slow restoration; the stored intent is kept', () async {
      final store = _HeldReadStore();
      final old = WalletTransferOperation.create(
        userId: 2,
        fromWalletId: 1,
        toWalletId: 3,
        amount: 123,
      );
      await store.save(old);
      final net = _Net.sync((r) => _json(_two()));
      final c = _ctrl(net, store: store);
      store.readGate = Completer<void>();
      final load = c.loadWallets(2);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(c.wallets, isNotEmpty); // wallets are viewable meanwhile
      final t = c.transfer(
        userId: 2,
        fromWalletId: 1,
        toWalletId: 3,
        amount: 5,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(net.posts, isEmpty); // nothing sent while restoration is pending
      store.readGate!.complete();
      expect(await t, isFalse);
      await load;
      expect(net.posts, isEmpty);
      expect(c.pendingTransfer?.key, old.key);
      expect((await store.load(2))?.key, old.key); // not overwritten
    });

    test(
      'R2: a failed restoration blocks new transfers and never overwrites',
      () async {
        final store = InMemoryTransferOperationStore()..unreadable = true;
        final net = _Net.sync((r) => _json(_two()));
        final c = _ctrl(net, store: store);
        await c.loadWallets(2);
        expect(c.transferStorageUnreadable, isTrue);
        expect(c.wallets, isNotEmpty); // viewing still works
        expect(await _transfer(c), isFalse);
        expect(net.posts, isEmpty);
      },
    );

    test('R2: the store refuses create over any stored record and a late old update', () async {
      for (final store in <TransferOperationStore>[
        InMemoryTransferOperationStore(),
        SharedPrefsTransferOperationStore(),
      ]) {
        ControlledPrefsStore.install();
        final a = WalletTransferOperation.create(
          userId: 2,
          fromWalletId: 1,
          toWalletId: 3,
          amount: 1,
        );
        final b = WalletTransferOperation.create(
          userId: 2,
          fromWalletId: 1,
          toWalletId: 3,
          amount: 2,
        );
        expect(await store.create(a), TransferCreate.created);
        expect(await store.create(b), TransferCreate.exists);
        expect(await store.clear(2, a.key), isTrue);
        expect(await store.create(b), TransferCreate.created);
        // a delayed conflict update of the OLD operation must not replace B
        expect(
          await store.update(a.withState(TransferOpState.conflict)),
          isFalse,
        );
        expect((await store.load(2))?.key, b.key);
        expect((await store.load(2))?.state, TransferOpState.unresolved);
        // ... and a delayed old cleanup must not delete B
        expect(await store.clear(2, a.key), isTrue);
        expect((await store.load(2))?.key, b.key);
      }
    });

    test(
      'R2: an untrusted stored record is never overwritten by a new intent',
      () async {
        final prefs = ControlledPrefsStore.install();
        const k = 'flutter.wallet_transfer_pending_user_2';
        await prefs.setValue('String', k, '{not json');
        final store = SharedPrefsTransferOperationStore();
        final op = WalletTransferOperation.create(
          userId: 2,
          fromWalletId: 1,
          toWalletId: 3,
          amount: 1,
        );
        expect((await store.read(2)).status, TransferLoadStatus.unreadable);
        expect(await store.create(op), TransferCreate.exists);
        final net = _Net.sync((r) => _json(_two()));
        final c = _ctrl(net, store: store);
        await c.loadWallets(2);
        expect(await _transfer(c), isFalse);
        expect(net.posts, isEmpty);
        final all = await prefs.getAll();
        expect(all[k], '{not json'); // byte-identical
      },
    );

    test('R3: owner, wallet identity and selection are validated before any persistence or request', () async {
      final store = InMemoryTransferOperationStore();
      final net = _Net.sync((r) => _json(_two()));
      final c = _ctrl(net, store: store);
      await c.loadWallets(2);
      Future<bool> t(int user, int from, int to) => c.transfer(
        userId: user,
        fromWalletId: from,
        toWalletId: to,
        amount: 5,
      );
      expect(await t(9, 1, 3), isFalse); // stale caller owner
      expect(await t(2, 1, 1), isFalse); // same wallet
      expect(await t(2, 0, 3), isFalse);
      expect(await t(2, 1, -3), isFalse);
      expect(await t(2, 1, maxSafe + 1), isFalse);
      expect(await t(2, 1, 99), isFalse); // not one of the actor's wallets
      expect(await t(2, 98, 3), isFalse);
      expect(net.posts, isEmpty);
      expect(await store.load(2), isNull);
      expect(await store.load(9), isNull);
      expect(c.pendingTransfer, isNull);
      // no actor at all
      final idle = _ctrl(net);
      expect(
        await idle.transfer(
          userId: 2,
          fromWalletId: 1,
          toWalletId: 3,
          amount: 5,
        ),
        isFalse,
      );
      expect(net.posts, isEmpty);
      // repository bypass guard
      await expectLater(
        ApiWalletRepo(client: net.client)
            .transfer(userId: 2, fromWalletId: 3, toWalletId: 3, amount: 5),
        throwsArgumentError,
      );
      expect(net.posts, isEmpty);
    });

    test('R3: departure during persistence dispatches nothing and removes the unsent record', () async {
      final store = _HeldCreateStore();
      final net = _Net.sync((r) => _json(_two()));
      final c = _ctrl(net, store: store);
      await c.loadWallets(2);
      store.createGate = Completer<void>();
      final t = c.transfer(
        userId: 2,
        fromWalletId: 1,
        toWalletId: 3,
        amount: 5,
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));
      c.clear();
      store.createGate!.complete();
      expect(await t, isFalse);
      expect(net.posts, isEmpty);
      expect(await store.load(2), isNull);
    });

    test('R5: stored exponent / fractional / unsafe numeric tokens are untrusted, never dispatched', () async {
      for (final bad in [
        rawRecord(amount: '1e3'),
        rawRecord(amount: '40000.0'),
        rawRecord(amount: '9007199254740990.5'),
        rawRecord(amount: '9007199254740992'),
        rawRecord(from: '1e0'),
        rawRecord(to: '3.0'),
        rawRecord(to: '1'), // same wallet
      ]) {
        final prefs = ControlledPrefsStore.install();
        const k = 'flutter.wallet_transfer_pending_user_2';
        await prefs.setValue('String', k, bad);
        final net = _Net.sync((r) => _json(_two()));
        final c = _ctrl(net, store: SharedPrefsTransferOperationStore());
        await c.loadWallets(2);
        expect(c.pendingTransfer, isNull, reason: bad);
        expect(c.transferStorageUnreadable, isTrue, reason: bad);
        expect(await c.recoverTransfer(), isFalse);
        expect(await _transfer(c), isFalse);
        expect(net.posts, isEmpty, reason: bad);
        final all = await prefs.getAll();
        expect(all[k], bad, reason: 'never repaired');
      }
      // the valid exact record is accepted and keeps its original key
      final prefs = ControlledPrefsStore.install();
      await prefs.setValue(
        'String',
        'flutter.wallet_transfer_pending_user_2',
        rawRecord(amount: '9007199254740991'),
      );
      final net = _Net.sync((r) => _json(_two()));
      final c = _ctrl(net, store: SharedPrefsTransferOperationStore());
      await c.loadWallets(2);
      expect(c.pendingTransfer?.amount, maxSafe);
      expect(c.pendingTransfer?.key, 'wt-${'a' * 32}');
    });

    test('confirmed transfer + failed record removal: stays confirmed, terminal marker, cleanup retried separately', () async {
      final store = InMemoryTransferOperationStore()..failClears = true;
      final net = _Net.sync((r) => _json(_two()));
      final c = _ctrl(net, store: store);
      expect(await _transfer(c), isTrue); // money outcome is confirmed
      expect(c.pendingTransfer?.state, TransferOpState.confirmed);
      expect((await store.load(2))?.state, TransferOpState.confirmed);
      expect(await c.recoverTransfer(), isFalse); // never dispatched again
      expect(await _transfer(c, amount: 9), isFalse); // blocked, no new key
      expect(net.postBodies.length, 1);
      store.failClears = false;
      await c.retryTransferCleanup();
      expect(c.pendingTransfer, isNull);
      expect(await store.load(2), isNull);
      expect(net.postBodies.length, 1);
    });

    Map<String, dynamic> tripJson(int user) => {
      'id': 5,
      'name': 'Shared event $user',
      'createdBy': user,
      'startDate': '2026-12-01',
      'endDate': '2026-12-02',
      'totalLimit': 1000,
      'members': [],
    };

    test("R4: a late membership success cannot overwrite the next account's members", () async {
      final gate = Completer<http.Response>();
      var membersGets = 0;
      var user = 2;
      final net = _Net((r) async {
        if (r.method == 'POST') return http.Response('', 201);
        if (r.url.path.endsWith('/members')) {
          membersGets++;
          if (membersGets == 1) return gate.future;
          return _json([]);
        }
        if (r.url.path.endsWith('/budget')) return _json({'totalLimit': null});
        return _json([tripJson(user)]);
      });
      final c = TripController(ApiTripRepo(client: net.client));
      await c.load(2);
      final add = c.addMemberByEmail(5, 'a@example.com');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      c.clear();
      user = 9;
      await c.load(9);
      gate.complete(
        _json([
          {'userId': 77, 'name': 'Old A member'},
        ]),
      );
      expect(await add, isTrue); // reported to its own caller
      expect(c.currentUserId, 9);
      expect(c.trips.single.members, isEmpty);
      expect(c.errorMessage, isNull);
    });

    test('R4: a late membership ERROR does not notify or write into the next account', () async {
      final gate = Completer<http.Response>();
      var user = 2;
      final net = _Net((r) async {
        if (r.method == 'POST') return gate.future;
        return _json([tripJson(user)]);
      });
      final c = TripController(ApiTripRepo(client: net.client));
      await c.load(2);
      final add = c.addMemberByEmail(5, 'a@example.com');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      c.clear();
      user = 9;
      await c.load(9);
      gate.complete(http.Response('{"message":"nope"}', 404));
      expect(await add, isFalse);
      expect(c.errorMessage, isNull);
    });

    test('R4: a same-account refresh during the add does NOT discard its confirmed result', () async {
      final gate = Completer<http.Response>();
      var membersGets = 0;
      final net = _Net((r) async {
        if (r.method == 'POST') return http.Response('', 201);
        if (r.url.path.endsWith('/members')) {
          membersGets++;
          if (membersGets == 1) return gate.future;
          return _json([]);
        }
        if (r.url.path.endsWith('/budget')) return _json({'totalLimit': null});
        return _json([tripJson(2)]);
      });
      final c = TripController(ApiTripRepo(client: net.client));
      await c.load(2);
      final add = c.addMemberByEmail(5, 'a@example.com');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await c.refresh(); // same account
      gate.complete(
        _json([
          {'userId': 77, 'name': 'New'},
        ]),
      );
      expect(await add, isTrue);
      expect(c.trips.single.members.map((m) => m.userId), [77]);
    });

    test('an add whose response is lost is reported as uncertain, not as a failure to add', () async {
      final net = _Net((r) async {
        if (r.method == 'POST') throw TimeoutException('lost');
        return _json([tripJson(2)]);
      });
      final c = TripController(ApiTripRepo(client: net.client));
      await c.load(2);
      expect(await c.addMemberByEmail(5, 'a@example.com'), isFalse);
      expect(c.errorMessage, contains('Chưa xác định'));
      expect(net.posts.length, 1); // never repeated automatically
    });
  });
}

class _HeldReadStore extends InMemoryTransferOperationStore {
  Completer<void>? readGate;
  @override
  Future<TransferLoad> read(int userId) async {
    final g = readGate;
    if (g != null) await g.future;
    return super.read(userId);
  }
}

class _HeldCreateStore extends InMemoryTransferOperationStore {
  Completer<void>? createGate;
  @override
  Future<TransferCreate> create(WalletTransferOperation op) async {
    final r = await super.create(op);
    final g = createGate;
    if (g != null) await g.future;
    return r;
  }
}
