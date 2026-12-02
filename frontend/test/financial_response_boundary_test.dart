// FDI-BATCH-02.2: residual response-boundary closure (R1, R2, R4, R6, R7).
// Test-only HTTP stubs and dummy data; no network.
import 'dart:async';
import 'dart:convert';

import 'package:budget_buddy/core/services/api_client.dart';
import 'package:budget_buddy/core/utils/api_fields.dart';
import 'package:budget_buddy/core/utils/exact_json.dart';
import 'package:budget_buddy/data/repos/api_auth_repo.dart';
import 'package:budget_buddy/data/repos/api_budget_repo.dart';
import 'package:budget_buddy/data/repos/api_template_repo.dart';
import 'package:budget_buddy/data/repos/api_transaction_repo.dart';
import 'package:budget_buddy/data/repos/api_trip_repo.dart';
import 'package:budget_buddy/data/repos/api_wallet_repo.dart';
import 'package:budget_buddy/domain/entities/budget.dart';
import 'package:budget_buddy/domain/entities/activity_template.dart';
import 'package:budget_buddy/domain/entities/trip.dart';
import 'package:budget_buddy/domain/entities/wallet.dart';
import 'package:budget_buddy/domain/repos/transaction_repo.dart';
import 'package:budget_buddy/domain/entities/user.dart';
import 'package:budget_buddy/domain/usecases/budget_usecases.dart';
import 'package:budget_buddy/domain/usecases/transaction_usecases.dart';
import 'package:budget_buddy/features/budgets/presentation/controllers/budget_controller.dart';
import 'package:budget_buddy/features/templates/presentation/controllers/template_controller.dart';
import 'package:budget_buddy/features/transactions/presentation/controllers/transaction_controller.dart';
import 'package:budget_buddy/features/wallets/presentation/controllers/wallet_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart' as http_testing;

const maxSafe = 9007199254740991;

/// Stub transport; [handler] may be async so a response can be held.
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
  int posts() => requests.where((r) => r.method == 'POST').length;
}

http.Response _json(Object? body, [int status = 200]) =>
    http.Response(jsonEncode(body), status);
http.Response _raw(String body, [int status = 200]) =>
    http.Response(body, status);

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
Map<String, dynamic> _txBody([Map<String, dynamic>? o]) => {
  'id': 1,
  'userId': 2,
  'categoryId': 3,
  'amount': 50000,
  'date': '2026-12-01T09:30:00',
  ...?o,
};
Map<String, dynamic> _event([Map<String, dynamic>? o]) => {
  'id': 5,
  'name': 'T',
  'createdBy': 2,
  'startDate': '2026-12-01',
  'endDate': '2026-12-02',
  ...?o,
};

final Matcher dataError = throwsA(isA<ApiDataException>());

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
  title: 'x',
);

Trip _trip({int? id, int? limit, List<TripMember> members = const []}) => Trip(
  id: id,
  name: 'T',
  ownerId: 2,
  startDate: DateTime(2026, 12, 1),
  endDate: DateTime(2026, 12, 2),
  budgetLimit: limit,
  members: members,
);

void main() {
  // ------------------------------------------------------------------ R1
  group('R1: successful-write decoding failures are unknown outcomes', () {
    for (final body in [
      '<html>unusable</html>',
      'not json',
      '{"id":',
      '',
      '   ',
      'null',
    ]) {
      test(
        'transaction create, 201 body "$body": unknown, one POST, repeat refused',
        () async {
          final net = _Net.sync(
            (r) => r.method == 'POST' ? _raw(body, 201) : _json([]),
          );
          final c = _txCtrl(net);
          expect(await _addTx(c), isFalse);
          expect(c.writeOutcomeUnknown, isTrue);
          expect(c.errorMessage, contains('chưa xác định'));
          expect(c.errorMessage, contains('HTTP 201'));
          expect(c.errorMessage, isNot(contains('Vui lòng thử lại')));
          expect(c.allTransactions, isEmpty);
          expect(await _addTx(c), isFalse);
          expect(net.posts(), 1); // no second submission, no automatic replay
        },
      );
    }

    test(
      'the exception keeps the HTTP status and the write classification',
      () async {
        final net = _Net.sync((r) => _raw('<html>', 201));
        Object? caught;
        try {
          await ApiWalletRepo(client: net.client).createWallet(_newWallet());
        } catch (e) {
          caught = e;
        }
        expect(caught, isA<ApiDataException>());
        expect((caught as ApiDataException).writeOutcomeUnknown, isTrue);
        expect(caught.statusCode, 201);
      },
    );

    test(
      'an unusable 2xx to a READ is a data error but not a write outcome',
      () async {
        final net = _Net.sync((r) => _raw('<html>', 200));
        Object? caught;
        try {
          await ApiWalletRepo(client: net.client).getWallets(2);
        } catch (e) {
          caught = e;
        }
        expect((caught as ApiDataException).writeOutcomeUnknown, isFalse);
        expect(caught.statusCode, 200);
      },
    );

    test('wallet transfer, template create, profile and event writes: non-JSON is unknown', () async {
      Future<void> expectUnknown(Future<void> Function(_Net) act) async {
        final net = _Net.sync((r) => _raw('<html>', 200));
        Object? caught;
        try {
          await act(net);
        } catch (e) {
          caught = e;
        }
        expect(caught, isA<ApiDataException>());
        expect((caught as ApiDataException).writeOutcomeUnknown, isTrue);
        expect(net.requests.length, 1);
      }

      await expectUnknown(
        (n) => ApiWalletRepo(client: n.client)
            .transfer(userId: 2, fromWalletId: 1, toWalletId: 3, amount: 100),
      );
      await expectUnknown(
        (n) async =>
            ApiTemplateRepo(client: n.client).addTemplate(_newTemplate()),
      );
      await expectUnknown(
        (n) async =>
            ApiAuthRepo(client: n.client)
                .updateProfile(User(id: 2, name: 'A', email: 'a@x')),
      );
      await expectUnknown(
        (n) async => ApiTripRepo(client: n.client).addTrip(_trip()),
      );
    });

    test(
      'an ordinary type/format error from a malformed field is also unknown',
      () async {
        expect(
          () => ApiFields.decodeWrite<int>(() => throw TypeError()),
          throwsA(
            isA<ApiDataException>().having(
              (e) => e.writeOutcomeUnknown,
              'unknown',
              isTrue,
            ),
          ),
        );
        expect(
          () => ApiFields.decodeWrite<int>(
            () => throw const FormatException('x'),
          ),
          throwsA(
            isA<ApiDataException>().having(
              (e) => e.writeOutcomeUnknown,
              'unknown',
              isTrue,
            ),
          ),
        );
        // Real path: a created event whose name is unusable (FormatException in Trip.fromJson).
        final net = _Net.sync(
          (r) =>
              r.method == 'POST' ? _json(_event({'name': 5}), 201) : _json([]),
        );
        Object? caught;
        try {
          await ApiTripRepo(client: net.client).addTrip(_trip());
        } catch (e) {
          caught = e;
        }
        expect((caught as ApiDataException).writeOutcomeUnknown, isTrue);
      },
    );
  });

  group('R1: an older GET cannot clear a newer uncertain outcome', () {
    test(
      'transaction: GET started before the malformed 201 completes afterwards',
      () async {
        final heldGet = Completer<http.Response>();
        var gets = 0;
        final net = _Net((r) async {
          if (r.method == 'POST') return _json({'amount': 100}, 201);
          gets++;
          return gets == 1 ? heldGet.future : _json([]);
        });
        final c = _txCtrl(net);
        final olderLoad = c.loadTransactions(
          2,
        ); // read started BEFORE the write
        await Future<void>.delayed(Duration.zero);
        expect(await _addTx(c), isFalse);
        expect(c.writeOutcomeUnknown, isTrue);

        heldGet.complete(_json([])); // the older read now completes
        await olderLoad;
        expect(c.writeOutcomeUnknown, isTrue); // barrier survives
        expect(await _addTx(c), isFalse);
        expect(net.posts(), 1);

        await c.loadTransactions(2); // a read begun after the outcome
        // Final delivery P2: even a later read never releases the barrier; only
        // the user's explicit acknowledgement does.
        expect(c.writeOutcomeUnknown, isTrue);
        c.acknowledgeUnknownWrite();
        expect(c.writeOutcomeUnknown, isFalse);
      },
    );

    test('wallet: neither an older nor a later load releases an unresolved transfer', () async {
      final heldGet = Completer<http.Response>();
      var gets = 0;
      final net = _Net((r) async {
        if (r.method == 'POST') return _json({'wrong': true});
        gets++;
        return gets == 1 ? heldGet.future : _json([_wallet(1), _wallet(3)]);
      });
      final c = WalletController(ApiWalletRepo(client: net.client));
      final older = c.loadWallets(2);
      await Future<void>.delayed(Duration.zero);
      expect(
        await c.transfer(
          userId: 2,
          fromWalletId: 1,
          toWalletId: 3,
          amount: 100,
        ),
        isFalse,
      );
      heldGet.complete(_json([_wallet(1), _wallet(3)]));
      await older;
      expect(
        await c.transfer(
          userId: 2,
          fromWalletId: 1,
          toWalletId: 3,
          amount: 100,
        ),
        isFalse,
      );
      expect(c.pendingTransfer, isNotNull);
      expect(net.posts(), 1);
    });

    test('template: an older load does not clear it', () async {
      final heldGet = Completer<http.Response>();
      var gets = 0;
      final net = _Net((r) async {
        if (r.method == 'POST') return _json({'name': 'no id'}, 201);
        gets++;
        return gets == 1 ? heldGet.future : _json([]);
      });
      final c = TemplateController(ApiTemplateRepo(client: net.client));
      final older = c.loadTemplates(userId: 2);
      await Future<void>.delayed(Duration.zero);
      expect(await c.addCustomTemplate(name: 'n', categoryId: 3), isFalse);
      heldGet.complete(_json([]));
      await older;
      expect(await c.addCustomTemplate(name: 'n', categoryId: 3), isFalse);
      expect(net.posts(), 1);
      await c.loadTemplates(userId: 2);
      expect(
        await c.addCustomTemplate(name: 'n', categoryId: 3),
        isFalse,
      ); // allowed to try again
      expect(net.posts(), 2);
    });
  });

  // ------------------------------------------------------------------ R2
  group('R2: field-specific date shapes', () {
    Future<void> tx(String date) => ApiTransactionRepo(
      client: _Net.sync(
        (r) => _json([
          _txBody({'date': date}),
        ]),
      ).client,
    ).getTransactions(2);

    test(
      'transaction business date: offsets are rejected, offset-free accepted',
      () async {
        for (final bad in [
          '2026-12-01T00:30:00+07:00',
          '2026-12-01T00:30:00Z',
          '2026-12-01T00:30:00+0700',
          '2026-12-01T00:30:00-05',
          '2026-12-01Z',
        ]) {
          await expectLater(tx(bad), dataError, reason: bad);
        }
        await tx('2026-12-01T09:30:00');
        await tx('2026-12-01T09:30:00.123456');
        await tx('2026-12-01');
      },
    );

    test('a business date is not converted to another day', () async {
      final r = await ApiTransactionRepo(
        client: _Net.sync(
          (r) => _json([
            _txBody({'date': '2026-12-01T00:30:00'}),
          ]),
        ).client,
      ).getTransactions(2);
      expect(
        [
          r.single.date.year,
          r.single.date.month,
          r.single.date.day,
          r.single.date.hour,
          r.single.date.minute,
        ],
        [2026, 12, 1, 0, 30],
      );
    });

    test('event start/end must be exactly YYYY-MM-DD', () async {
      Future<void> events(String start, String end) => ApiTripRepo(
        client: _Net.sync(
          (r) => r.url.path.endsWith('/budget')
              ? _json({'totalLimit': null})
              : _json([
                  _event({'startDate': start, 'endDate': end, 'members': []}),
                ]),
        ).client,
      ).getTrips(2);
      for (final bad in [
        ['2026-12-01T00:00:00', '2026-12-02'],
        ['2026-12-01', '2026-12-02T10:00:00'],
        ['2026-12-01Z', '2026-12-02'],
        ['2026-12-01+07:00', '2026-12-02'],
        ['2026-12-01 10:00', '2026-12-02'],
        ['2026-02-30', '2026-03-01'],
      ]) {
        await expectLater(
          events(bad[0], bad[1]),
          throwsA(isA<FormatException>()),
          reason: '$bad',
        );
      }
      await events('2026-12-01', '2026-12-02');
    });

    test('audit timestamps keep their accepted nullable UTC handling (offsets allowed)', () async {
      final r = await ApiTransactionRepo(
        client: _Net.sync(
          (r) => _json([
            _txBody({
              'createdAt': '2026-12-01T03:09:17+07:00',
              'updatedAt': null,
            }),
          ]),
        ).client,
      ).getTransactions(2);
      expect(r.single.createdAt!.isUtc, isTrue);
      expect(
        r.single.createdAt!.hour,
        20,
      ); // 03:09 +07:00 == 20:09Z of the previous day
      expect(r.single.updatedAt, isNull);
    });
  });

  // ------------------------------------------------------------------ R4
  group('R4: event detail, members, creation and absence handling', () {
    ApiTripRepo detail(http.Response Function(http.Request) h) =>
        ApiTripRepo(client: _Net.sync(h).client);

    http.Response okDetail(http.Request r) {
      final p = r.url.path;
      if (p.endsWith('/budget')) return _json({'totalLimit': 900000});
      if (p.endsWith('/members')) {
        return _json([
          {'userId': 2, 'name': 'A'},
        ]);
      }
      return _json(_event());
    }

    test('getTripById: valid detail; 204 is absence; malformed successes are errors', () async {
      final t = await detail(okDetail).getTripById(5);
      expect(t!.budgetLimit, 900000);
      expect(t.members.single.userId, 2);
      expect(
        await detail((r) => http.Response('', 204)).getTripById(5),
        isNull,
      );
      for (final bad in [
        () => _raw(''),
        () => _raw('null'),
        () => _raw('[]'),
        () => _raw('"x"'),
        () => _raw('<html>'),
      ]) {
        await expectLater(detail((r) => bad()).getTripById(5), dataError);
      }
    });

    test('getTripById: malformed budget shape is not a tracking-only limit', () async {
      for (final badBudget in [
        [1],
        'x',
        5,
        <dynamic>[],
      ]) {
        final repo = detail(
          (r) =>
              r.url.path.endsWith('/budget') ? _json(badBudget) : okDetail(r),
        );
        await expectLater(repo.getTripById(5), dataError, reason: '$badBudget');
      }
      // null totalLimit in a real object is the documented tracking-only state
      final t = await detail(
        (r) => r.url.path.endsWith('/budget')
            ? _json({'totalLimit': null})
            : okDetail(r),
      ).getTripById(5);
      expect(t!.budgetLimit, isNull);
    });

    test('malformed member rows are never skipped (detail and list)', () async {
      await expectLater(
        detail(
          (r) => r.url.path.endsWith('/members')
              ? _json([
                  {'userId': 2, 'name': 'A'},
                  'x',
                ])
              : okDetail(r),
        ).getTripById(5),
        dataError,
      );
      await expectLater(
        detail(
          (r) =>
              r.url.path.endsWith('/members') ? _json({'a': 1}) : okDetail(r),
        ).getTripById(5),
        dataError,
      );
    });

    test(
      'a 404 is still absence; a data error mentioning other text is not',
      () async {
        expect(
          await detail((r) => http.Response('{"message":"x"}', 404))
              .getTripById(5),
          isNull,
        );
      },
    );

    test(
      'addTrip returns the SERVER members, never the submitted ones',
      () async {
        final submitted = [const TripMember(userId: 99, name: 'Submitted')];
        final repo = detail((r) {
          if (r.method == 'POST') return _json(_event(), 201);
          return _json([
            {'userId': 2, 'name': 'Server'},
          ]);
        });
        final created = await repo.addTrip(_trip(members: submitted));
        expect(created.members.map((m) => m.userId), [2]);
      },
    );

    test('addTrip: a failed follow-up member read keeps the confirmed creation, with no invented members', () async {
      final submitted = [const TripMember(userId: 99, name: 'Submitted')];
      final net = _Net.sync(
        (r) => r.method == 'POST'
            ? _json(_event(), 201)
            : http.Response('boom', 500),
      );
      final created = await ApiTripRepo(client: net.client)
          .addTrip(_trip(members: submitted));
      expect(created.id, 5);
      expect(created.members, isEmpty);
      expect(net.posts(), 1);
    });

    test('addTrip/updateTrip: malformed successful responses are unknown outcomes, one write', () async {
      for (final body in [
        () => _json([1], 201),
        () => _raw('<html>', 201),
        () => _json({
          'id': 0,
          'name': 'T',
          'createdBy': 2,
          'startDate': '2026-12-01',
          'endDate': '2026-12-02',
        }, 201),
        () => _json(_event({'startDate': '2026-12-01T10:00:00'}), 201),
      ]) {
        final net = _Net.sync((r) => r.method == 'POST' ? body() : _json([]));
        Object? caught;
        try {
          await ApiTripRepo(client: net.client).addTrip(_trip());
        } catch (e) {
          caught = e;
        }
        expect(caught, isA<ApiDataException>());
        expect((caught as ApiDataException).writeOutcomeUnknown, isTrue);
        expect(net.posts(), 1);
      }
      final put = _Net.sync((r) => _raw('{"id":', 200));
      Object? caught;
      try {
        await ApiTripRepo(client: put.client)
            .updateTrip(_trip(id: 5, limit: 1000));
      } catch (e) {
        caught = e;
      }
      expect((caught as ApiDataException).writeOutcomeUnknown, isTrue);
      expect(put.requests.length, 1); // the budget-limit PUT is not attempted
    });

    test('HTTP 204 is absence, empty or null 200 is malformed (budget and transaction)', () async {
      ApiBudgetRepo budgets(http.Response r) =>
          ApiBudgetRepo(client: _Net.sync((_) => r).client);
      expect(
        await budgets(http.Response('', 204)).getBudgetForMonth(2, 2026, 12),
        isNull,
      );
      for (final bad in [_raw(''), _raw('   '), _raw('null'), _raw('<html>')]) {
        await expectLater(
          budgets(bad).getBudgetForMonth(2, 2026, 12),
          dataError,
        );
      }
      ApiTransactionRepo txs(http.Response r) =>
          ApiTransactionRepo(client: _Net.sync((_) => r).client);
      expect(await txs(http.Response('', 204)).getTransactionById(1), isNull);
      for (final bad in [_raw(''), _raw('null'), _raw('<html>')]) {
        await expectLater(txs(bad).getTransactionById(1), dataError);
      }
    });

    test('a malformed list response is not an empty success (200 empty/null/non-list)', () async {
      for (final bad in [_raw(''), _raw('null'), _raw('{}')]) {
        await expectLater(
          ApiTransactionRepo(client: _Net.sync((_) => bad).client)
              .getTransactions(2),
          dataError,
        );
      }
      expect(
        await ApiTransactionRepo(client: _Net.sync((_) => _json([])).client)
            .getTransactions(2),
        isEmpty,
      );
    });
  });

  // ------------------------------------------------------------------ R4 (02.3)
  group('R4.1-R4.3: event limit overrides and validation order', () {
    test('R4.1 an explicit authoritative null stays tracking-only despite an embedded limit', () async {
      final repo = ApiTripRepo(
        client: _Net.sync((r) {
          final p = r.url.path;
          if (p.endsWith('/budget')) return _json({'totalLimit': null});
          if (p.endsWith('/members')) return _json([]);
          return _json(_event({'totalLimit': 900000}));
        }).client,
      );
      final t = await repo.getTripById(5);
      expect(t!.budgetLimit, isNull);
      final list = await ApiTripRepo(
        client: _Net.sync(
          (r) => r.url.path.endsWith('/budget')
              ? _json({'totalLimit': null})
              : _json([
                  _event({'totalLimit': 900000, 'members': []}),
                ]),
        ).client,
      ).getTrips(2);
      expect(
        list.single.budgetLimit,
        900000,
      ); // embedded present: used, no budget GET needed
    });

    test('R4.2 malformed response limit is rejected although the submitted limit is valid', () async {
      for (final bad in [
        '1.5',
        '1e3',
        '9007199254740990.5',
        '"7"',
        '0',
        '-5',
      ]) {
        final net = _Net.sync(
          (r) => r.method == 'POST'
              ? _raw(
                  '{"id":5,"name":"T","createdBy":2,"startDate":"2026-12-01","endDate":"2026-12-02","totalLimit":$bad}',
                  201,
                )
              : _json([]),
        );
        Object? caught;
        try {
          await ApiTripRepo(client: net.client).addTrip(_trip(limit: 1000));
        } catch (e) {
          caught = e;
        }
        expect(caught, isA<ApiDataException>(), reason: bad);
        expect(
          (caught as ApiDataException).writeOutcomeUnknown,
          isTrue,
          reason: bad,
        );
        expect(net.posts(), 1);
      }
    });

    test('R4.2 a present response limit (even null) wins; only an omitted field falls back to the submitted limit', () async {
      final net = _Net.sync(
        (r) => r.method == 'POST' ? _json(_event(), 201) : _json([]),
      );
      final t = await ApiTripRepo(client: net.client)
          .addTrip(_trip(limit: 1000));
      expect(t.budgetLimit, 1000); // omitted: confirmed submitted value
      final n = _Net.sync(
        (r) => r.method == 'POST'
            ? _json(_event({'totalLimit': null}), 201)
            : _json([]),
      );
      expect(
        (await ApiTripRepo(client: n.client).addTrip(_trip(limit: 1000)))
            .budgetLimit,
        isNull,
      );
    });

    test(
      'R4.3 an invalid parseable update object stops before the budget PUT',
      () async {
        final net = _Net.sync((r) => _json(_event({'name': 5})));
        Object? caught;
        try {
          await ApiTripRepo(client: net.client)
              .updateTrip(_trip(id: 5, limit: 1000));
        } catch (e) {
          caught = e;
        }
        expect(caught, isA<ApiDataException>());
        expect((caught as ApiDataException).writeOutcomeUnknown, isTrue);
        expect(net.requests.length, 1);
        expect(net.requests.single.method, 'PUT');
        expect(net.requests.single.url.path.endsWith('/budget'), isFalse);
      },
    );

    test('a valid update still sends the budget PUT and returns the confirmed limit', () async {
      final net = _Net.sync(
        (r) => r.url.path.endsWith('/budget')
            ? http.Response('', 204)
            : _json(_event()),
      );
      final t = await ApiTripRepo(client: net.client)
          .updateTrip(_trip(id: 5, limit: 1000));
      expect(t.budgetLimit, 1000);
      expect(net.requests.map((r) => r.method), ['PUT', 'PUT']);
    });
  });

  group('R4.3 identity: update response must carry the requested event id', () {
    for (final entry in <String, Object?>{
      'missing': 'MISSING',
      'null': null,
      'zero': 0,
      'negative': -3,
      'string': '5',
      'fractional': 5.5,
      'unsafe': 9007199254740992, // exactly representable on Web, still above max safe VND
      'other event': 6,
    }.entries) {
      test('${entry.key} id: unknown outcome, exactly one PUT', () async {
        final body = _event();
        if (entry.value == 'MISSING') {
          body.remove('id');
        } else {
          body['id'] = entry.value;
        }
        final net = _Net.sync((r) => _raw(jsonEncode(body)));
        Object? caught;
        try {
          await ApiTripRepo(client: net.client)
              .updateTrip(_trip(id: 5, limit: 1000));
        } catch (e) {
          caught = e;
        }
        expect(caught, isA<ApiDataException>());
        expect((caught as ApiDataException).writeOutcomeUnknown, isTrue);
        expect(net.requests.length, 1);
        expect(net.requests.single.method, 'PUT');
      });
    }

    test(
      'the correct id keeps the two-PUT behavior and returns the id',
      () async {
        final net = _Net.sync(
          (r) => r.url.path.endsWith('/budget')
              ? http.Response('', 204)
              : _json(_event()),
        );
        final t = await ApiTripRepo(client: net.client)
            .updateTrip(_trip(id: 5, limit: 1000));
        expect(t.id, 5);
        expect(net.requests.map((r) => r.method), ['PUT', 'PUT']);
      },
    );

    test('detail with a missing or different id is a data error', () async {
      for (final bad in [
        <String, Object?>{'id': null},
        {'id': 6},
      ]) {
        final repo = ApiTripRepo(
          client: _Net.sync((r) {
            final p = r.url.path;
            if (p.endsWith('/budget')) return _json({'totalLimit': null});
            if (p.endsWith('/members')) return _json([]);
            return _json({..._event(), ...bad});
          }).client,
        );
        await expectLater(repo.getTripById(5), dataError);
      }
    });
  });

  // ------------------------------------------------------------------ R6
  group('R6: exact numeric tokens at the financial boundary (native)', () {
    Future<void> walletWith(String balanceToken) => ApiWalletRepo(
      client: _Net.sync(
        (r) => _raw(
          '[{"id":1,"userId":2,"name":"W","walletType":"CASH","balance":$balanceToken,"currency":"VND"}]',
        ),
      ).client,
    ).getWallets(2);

    test(
      'decimal, exponent and rounding tokens are rejected before normalization',
      () async {
        for (final t in [
          '40000.0',
          '1e3',
          '1E3',
          '9007199254740990.5',
          '1.0e0',
          '5.000000000000001e6',
          '0.0',
          '-0.0',
          '1e400',
        ]) {
          await expectLater(walletWith(t), dataError, reason: t);
        }
      },
    );

    test('unsafe integer tokens, negative money and fractional values are rejected', () async {
      for (final t in [
        '9007199254740992',
        '9007199254740993',
        '99999999999999999999',
        '-1',
        '-9007199254740993',
        '150.5',
      ]) {
        await expectLater(walletWith(t), dataError, reason: t);
      }
    });

    test('canonical integers and the safe maximum are accepted; null where nullable', () async {
      await walletWith('0');
      await walletWith('40000');
      await walletWith('9007199254740991');
      final txs = await ApiTransactionRepo(
        client: _Net.sync(
          (_) => _raw(
            '[{"id":1,"userId":2,"categoryId":3,"amount":0,"date":"2026-12-01","walletId":null}]',
          ),
        ).client,
      ).getTransactions(2);
      expect(txs.single.amount, 0);
      expect(txs.single.walletId, isNull);
    });

    test('signed fields keep their negative values (netBalance) but reject inexact tokens', () async {
      Future<dynamic> summary(String net) => ApiTripRepo(
        client: _Net.sync(
          (_) => _raw('[{"userId":2,"name":"A","netBalance":$net}]'),
        ).client,
      ).getMemberSummaries(5);
      expect((await summary('-250'))[0].netBalance, -250);
      await expectLater(summary('-250.0'), dataError);
      await expectLater(summary('-2.5e2'), dataError);
      await expectLater(summary('-9007199254740993'), dataError);
    });

    test('ID tokens: inexact and unsafe identities are rejected', () async {
      for (final t in ['5.0', '5e0', '9007199254740993']) {
        final repo = ApiWalletRepo(
          client: _Net.sync(
            (_) => _raw('[{"id":$t,"userId":2,"name":"W","balance":1}]'),
          ).client,
        );
        await expectLater(repo.getWallets(2), dataError, reason: t);
      }
    });

    test(
      'string content and non-money numbers are preserved untouched',
      () async {
        final repo = ApiTemplateRepo(
          client: _Net.sync(
            (_) => http.Response.bytes(
              utf8.encode(
                r'[{"id":1,"name":"40000.0 and 1e3 \"quoted\" \\ é [1.5]","categoryId":3,"suggestedAmount":50000,"description":"9007199254740993.5","emoji":"x"}]',
              ),
              200,
            ),
          ).client,
        );
        final t = (await repo.getTemplates()).single;
        expect(t.name, '40000.0 and 1e3 "quoted" \\ é [1.5]');
        expect(t.description, '9007199254740993.5');
        expect(t.suggestedAmount, 50000);
      },
    );

    test('ExactJson mirrors jsonDecode for valid documents', () {
      for (final doc in [
        '{}',
        '[]',
        '{"a":[1,2,{"b":null,"c":true,"d":false}],"e":"x"}',
        ' [ 1 , -2 , 0 , 3.5 , -0.25 ] ',
        '{"a":"\\u0041\\n\\t\\"","b":1}',
        '"plain"',
        '7',
        'true',
        'null',
      ]) {
        expect(ExactJson.decode(doc), jsonDecode(doc), reason: doc);
      }
    });

    test('ExactJson rejects malformed JSON', () {
      for (final bad in [
        '',
        ' ',
        '{',
        '[1,]',
        '{"a":1,}',
        "{'a':1}",
        '01',
        '1.',
        '.5',
        '+1',
        '-',
        'NaN',
        'Infinity',
        '[1 2]',
        '{"a" 1}',
        '"abc',
        '"\\x"',
        '"\\u12"',
        '"a\nb"',
        '{"a":1} x',
        'tru',
        '1e',
        '1e+',
      ]) {
        expect(() => ExactJson.decode(bad), throwsFormatException, reason: bad);
      }
    });

    test(
      'inexact numbers are kept as markers; genuine fractions stay doubles',
      () {
        final m = ExactJson.decode(
          '{"a":40000.0,"b":1e3,"c":9007199254740990.5,"d":150.5,"e":9007199254740993,"f":9007199254740991}',
        ) as Map<String, dynamic>;
        expect(m['a'], isA<InexactJsonNumber>());
        expect(m['b'], isA<InexactJsonNumber>());
        expect(m['c'], isA<InexactJsonNumber>());
        expect(m['d'], 150.5);
        expect(m['e'], isA<InexactJsonNumber>());
        expect(m['f'], 9007199254740991);
      },
    );

    test(
      'non-financial calls keep the ordinary decoder and behavior',
      () async {
        final plain = ApiClient(
          client: http_testing.MockClient(
            (r) async => http.Response('{"a":150.5}', 200),
          ),
        );
        expect((await plain.get('http://x.invalid/a'))['a'], 150.5);
        final empty = ApiClient(
          client: http_testing.MockClient((r) async => http.Response('', 200)),
        );
        expect(await empty.get('http://x.invalid/a'), isNull);
      },
    );

    test(
      'a session-managed client still refuses an off-origin financial request',
      () async {
        final seen = <http.Request>[];
        final c = ApiClient(
          client: http_testing.MockClient((r) async {
            seen.add(r);
            return http.Response('[]', 200);
          }),
          manageSession: true,
          csrfUrl: 'http://api.example.invalid/api/auth/csrf',
        );
        await expectLater(
          c.get('http://other.example.invalid/api/x', financial: true),
          throwsA(predicate((e) => e.toString().contains('[origin]'))),
        );
        expect(seen, isEmpty);
      },
    );
  });

  // ------------------------------------------------------------------ R7
  group('R7: personal category limits are positive when submitted', () {
    final net = _Net.sync(
      (r) => _json({
        'id': 9,
        'userId': 2,
        'year': 2026,
        'month': 12,
        'totalLimit': 5000,
        'categoryLimits': [],
      }, 201),
    );

    test(
      'zero and negative category limits send zero requests; positive is exact',
      () async {
        final repo = ApiBudgetRepo(client: net.client);
        Budget b(int lim) => Budget(
          userId: 2,
          year: 2026,
          month: 12,
          totalLimit: 5000,
          categoryLimits: [CategoryBudgetLimit(categoryId: 3, limit: lim)],
        );
        for (final bad in [0, -5, maxSafe + 1]) {
          await expectLater(
            repo.addBudget(b(bad)),
            throwsArgumentError,
            reason: '$bad',
          );
          await expectLater(
            repo.updateBudget(b(bad).copyWith(id: 9)),
            throwsArgumentError,
            reason: '$bad',
          );
        }
        expect(net.requests, isEmpty);
        await repo.addBudget(b(1));
        expect(
          jsonDecode(
            net.requests.single.body,
          )['categoryLimits'][0]['limitAmount'],
          1,
        );
      },
    );

    test('legacy zero values are still READ; resubmitting them is refused before any request with a clear message', () async {
      final n = _Net.sync(
        (r) => _json([
          {
            'id': 9,
            'userId': 2,
            'year': 2026,
            'month': 12,
            'totalLimit': 5000,
            'categoryLimits': [
              {'categoryId': 3, 'limitAmount': 0},
            ],
          },
        ]),
      );
      final repo = ApiBudgetRepo(client: n.client);
      final existing = (await repo.getBudgets(2)).single;
      expect(existing.categoryLimits.single.limit, 0); // read as stored
      final before = n.requests.length;
      final ctrl = BudgetController(repo, GetBudgetProgress(repo, _NoTx()));
      expect(
        await ctrl.saveBudget(
          userId: 2,
          totalLimit: 6000,
          categoryLimits: existing.categoryLimits,
          existingId: 9,
        ),
        isFalse,
      );
      expect(ctrl.errorMessage, contains('lớn hơn 0'));
      expect(n.requests.length, before);
    });
  });
}

/// Never reached: invalid budget saves must not issue any read either.
class _NoTx implements TransactionRepo {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('unexpected transaction read');
}

Wallet _newWallet() =>
    const Wallet(userId: 2, name: 'W', walletType: 'CASH', balance: 0);
ActivityTemplate _newTemplate() => const ActivityTemplate(
  name: 'n',
  categoryId: 3,
  emoji: 'x',
  isCustom: true,
);
