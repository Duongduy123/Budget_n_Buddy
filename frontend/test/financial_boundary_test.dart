// FDI-BATCH-02 / T02 + T06: financial request and response boundaries.
// Test-only HTTP stubs and dummy data; no network.
import 'dart:convert';

import 'package:budget_buddy/core/services/api_client.dart';
import 'package:budget_buddy/core/utils/api_fields.dart';
import 'package:budget_buddy/data/repos/api_auth_repo.dart';
import 'package:budget_buddy/data/repos/api_budget_repo.dart';
import 'package:budget_buddy/data/repos/api_template_repo.dart';
import 'package:budget_buddy/data/repos/api_transaction_repo.dart';
import 'package:budget_buddy/data/repos/api_trip_repo.dart';
import 'package:budget_buddy/data/repos/api_wallet_repo.dart';
import 'package:budget_buddy/domain/entities/activity_template.dart';
import 'package:budget_buddy/domain/entities/budget.dart';
import 'package:budget_buddy/domain/entities/transaction.dart';
import 'package:budget_buddy/domain/entities/user.dart';
import 'package:budget_buddy/domain/entities/wallet.dart';
import 'package:budget_buddy/features/budgets/presentation/controllers/budget_controller.dart';
import 'package:budget_buddy/features/wallets/presentation/controllers/wallet_controller.dart';
import 'package:budget_buddy/domain/repos/transaction_repo.dart';
import 'package:budget_buddy/domain/usecases/budget_usecases.dart';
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
  int get count => requests.length;
}

http.Response _json(Object? body, [int status = 200]) =>
    http.Response(jsonEncode(body), status);

Map<String, dynamic> _tx([Map<String, dynamic>? o]) => {
  'id': 1,
  'userId': 2,
  'categoryId': 3,
  'amount': 50000,
  'date': '2026-12-01',
  'title': 't',
  'createdAt': '2026-12-01T00:00:00',
  ...?o,
};
Map<String, dynamic> _wallet([Map<String, dynamic>? o]) => {
  'id': 1,
  'userId': 2,
  'name': 'W',
  'walletType': 'CASH',
  'balance': 0,
  'currency': 'VND',
  'linked': false,
  'defaultWallet': false,
  ...?o,
};
Map<String, dynamic> _budget([Map<String, dynamic>? o]) => {
  'id': 1,
  'userId': 2,
  'year': 2026,
  'month': 12,
  'totalLimit': 5000000,
  'categoryLimits': [],
  ...?o,
};

Wallet _newWallet({int balance = 0}) =>
    Wallet(userId: 2, name: 'W', walletType: 'CASH', balance: balance);
Transaction _newTx(int amount) => Transaction(
  userId: 2,
  categoryId: 3,
  amount: amount,
  date: DateTime(2026, 12, 1),
  title: 't',
  createdAt: DateTime(2026, 12, 1),
);
Budget _newBudget({
  int total = 1000,
  List<CategoryBudgetLimit> limits = const [],
}) => Budget(
  userId: 2,
  year: 2026,
  month: 12,
  totalLimit: total,
  categoryLimits: limits,
  createdAt: DateTime(2026, 12, 1),
);

final Matcher dataError = throwsA(isA<ApiDataException>());

void main() {
  // ===================================================================== T02
  group('T02: invalid amounts send zero requests (repository boundary)', () {
    test(
      'wallet opening balance: unsafe or negative is refused, zero is allowed',
      () async {
        final net = _Net((r) => _json(_wallet()));
        final repo = ApiWalletRepo(client: net.client);
        await expectLater(
          repo.createWallet(_newWallet(balance: maxSafe + 1)),
          throwsArgumentError,
        );
        await expectLater(
          repo.createWallet(_newWallet(balance: -1)),
          throwsArgumentError,
        );
        expect(net.count, 0);
        await repo.createWallet(_newWallet(balance: 0)); // documented zero
        expect(jsonDecode(net.requests.single.body)['balance'], 0);
      },
    );

    test('transfer: zero, negative and unsafe amounts are refused', () async {
      final net = _Net((r) => _json([]));
      final repo = ApiWalletRepo(client: net.client);
      for (final a in [0, -5, maxSafe + 1, maxSafe + 2]) {
        await expectLater(
          repo.transfer(userId: 2, fromWalletId: 1, toWalletId: 3, amount: a),
          throwsArgumentError,
          reason: 'amount $a',
        );
      }
      expect(net.count, 0);
    });

    test('transaction: zero and unsafe amounts are refused', () async {
      final net = _Net((r) => _json(_tx()));
      final repo = ApiTransactionRepo(client: net.client);
      for (final a in [0, -1, maxSafe + 1]) {
        await expectLater(repo.addTransaction(_newTx(a)), throwsArgumentError);
        await expectLater(
          repo.updateTransaction(_newTx(a).copyWith(id: 1)),
          throwsArgumentError,
        );
      }
      expect(net.count, 0);
    });

    test('budget: total and every personal category limit must be positive and safe', () async {
      final net = _Net((r) => _json(_budget()));
      final repo = ApiBudgetRepo(client: net.client);
      await expectLater(
        repo.addBudget(_newBudget(total: 0)),
        throwsArgumentError,
      );
      await expectLater(
        repo.addBudget(_newBudget(total: maxSafe + 1)),
        throwsArgumentError,
      );
      await expectLater(
        repo.addBudget(
          _newBudget(
            limits: [
              const CategoryBudgetLimit(categoryId: 3, limit: maxSafe + 1),
            ],
          ),
        ),
        throwsArgumentError,
      );
      // Contract section 3: personal category limits are positive; zero and
      // negative submissions never leave the client.
      for (final bad in [0, -1]) {
        await expectLater(
          repo.addBudget(
            _newBudget(
              limits: [CategoryBudgetLimit(categoryId: 3, limit: bad)],
            ),
          ),
          throwsArgumentError,
          reason: 'limit $bad',
        );
      }
      expect(net.count, 0);
      await repo.addBudget(
        _newBudget(
          limits: [const CategoryBudgetLimit(categoryId: 3, limit: 250000)],
        ),
      );
      final body = jsonDecode(net.requests.single.body) as Map<String, dynamic>;
      expect(body['categoryLimits'][0]['limitAmount'], 250000);
    });

    test(
      'template suggestion: null is allowed, zero or unsafe is refused',
      () async {
        final net = _Net((r) => _json({'id': 1, 'name': 'n', 'categoryId': 3}));
        final repo = ApiTemplateRepo(client: net.client);
        ActivityTemplate t(int? a) => ActivityTemplate(
          name: 'n',
          categoryId: 3,
          suggestedAmount: a,
          emoji: 'x',
          isCustom: true,
        );
        await expectLater(repo.addTemplate(t(0)), throwsArgumentError);
        await expectLater(
          repo.addTemplate(t(maxSafe + 1)),
          throwsArgumentError,
        );
        expect(net.count, 0);
        await repo.addTemplate(t(null));
        expect(jsonDecode(net.requests.single.body)['suggestedAmount'], isNull);
      },
    );

    test(
      'event limits: unsafe values and a zero category limit are refused before any request',
      () async {
        final net = _Net((r) => http.Response('', 204));
        final repo = ApiTripRepo(client: net.client);
        await expectLater(
          repo.updateBudgetLimit(5, maxSafe + 1),
          throwsArgumentError,
        );
        await expectLater(repo.updateBudgetLimit(5, 0), throwsArgumentError);
        await expectLater(
          repo.setGroupCategoryLimit(5, 3, maxSafe + 1),
          throwsArgumentError,
        );
        // Final delivery P3: submitted category limits are positive (the backend
        // rejects zero), so zero is refused locally for the newly enabled editor.
        await expectLater(
          repo.setGroupCategoryLimit(5, 3, 0),
          throwsArgumentError,
        );
        expect(net.count, 0);
        await repo.setGroupCategoryLimit(5, 3, 1);
        await repo.updateBudgetLimit(
          5,
          null,
        ); // documented nullable: clears the limit
        expect(net.count, 2);
      },
    );
  });

  group('T02: exact integer JSON payloads', () {
    test(
      'the safe maximum goes out as a JSON integer, IDs unchanged',
      () async {
        // Contracted success response: the source and destination WalletDto objects.
        final net = _Net(
          (r) => _json([
            _wallet({'id': 11}),
            _wallet({'id': 22}),
          ]),
        );
        await ApiWalletRepo(client: net.client).transfer(
          userId: 2,
          fromWalletId: 11,
          toWalletId: 22,
          amount: maxSafe,
        );
        final req = net.requests.single;
        expect(req.body, contains('"amount":9007199254740991'));
        expect(req.body, isNot(contains('9007199254740991.')));
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        expect(body['amount'], isA<int>());
        expect(body['amount'], maxSafe);
        expect(body['fromWalletId'], 11);
        expect(body['toWalletId'], 22);
      },
    );

    test('transaction amount is sent unchanged as an integer', () async {
      final net = _Net((r) => _json(_tx({'amount': 40000})));
      await ApiTransactionRepo(client: net.client)
          .addTransaction(_newTx(40000));
      final body = jsonDecode(net.requests.single.body) as Map<String, dynamic>;
      expect(body['amount'], 40000);
      expect(body['amount'], isA<int>());
    });
  });

  group('T02: controllers never change state for an invalid amount', () {
    test('wallet transfer with an unsafe amount: false, state untouched, no request', () async {
      final net = _Net((r) => _json([_wallet()]));
      final ctrl = WalletController(ApiWalletRepo(client: net.client));
      await ctrl.loadWallets(2);
      final before = net.count;
      final ok = await ctrl.transfer(
        userId: 2,
        fromWalletId: 1,
        toWalletId: 3,
        amount: maxSafe + 1,
      );
      expect(ok, isFalse);
      expect(net.count, before); // no transfer and no reload request
      expect(ctrl.wallets.length, 1);
    });

    test('budget save with unsafe or zero limit: false, no request', () async {
      final net = _Net((r) => _json(_budget()));
      final repo = ApiBudgetRepo(client: net.client);
      final ctrl = BudgetController(repo, _NoProgress(repo));
      for (final v in [0, maxSafe + 1]) {
        expect(
          await ctrl.saveBudget(
            userId: 2,
            totalLimit: v,
            categoryLimits: const [],
          ),
          isFalse,
        );
      }
      expect(net.count, 0);
      expect(ctrl.budgets, isEmpty);
    });
  });

  // ===================================================================== T06
  group('T06: transactions', () {
    Future<List<Transaction>> list(Object? body) =>
        ApiTransactionRepo(client: _Net((r) => _json(body)).client)
            .getTransactions(2);

    test('a canonical response is accepted exactly', () async {
      final tx = (await list([_tx()])).single;
      expect([tx.id, tx.userId, tx.categoryId, tx.amount], [1, 2, 3, 50000]);
      expect(tx.date, DateTime.parse('2026-12-01'));
      expect(tx.walletId, isNull);
      expect(tx.note, isNull);
    });

    test(
      'the safe maximum amount is accepted; maximum + 1 is a data error',
      () async {
        expect(
          (await list([
            _tx({'amount': maxSafe}),
          ])).single.amount,
          maxSafe,
        );
        await expectLater(
          list([
            _tx({'amount': maxSafe + 1}),
          ]),
          dataError,
        );
      },
    );

    test(
      'zero amount keeps its meaning and is not treated as missing',
      () async {
        expect(
          (await list([
            _tx({'amount': 0}),
          ])).single.amount,
          0,
        );
      },
    );

    for (final bad in <String, Object?>{
      'fractional amount': 150.5,
      'string amount': '100',
      'negative amount': -1,
      'bool amount': true,
      'null amount': null,
      'exponent amount': 1e3 + 0.5,
    }.entries) {
      test('rejects ${bad.key}', () async {
        await expectLater(
          list([
            _tx({'amount': bad.value}),
          ]),
          dataError,
        );
      });
    }

    test(
      'missing amount / id / userId / categoryId / date are data errors',
      () async {
        for (final k in ['amount', 'id', 'userId', 'categoryId', 'date']) {
          final j = _tx()..remove(k);
          await expectLater(list([j]), dataError, reason: 'missing $k');
        }
      },
    );

    test(
      'invalid or non-positive identity and malformed dates are data errors',
      () async {
        for (final o in [
          {'id': 0},
          {'id': -4},
          {'id': 1.5},
          {'id': '7'},
          {'userId': 0},
          {'categoryId': 'x'},
          {'walletId': 0},
          {'tripId': 2.5},
          {'date': 'not-a-date'},
          {'date': 20261201},
          {'createdAt': 'bad'},
        ]) {
          await expectLater(list([_tx(o)]), dataError, reason: '$o');
        }
      },
    );

    test('nullable optionals stay null; a valid optional is kept', () async {
      final tx = (await list([
        _tx({'walletId': null, 'tripId': 9, 'updatedAt': null}),
      ])).single;
      expect(tx.walletId, isNull);
      expect(tx.tripId, 9);
      expect(tx.updatedAt, isNull);
    });

    test(
      'non-list 2xx, non-object element and non-JSON are explicit errors',
      () async {
        await expectLater(list({'not': 'a list'}), dataError);
        await expectLater(list('text'), dataError);
        await expectLater(list([_tx(), 'oops']), dataError); // never skipped
        await expectLater(list(null), dataError);
        final bad = ApiTransactionRepo(
          client: _Net((r) => http.Response('<html>', 200)).client,
        );
        await expectLater(bad.getTransactions(2), throwsA(anything));
      },
    );

    test('a legitimate empty list stays empty', () async {
      expect(await list([]), isEmpty);
    });

    test(
      'summary: missing/malformed totals are errors, a real zero stays zero',
      () async {
        Future<int> total(Object? b) =>
            ApiTransactionRepo(client: _Net((r) => _json(b)).client)
                .getTotalSpendingForMonth(2, 2026, 12);
        expect(await total({'totalSpending': 0}), 0);
        expect(await total({'totalSpending': maxSafe}), maxSafe);
        await expectLater(total({}), dataError);
        await expectLater(total(null), dataError);
        await expectLater(total({'totalSpending': 12.5}), dataError);
        await expectLater(total({'totalSpending': maxSafe + 1}), dataError);
        await expectLater(total([1]), dataError);
      },
    );

    test(
      'category spending: absent is empty; bad keys/values are errors',
      () async {
        Future<Map<int, int>> by(Object? b) =>
            ApiTransactionRepo(client: _Net((r) => _json(b)).client)
                .getSpendingByCategory(2, 2026, 12);
        expect(await by({'totalSpending': 0}), isEmpty);
        expect(
          await by({
            'categorySpending': {'3': 1000},
          }),
          {3: 1000},
        );
        await expectLater(
          by({
            'categorySpending': {'x': 1},
          }),
          dataError,
        );
        await expectLater(
          by({
            'categorySpending': {'3': 1.5},
          }),
          dataError,
        );
        await expectLater(
          by({
            'categorySpending': [1],
          }),
          dataError,
        );
      },
    );

    test('a malformed create response: unknown write outcome, one request, no replay', () async {
      final net = _Net((r) => _json({'amount': 'oops'}));
      final repo = ApiTransactionRepo(client: net.client);
      Object? caught;
      try {
        await repo.addTransaction(_newTx(5000));
      } catch (e) {
        caught = e;
      }
      expect(caught, isA<ApiDataException>());
      expect((caught as ApiDataException).writeOutcomeUnknown, isTrue);
      expect(caught.toString(), contains('chưa xác định'));
      expect(net.count, 1);
    });
  });

  group('T06: wallets', () {
    Future<List<Wallet>> list(Object? body) =>
        ApiWalletRepo(client: _Net((r) => _json(body)).client).getWallets(2);

    test(
      'canonical wallets are accepted; zero balance is a real zero',
      () async {
        final w = (await list([
          _wallet({'balance': 0}),
        ])).single;
        expect([w.id, w.userId, w.balance], [1, 2, 0]);
        expect(
          (await list([
            _wallet({'balance': maxSafe}),
          ])).single.balance,
          maxSafe,
        );
      },
    );

    test(
      'no fallback owner or balance: missing/invalid fields are data errors',
      () async {
        for (final k in ['id', 'userId', 'balance']) {
          await expectLater(
            list([_wallet()..remove(k)]),
            dataError,
            reason: 'missing $k',
          );
        }
        for (final o in [
          {'userId': 0},
          {'userId': '2'},
          {'balance': 10.5},
          {'balance': -1},
          {'balance': maxSafe + 1},
          {'balance': '5'},
          {'lastSyncedAt': 'nope'},
        ]) {
          await expectLater(list([_wallet(o)]), dataError, reason: '$o');
        }
      },
    );

    test(
      'malformed rows are never silently skipped; non-list is an error',
      () async {
        await expectLater(list([_wallet(), 7]), dataError);
        await expectLater(list({'wallets': []}), dataError);
        expect(await list([]), isEmpty);
      },
    );

    test(
      'create with a malformed response is an unknown outcome, not a success',
      () async {
        final net = _Net((r) => _json({'id': 1}));
        final ctrl = WalletController(ApiWalletRepo(client: net.client));
        final ok = await ctrl.createWallet(_newWallet());
        expect(ok, isFalse);
        expect(ctrl.error, contains('chưa xác định'));
        expect(net.count, 1); // no replay
        expect(ctrl.wallets, isEmpty); // nothing invented
      },
    );
  });

  group('T06: budgets', () {
    ApiBudgetRepo repo(Object? b, [int s = 200]) => ApiBudgetRepo(
      client: _Net((r) => b == null ? http.Response('', s) : _json(b, s))
          .client,
    );

    test(
      'canonical budget: zero category limit and optional list keep meaning',
      () async {
        final b = (await repo([
          _budget({
            'categoryLimits': [
              {'categoryId': 3, 'limitAmount': 0},
              {'categoryId': 4, 'limit': 250000},
            ],
          }),
        ]).getBudgets(2)).single;
        expect(b.totalLimit, 5000000);
        expect(b.categoryLimits.map((l) => l.limit), [0, 250000]);
        final none = (await repo([
          _budget()..remove('categoryLimits'),
        ]).getBudgets(2)).single;
        expect(none.categoryLimits, isEmpty);
        expect(
          (await repo([
            _budget({'totalLimit': 0}),
          ]).getBudgets(2)).single.totalLimit,
          0,
        );
      },
    );

    test('a month without a budget (204) is null, not an error', () async {
      expect(await repo(null, 204).getBudgetForMonth(2, 2026, 12), isNull);
    });

    test('missing/invalid required fields are data errors', () async {
      for (final k in ['id', 'userId', 'year', 'month', 'totalLimit']) {
        await expectLater(
          repo([_budget()..remove(k)]).getBudgets(2),
          dataError,
          reason: k,
        );
      }
      for (final o in [
        {'month': 0}, {'month': 13}, {'month': 1.5}, {'year': '2026'},
        {'totalLimit': 1.5}, {'totalLimit': -1}, {'totalLimit': maxSafe + 1},
        {'categoryLimits': 'x'},
        {
          'categoryLimits': ['x'],
        },
        {
          'categoryLimits': [
            {'categoryId': 3},
          ],
        }, // limit missing
        {
          'categoryLimits': [
            {'categoryId': 3, 'limitAmount': 2.5},
          ],
        },
        {
          'categoryLimits': [
            {'categoryId': 0, 'limitAmount': 5},
          ],
        },
      ]) {
        await expectLater(
          repo([_budget(o)]).getBudgets(2),
          dataError,
          reason: '$o',
        );
      }
    });

    test('non-list, non-object and write-shape failures', () async {
      await expectLater(repo({'a': 1}).getBudgets(2), dataError);
      await expectLater(repo([1]).getBudgets(2), dataError);
      await expectLater(repo([1]).getBudgetForMonth(2, 2026, 12), dataError);
      Object? caught;
      try {
        await repo(['x']).addBudget(_newBudget());
      } catch (e) {
        caught = e;
      }
      expect((caught as ApiDataException).writeOutcomeUnknown, isTrue);
    });
  });

  group('T06: templates', () {
    ApiTemplateRepo repo(Object? b) =>
        ApiTemplateRepo(client: _Net((r) => _json(b)).client);
    Map<String, dynamic> tpl([Map<String, dynamic>? o]) => {
      'id': 1,
      'name': 'n',
      'categoryId': 3,
      ...?o,
    };

    test('nullable suggestion and description keep their meaning', () async {
      final t = (await repo([
        tpl({'suggestedAmount': null, 'description': null}),
      ]).getTemplates()).single;
      expect(t.suggestedAmount, isNull);
      expect(t.description, isNull);
      expect(
        (await repo([
          tpl({'suggestedAmount': 45000}),
        ]).getTemplates()).single.suggestedAmount,
        45000,
      );
    });

    test(
      'no fallback category: missing/invalid identity and money are errors',
      () async {
        for (final k in ['id', 'categoryId']) {
          await expectLater(
            repo([tpl()..remove(k)]).getTemplates(),
            dataError,
            reason: k,
          );
        }
        for (final o in [
          {'categoryId': 0},
          {'suggestedAmount': 1.5},
          {'suggestedAmount': maxSafe + 1},
          {'suggestedAmount': '5'},
          {'suggestedAmount': -1},
        ]) {
          await expectLater(
            repo([tpl(o)]).getTemplates(),
            dataError,
            reason: '$o',
          );
        }
        await expectLater(repo({'x': 1}).getTemplates(), dataError);
        await expectLater(repo([tpl(), 5]).getTemplates(), dataError);
      },
    );
  });

  group('T06: profile response', () {
    final user = User(
      id: 2,
      name: 'Submitted',
      email: 'a@b.c',
      createdAt: DateTime(2026, 1, 1),
    );
    Map<String, dynamic> me([Map<String, dynamic>? o]) => {
      'id': 2,
      'name': 'Server',
      'email': 'a@b.c',
      'createdAt': '2026-01-01T00:00:00',
      ...?o,
    };

    test('a canonical response is returned as the confirmed state', () async {
      final repo = ApiAuthRepo(client: _Net((r) => _json(me())).client);
      expect((await repo.updateProfile(user)).name, 'Server');
    });

    test(
      'a malformed 2xx never returns the submitted user as confirmed',
      () async {
        for (final body in <Object?>[[], 'ok', null, 7]) {
          final net = _Net(
            (r) => body == null ? http.Response('', 200) : _json(body),
          );
          final repo = ApiAuthRepo(client: net.client);
          Object? caught;
          User? result;
          try {
            result = await repo.updateProfile(user);
          } catch (e) {
            caught = e;
          }
          expect(result, isNull, reason: 'body=$body');
          expect(caught, isA<ApiDataException>(), reason: 'body=$body');
          expect((caught as ApiDataException).writeOutcomeUnknown, isTrue);
          expect(net.count, 1);
        }
      },
    );

    test('a response without a valid id is a data error', () async {
      for (final o in [
        {'id': null},
        {'id': 0},
        {'id': '2'},
      ]) {
        final repo = ApiAuthRepo(client: _Net((r) => _json(me(o))).client);
        await expectLater(repo.updateProfile(user), dataError, reason: '$o');
      }
    });
  });

  group('T06: events, member summaries and limits', () {
    test('summary figures: exact integers; absent keeps the documented 0; negative net allowed', () async {
      final repo = ApiTripRepo(
        client: _Net(
          (r) => _json([
            {'userId': 2, 'name': 'A', 'totalPaid': 1000, 'netBalance': -250},
            {'userId': 3, 'name': 'B'},
          ]),
        ).client,
      );
      final s = await repo.getMemberSummaries(5);
      expect(s![0].netBalance, -250);
      expect(s[1].totalPaid, 0);
    });

    test('fractional, unsafe or non-numeric summary values and bad ids are data errors', () async {
      for (final o in [
        {'totalPaid': 10.5},
        {'fairShare': '5'},
        {'outstandingPayable': -1},
        {'unallocatedAmount': maxSafe + 1},
        {'netBalance': maxSafe + 1},
        {'userId': 0},
      ]) {
        final repo = ApiTripRepo(
          client: _Net(
            (r) => _json([
              {'userId': 2, 'name': 'A', ...o},
            ]),
          ).client,
        );
        await expectLater(repo.getMemberSummaries(5), dataError, reason: '$o');
      }
    });

    test(
      'event transactions: non-list and bad rows are errors, empty stays empty',
      () async {
        Future<List<Transaction>?> get(Object b) =>
            ApiTripRepo(client: _Net((r) => _json(b)).client)
                .getEventTransactions(5);
        expect(await get([]), isEmpty);
        expect(
          (await get([
            _tx({'tripId': 5}),
          ]))!.single.tripId,
          5,
        );
        await expectLater(get({'a': 1}), dataError);
        await expectLater(
          get([
            _tx({'amount': 1.5}),
          ]),
          dataError,
        );
        await expectLater(get([_tx(), 3]), dataError);
      },
    );

    test('an event total limit above the safe bound is rejected', () async {
      final repo = ApiTripRepo(
        client: _Net(
          (r) => _json([
            {
              'id': 5,
              'name': 'Trip',
              'createdBy': 2,
              'startDate': '2026-12-01',
              'endDate': '2026-12-03',
              'totalLimit': maxSafe + 1,
              'members': [],
            },
          ]),
        ).client,
      );
      await expectLater(repo.getTrips(2), throwsA(isA<FormatException>()));
    });
  });
}

class _NoProgress extends GetBudgetProgress {
  _NoProgress(ApiBudgetRepo repo) : super(repo, _NullTx());
}

/// Never reached: invalid budget saves must not issue any read either.
class _NullTx implements TransactionRepo {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('unexpected transaction read');
}
