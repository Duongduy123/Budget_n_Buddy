// FDI-BATCH-02.1: closure of the confirmed Batch-02 review findings.
// Test-only HTTP stubs and dummy data; no network. Each group reproduces the
// unsafe behavior the review diagnostics demonstrated.
import 'dart:convert';

import 'package:budget_buddy/core/services/api_client.dart';
import 'package:budget_buddy/core/utils/api_fields.dart';
import 'package:budget_buddy/data/repos/api_auth_repo.dart';
import 'package:budget_buddy/data/repos/api_budget_repo.dart';
import 'package:budget_buddy/data/repos/api_template_repo.dart';
import 'package:budget_buddy/data/repos/api_transaction_repo.dart';
import 'package:budget_buddy/data/repos/api_trip_repo.dart';
import 'package:budget_buddy/data/repos/api_wallet_repo.dart';
import 'package:budget_buddy/domain/entities/budget.dart';
import 'package:budget_buddy/domain/entities/transaction.dart';
import 'package:budget_buddy/domain/entities/trip.dart';
import 'package:budget_buddy/domain/entities/user.dart';
import 'package:budget_buddy/domain/usecases/transaction_usecases.dart';
import 'package:budget_buddy/features/templates/presentation/controllers/template_controller.dart';
import 'package:budget_buddy/features/transactions/presentation/controllers/transaction_controller.dart';
import 'package:budget_buddy/features/wallets/presentation/controllers/wallet_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart' as http_testing;

const maxSafe = 9007199254740991;

class _Net {
  final List<http.Request> requests = [];
  final http.Response Function(http.Request) handler;
  _Net(this.handler);
  late final ApiClient client = ApiClient(
    client: http_testing.MockClient((r) async {
      requests.add(r);
      return handler(r);
    }),
  );
  int posts() => requests.where((r) => r.method == 'POST').length;
}

http.Response _json(Object? body, [int status = 200]) =>
    http.Response(jsonEncode(body), status);

Map<String, dynamic> _tx([Map<String, dynamic>? o]) => {
  'id': 1,
  'userId': 2,
  'categoryId': 3,
  'amount': 50000,
  'date': '2026-12-01T09:30:00',
  ...?o,
};
Map<String, dynamic> _wallet(int id, [Map<String, dynamic>? o]) => {
  'id': id,
  'userId': 2,
  'name': 'W',
  'walletType': 'CASH',
  'balance': 100,
  'currency': 'VND',
  'linked': false,
  'defaultWallet': false,
  ...?o,
};

final Matcher dataError = throwsA(isA<ApiDataException>());

Transaction _newTx() => Transaction(
  userId: 2,
  categoryId: 3,
  amount: 100,
  date: DateTime(2026, 12, 1),
  title: 'dummy',
);

TransactionController _txCtrl(_Net net) {
  final repo = ApiTransactionRepo(client: net.client);
  return TransactionController(
    GetTransactions(repo),
    AddTransaction(repo),
    UpdateTransaction(repo),
    DeleteTransaction(repo),
    SearchAndFilterTransactions(),
  );
}

Future<bool> _addTx(TransactionController c) => c.addTransaction(
  userId: 2,
  categoryId: 3,
  amount: 100,
  date: DateTime(2026, 12, 1),
  title: 'dummy',
);

void main() {
  // F1: impossible calendar dates are rejected, never normalized.
  group('F1: calendar dates are validated, not normalized', () {
    test('impossible dates and clock values are data errors', () {
      for (final d in [
        '2026-02-30',
        '2026-02-29',
        '2026-13-01',
        '2026-00-10',
        '2026-12-32',
        '2026-12-00',
        '2026-04-31',
        '2026-12-01T24:00:00',
        '2026-12-01T10:60:00',
        '2026-12-01T10:00:61',
        '2026-1-1',
        '20261201',
        'x',
        '',
      ]) {
        expect(() => ApiFields.date({'d': d}, 'd'), dataError, reason: d);
      }
    });

    test('real dates and timestamps are accepted exactly', () {
      expect(ApiFields.date({'d': '2024-02-29'}, 'd'), DateTime(2024, 2, 29));
      expect(ApiFields.date({'d': '2026-12-31'}, 'd'), DateTime(2026, 12, 31));
      final dt = ApiFields.date({'d': '2026-12-01T09:30:00'}, 'd');
      expect(
        [dt.year, dt.month, dt.day, dt.hour, dt.minute],
        [2026, 12, 1, 9, 30],
      );
    });

    test(
      'a transaction with 2026-02-30 is not accepted as 2026-03-02',
      () async {
        final net = _Net(
          (r) => _json([
            _tx({'date': '2026-02-30'}),
          ]),
        );
        await expectLater(
          ApiTransactionRepo(client: net.client).getTransactions(2),
          dataError,
        );
      },
    );

    test('event dates use the same calendar check', () async {
      final net = _Net(
        (r) => r.url.path.endsWith('/budget')
            ? _json({'totalLimit': null})
            : _json([
                {
                  'id': 5,
                  'name': 'T',
                  'createdBy': 2,
                  'startDate': '2026-02-30',
                  'endDate': '2026-03-03',
                  'members': [],
                },
              ]),
      );
      await expectLater(
        ApiTripRepo(client: net.client).getTrips(2),
        throwsA(isA<FormatException>()),
      );
    });
  });

  // F2: identities are bounded by the exact integer range.
  group('F2: unsafe identities are rejected', () {
    test(
      'ids above 9007199254740991 are data errors; the maximum is accepted',
      () {
        expect(ApiFields.id({'id': maxSafe}, 'id'), maxSafe);
        for (final v in [maxSafe + 1, maxSafe + 3, 9007199254740992]) {
          expect(() => ApiFields.id({'id': v}, 'id'), dataError, reason: '$v');
          expect(() => ApiFields.optionalId({'id': v}, 'id'), dataError);
        }
      },
    );

    test('an unsafe wallet owner or transaction id fails the read', () async {
      final wallets = ApiWalletRepo(
        client: _Net(
          (r) => _json([
            _wallet(1, {'userId': 9007199254740992}),
          ]),
        ).client,
      );
      await expectLater(wallets.getWallets(2), dataError);
      final txs = ApiTransactionRepo(
        client: _Net(
          (r) => _json([
            _tx({'id': 9007199254740992}),
          ]),
        ).client,
      );
      await expectLater(txs.getTransactions(2), dataError);
    });
  });

  // F3: malformed profile object keeps the unknown-write classification.
  group('F3: profile response errors are unknown write outcomes', () {
    final user = User(id: 2, name: 'A', email: 'a@x');
    for (final body in <Object>[
      {'id': 0},
      {'id': '2'},
      {'id': 9007199254740992},
      {'name': 'no id'},
      {'id': 2, 'createdAt': 'bad'},
    ]) {
      test('body $body', () async {
        final net = _Net((r) => _json(body));
        Object? caught;
        try {
          await ApiAuthRepo(client: net.client).updateProfile(user);
        } catch (e) {
          caught = e;
        }
        expect(caught, isA<ApiDataException>());
        expect((caught as ApiDataException).writeOutcomeUnknown, isTrue);
        expect(net.requests.length, 1);
      });
    }
  });

  // F4: unknown write outcome is not a retryable failure.
  group('F4: unknown outcome is contained (no second submission)', () {
    test('transaction: malformed 201 -> unknown message, second submit sends no POST', () async {
      var reload = false;
      final net = _Net((r) {
        if (r.method == 'POST') return _json({'amount': 100}, 201);
        reload = true;
        return _json([]);
      });
      final c = _txCtrl(net);
      expect(await _addTx(c), isFalse);
      expect(c.writeOutcomeUnknown, isTrue);
      expect(c.errorMessage, contains('chưa xác định'));
      expect(c.errorMessage, isNot(contains('Vui lòng thử lại')));
      expect(c.allTransactions, isEmpty); // nothing fabricated or added
      expect(c.isSubmitting, isFalse);

      expect(await _addTx(c), isFalse); // the repeat is refused
      expect(net.posts(), 1); // exactly one POST
      expect(c.errorMessage, contains('xác nhận'));

      // Final delivery P2: a later GET does NOT decide the unknown outcome (a
      // similar row proves nothing); only the user's explicit acknowledgement
      // after inspecting the list allows a NEW, separately reviewed submission.
      await c.loadTransactions(2);
      expect(reload, isTrue);
      expect(c.writeOutcomeUnknown, isTrue);
      expect(await _addTx(c), isFalse);
      expect(net.posts(), 1);
      c.acknowledgeUnknownWrite();
      expect(c.writeOutcomeUnknown, isFalse);
    });

    test(
      'transaction: a confirmed HTTP failure stays a plain, retryable failure',
      () async {
        final net = _Net((r) => http.Response('{"message":"bad"}', 400));
        final c = _txCtrl(net);
        expect(await _addTx(c), isFalse);
        expect(c.writeOutcomeUnknown, isFalse);
        expect(c.errorMessage, contains('Vui lòng thử lại'));
        expect(await _addTx(c), isFalse);
        expect(net.posts(), 2); // a definite failure may be retried
      },
    );

    test('wallet transfer: an unresolved intent blocks a NEW transfer even after a reload (T05); recovery reuses the original request', () async {
      final net = _Net(
        (r) => r.method == 'POST'
            ? _json({'wrong': true})
            : _json([_wallet(1), _wallet(3)]),
      );
      final c = WalletController(ApiWalletRepo(client: net.client));
      await c.loadWallets(2);
      expect(
        await c.transfer(
          userId: 2,
          fromWalletId: 1,
          toWalletId: 3,
          amount: 100,
        ),
        isFalse,
      );
      expect(c.error, contains('chưa xác định'));
      expect(
        await c.transfer(
          userId: 2,
          fromWalletId: 1,
          toWalletId: 3,
          amount: 100,
        ),
        isFalse,
      );
      expect(net.posts(), 1); // the repeat never reached the network
      await c.loadWallets(2); // a reload is not proof of the outcome
      expect(c.pendingTransfer, isNotNull);
      expect(
        await c.transfer(
          userId: 2,
          fromWalletId: 1,
          toWalletId: 3,
          amount: 100,
        ),
        isFalse,
      );
      expect(net.posts(), 1); // still no NEW intent
      final key = jsonDecode(
        net.requests.firstWhere((r) => r.method == 'POST').body,
      )['idempotencyKey'];
      expect(await c.recoverTransfer(), isFalse); // still malformed: unresolved
      expect(net.posts(), 2);
      final bodies = net.requests
          .where((r) => r.method == 'POST')
          .map((r) => r.body)
          .toSet();
      expect(bodies.length, 1); // identical body and key resent
      expect(jsonDecode(bodies.single)['idempotencyKey'], key);
    });

    test(
      'template create: unknown outcome blocks a repeat until a reload',
      () async {
        final net = _Net(
          (r) => r.method == 'POST' ? _json({'name': 'no id'}) : _json([]),
        );
        final c = TemplateController(ApiTemplateRepo(client: net.client));
        expect(await c.addCustomTemplate(name: 'n', categoryId: 3), isFalse);
        expect(c.errorMessage, contains('chưa xác định'));
        expect(await c.addCustomTemplate(name: 'n', categoryId: 3), isFalse);
        expect(net.posts(), 1);
      },
    );
  });

  // F5: event submissions are guarded before the first request.
  group('F5: event limits are exact before any request', () {
    Trip trip({int? limit, int? id}) => Trip(
      id: id,
      name: 'T',
      ownerId: 2,
      startDate: DateTime(2026, 12, 1),
      endDate: DateTime(2026, 12, 2),
      budgetLimit: limit,
    );

    test(
      'addTrip: unsafe or zero limit sends nothing; null and valid are allowed',
      () async {
        final net = _Net(
          (r) => _json({
            'id': 5,
            'name': 'T',
            'createdBy': 2,
            'startDate': '2026-12-01',
            'endDate': '2026-12-02',
          }, 201),
        );
        final repo = ApiTripRepo(client: net.client);
        for (final v in [maxSafe + 1, 0, -5]) {
          await expectLater(
            repo.addTrip(trip(limit: v)),
            throwsArgumentError,
            reason: '$v',
          );
        }
        expect(net.requests, isEmpty);
        await repo.addTrip(trip(limit: null)); // documented: no limit
        expect(
          jsonDecode(net.requests.firstWhere((r) => r.method == 'POST').body)
              .containsKey('totalLimit'),
          isFalse,
        );
        await repo.addTrip(trip(limit: maxSafe));
        expect(
          jsonDecode(
            net.requests.lastWhere((r) => r.method == 'POST').body,
          )['totalLimit'],
          maxSafe,
        );
      },
    );

    test('updateTrip: an unsafe limit is refused BEFORE the trip PUT (no partial update)', () async {
      final net = _Net(
        (r) => _json({
          'id': 5,
          'name': 'T',
          'createdBy': 2,
          'startDate': '2026-12-01',
          'endDate': '2026-12-02',
        }),
      );
      final repo = ApiTripRepo(client: net.client);
      await expectLater(
        repo.updateTrip(trip(id: 5, limit: maxSafe + 1)),
        throwsArgumentError,
      );
      expect(net.requests, isEmpty);
    });
  });

  // F6: wrong-shaped event responses are errors, not empty success.
  group('F6: event list shapes', () {
    test('an object where a list is expected is a data error', () async {
      final repo = ApiTripRepo(
        client: _Net((r) => _json({'wrong': true})).client,
      );
      await expectLater(repo.getTrips(2), dataError);
      await expectLater(repo.getMembers(5), dataError);
      await expectLater(repo.getGroupCategoryLimits(5), dataError);
    });

    test('non-object members/rows are never skipped; a real empty list stays empty', () async {
      final bad = ApiTripRepo(client: _Net((r) => _json([5])).client);
      await expectLater(bad.getMembers(5), dataError);
      final empty = ApiTripRepo(client: _Net((r) => _json([])).client);
      expect(await empty.getTrips(2), isEmpty);
      expect(await empty.getMembers(5), isEmpty);
      expect(await empty.getGroupCategoryLimits(5), isEmpty);
      final embedded = ApiTripRepo(
        client: _Net(
          (r) => _json([
            {
              'id': 5,
              'name': 'T',
              'createdBy': 2,
              'startDate': '2026-12-01',
              'endDate': '2026-12-02',
              'members': ['x'],
            },
          ]),
        ).client,
      );
      await expectLater(embedded.getTrips(2), dataError);
    });
  });

  // F7: the transfer response is validated.
  group('F7: transfer response integrity', () {
    Future<void> transfer(_Net net) =>
        ApiWalletRepo(client: net.client)
            .transfer(userId: 2, fromWalletId: 1, toWalletId: 3, amount: 100);

    test(
      'the contracted [source, destination] WalletDto list is a success',
      () async {
        final net = _Net((r) => _json([_wallet(1), _wallet(3)]));
        await transfer(net);
        expect(net.requests.length, 1);
        expect(jsonDecode(net.requests.single.body)['amount'], 100);
      },
    );

    test('object, empty, missing-wallet, malformed-wallet and no-body responses are unknown outcomes', () async {
      for (final body in <Object?>[
        {'wrong': true},
        [],
        [_wallet(1)],
        [_wallet(1), _wallet(9)],
        [
          _wallet(1),
          {'id': 3},
        ],
        [_wallet(1), 'x'],
        null,
      ]) {
        final net = _Net(
          (r) => body == null ? http.Response('', 200) : _json(body),
        );
        Object? caught;
        try {
          await transfer(net);
        } catch (e) {
          caught = e;
        }
        expect(caught, isA<ApiDataException>(), reason: '$body');
        expect(
          (caught as ApiDataException).writeOutcomeUnknown,
          isTrue,
          reason: '$body',
        );
        expect(net.requests.length, 1, reason: 'no replay for $body');
      }
    });

    test(
      'the controller does not report a malformed success as success',
      () async {
        final net = _Net(
          (r) => r.method == 'POST' ? _json({'wrong': true}) : _json([]),
        );
        final c = WalletController(ApiWalletRepo(client: net.client));
        expect(
          await c.transfer(
            userId: 2,
            fromWalletId: 1,
            toWalletId: 3,
            amount: 100,
          ),
          isFalse,
        );
        expect(c.error, isNotNull);
      },
    );
  });

  // Timestamp contract (backend clarification T06-B02).
  group('Timestamps: nullable, UTC, never invented, never sent', () {
    test('a POST response with null timestamps keeps them null', () async {
      final net = _Net(
        (r) => _json(_tx({'createdAt': null, 'updatedAt': null}), 201),
      );
      final tx = await ApiTransactionRepo(client: net.client)
          .addTransaction(_newTx());
      expect(tx.createdAt, isNull);
      expect(tx.updatedAt, isNull);
    });

    test('absent timestamps also stay null (not the current time)', () async {
      final net = _Net((r) => _json([_tx()]));
      final tx = (await ApiTransactionRepo(
        client: net.client,
      ).getTransactions(2)).single;
      expect(tx.createdAt, isNull);
    });

    test(
      'offset-free audit timestamps are UTC, with 0 to 6 fraction digits',
      () async {
        for (final t in [
          '2026-12-01T03:09:17',
          '2026-12-01T03:09:17.4',
          '2026-12-01T03:09:17.468132',
        ]) {
          final net = _Net(
            (r) => _json([
              _tx({'createdAt': t, 'updatedAt': t}),
            ]),
          );
          final tx = (await ApiTransactionRepo(
            client: net.client,
          ).getTransactions(2)).single;
          expect(tx.createdAt!.isUtc, isTrue, reason: t);
          expect(
            [tx.createdAt!.hour, tx.createdAt!.minute, tx.createdAt!.second],
            [3, 9, 17],
            reason: t,
          );
        }
        final withZ = _Net(
          (r) => _json([
            _tx({'createdAt': '2026-12-01T03:09:17Z'}),
          ]),
        );
        final tz = (await ApiTransactionRepo(
          client: withZ.client,
        ).getTransactions(2)).single;
        expect(tz.createdAt!.hour, 3);
      },
    );

    test('a malformed present timestamp is an error, not repaired', () async {
      for (final bad in ['2026-02-30T00:00:00', 'yesterday', 5]) {
        final net = _Net(
          (r) => _json([
            _tx({'createdAt': bad}),
          ]),
        );
        await expectLater(
          ApiTransactionRepo(client: net.client).getTransactions(2),
          dataError,
          reason: '$bad',
        );
      }
    });

    test(
      'the transaction business date keeps its local, as-stored meaning',
      () async {
        final net = _Net(
          (r) => _json([
            _tx({'date': '2026-12-01T09:30:00'}),
          ]),
        );
        final tx = (await ApiTransactionRepo(
          client: net.client,
        ).getTransactions(2)).single;
        expect(tx.date.isUtc, isFalse);
        expect(
          [
            tx.date.year,
            tx.date.month,
            tx.date.day,
            tx.date.hour,
            tx.date.minute,
          ],
          [2026, 12, 1, 9, 30],
        );
      },
    );

    test(
      'write requests carry no audit timestamps (transaction and budget)',
      () async {
        final txNet = _Net((r) => _json(_tx(), 201));
        await ApiTransactionRepo(client: txNet.client).addTransaction(
          _newTx().copyWith(
            createdAt: DateTime(2020),
            updatedAt: DateTime(2021),
          ),
        );
        var body =
            jsonDecode(txNet.requests.single.body) as Map<String, dynamic>;
        expect(body.containsKey('createdAt'), isFalse);
        expect(body.containsKey('updatedAt'), isFalse);

        final bNet = _Net(
          (r) => _json({
            'id': 9,
            'userId': 2,
            'year': 2026,
            'month': 12,
            'totalLimit': 5000,
            'categoryLimits': [],
          }, 201),
        );
        await ApiBudgetRepo(client: bNet.client).addBudget(
          Budget(
            userId: 2,
            year: 2026,
            month: 12,
            totalLimit: 5000,
            createdAt: DateTime(2020),
          ),
        );
        body = jsonDecode(bNet.requests.single.body) as Map<String, dynamic>;
        expect(body.containsKey('createdAt'), isFalse);
        expect(body.containsKey('updatedAt'), isFalse);
      },
    );

    test(
      'a personal budget without timestamps (the real DTO) parses',
      () async {
        final net = _Net(
          (r) => _json([
            {
              'id': 9,
              'userId': 2,
              'year': 2026,
              'month': 12,
              'totalLimit': 5000000,
              'categoryLimits': [],
            },
          ]),
        );
        final b = (await ApiBudgetRepo(client: net.client).getBudgets(2))
            .single;
        expect(b.createdAt, isNull);
        expect(b.updatedAt, isNull);
      },
    );

    test('an absent profile createdAt is not invented', () async {
      final net = _Net((r) => _json({'id': 2, 'name': 'S', 'email': 'a@x'}));
      final u = await ApiAuthRepo(client: net.client)
          .updateProfile(User(id: 2, name: 'A', email: 'a@x'));
      expect(u.createdAt, isNull);
    });
  });
}
