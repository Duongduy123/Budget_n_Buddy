// Compiled Flutter Web check of the transfer-operation persistence boundary
// (T05): key generation, exact integer JSON round trip near 2^53, and the real
// SharedPreferences (localStorage) store. App entry point, run by
// test/web/run_exact_number_web.js (expects the [web-test] PASS/FAIL protocol).
import 'dart:convert';

import 'package:budget_buddy/core/services/api_ai_parser_service.dart';
import 'package:budget_buddy/core/services/api_client.dart';
import 'package:budget_buddy/core/utils/api_fields.dart';
import 'package:budget_buddy/data/local/member_payment_store.dart';
import 'package:budget_buddy/data/local/savings_goal_store.dart';
import 'package:budget_buddy/data/repos/api_transaction_repo.dart';
import 'package:budget_buddy/data/repos/api_wallet_repo.dart';
import 'package:budget_buddy/features/wallets/presentation/controllers/wallet_controller.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart' as http_testing;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:budget_buddy/data/local/transfer_operation_store.dart';
import 'package:budget_buddy/domain/entities/wallet_transfer_operation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

const int expectedChecks = 17;
int _pass = 0;
int _fail = 0;

void _log(String s) => debugPrint('[web-test] $s');

Future<void> _check(String name, Future<bool> Function() body) async {
  try {
    if (await body()) {
      _pass++;
      _log('PASS $name');
    } else {
      _fail++;
      _log('FAIL $name');
    }
  } catch (e) {
    _fail++;
    _log('FAIL $name (threw $e)');
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SizedBox.shrink());
  _log('BEGIN');
  const max = 9007199254740991;

  await _check('platform is compiled Flutter Web (kIsWeb)', () async => kIsWeb);

  await _check('keys are wt- plus 32 hex characters and unique', () async {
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
    return RegExp(r'^wt-[0-9a-f]{32}$').hasMatch(a.key) && a.key != b.key;
  });

  await _check(
    'the safe maximum amount survives a JSON round trip exactly',
    () async {
      final op = WalletTransferOperation.create(
        userId: 2,
        fromWalletId: 1,
        toWalletId: 3,
        amount: max,
      );
      final back = WalletTransferOperation.fromJson(
        jsonDecode(jsonEncode(op.toJson())),
      );
      return back != null && back.amount == max && back.key == op.key;
    },
  );

  await _check(
    'a stored amount above the safe range is rejected, not repaired',
    () async {
      final op = WalletTransferOperation.create(
        userId: 2,
        fromWalletId: 1,
        toWalletId: 3,
        amount: 5,
      );
      final j = Map<String, dynamic>.from(op.toJson());
      j['amount'] = max + 1;
      final j2 = Map<String, dynamic>.from(op.toJson());
      j2['amount'] = 1.5;
      return WalletTransferOperation.fromJson(jsonDecode(jsonEncode(j))) ==
              null &&
          WalletTransferOperation.fromJson(j2) == null;
    },
  );

  final store = SharedPrefsTransferOperationStore();
  final op = WalletTransferOperation.create(
    userId: 21,
    fromWalletId: 1,
    toWalletId: 3,
    amount: 40000,
  );

  await _check(
    'the real (localStorage) store saves and reloads the operation',
    () async {
      if (!await store.save(op)) return false;
      final back = await SharedPrefsTransferOperationStore().load(21);
      return back != null && back.key == op.key && back.amount == 40000;
    },
  );

  await _check(
    'another account never sees the record',
    () async => await store.load(22) == null,
  );

  await _check(
    'clear with a different key leaves the record; the right key removes it',
    () async {
      await store.clear(21, 'wt-${'0' * 32}');
      if (await store.load(21) == null) return false;
      await store.clear(21, op.key);
      return await store.load(21) == null;
    },
  );

  await _check('conflict state persists across a store re-read', () async {
    final c = op.withState(TransferOpState.conflict);
    await store.save(c);
    final back = await SharedPrefsTransferOperationStore().load(21);
    await store.clear(21, op.key);
    return back?.state == TransferOpState.conflict;
  });

  await _check('overwriting keeps the last save (ordered)', () async {
    final a = WalletTransferOperation.create(
      userId: 23,
      fromWalletId: 1,
      toWalletId: 3,
      amount: 1,
    );
    final b = WalletTransferOperation.create(
      userId: 23,
      fromWalletId: 1,
      toWalletId: 3,
      amount: 2,
    );
    await Future.wait([store.save(a), store.save(b)]);
    final back = await store.load(23);
    await store.clear(23, b.key);
    return back?.key == b.key;
  });

  // ---- FINAL P1 (B03-R5): adversarial RAW stored tokens, real localStorage ----
  String raw({String amount = '40000', String from = '1', String to = '3'}) =>
      '{"v":1,"key":"wt-${'a' * 32}","userId":31,"fromWalletId":$from,'
      '"toWalletId":$to,"amount":$amount,"createdAtMs":1,"state":"unresolved"}';
  final badRecords = <String>[
    raw(amount: '1e3'),
    raw(amount: '40000.0'),
    raw(amount: '9007199254740990.5'),
    raw(amount: '9007199254740992'),
    raw(from: '1e0'),
    raw(to: '3.0'),
    raw(to: '1'),
    '{not json',
  ];
  const storageKey = 'wallet_transfer_pending_user_31';

  await _check('adversarial raw stored tokens are unreadable in the real store (never repaired)', () async {
    final prefs = await SharedPreferences.getInstance();
    final st = SharedPrefsTransferOperationStore();
    for (final bad in badRecords) {
      await prefs.setString(storageKey, bad);
      final r = await st.read(31);
      if (r.status != TransferLoadStatus.unreadable || r.op != null) {
        return false;
      }
      if (await st.create(
            WalletTransferOperation.create(
              userId: 31,
              fromWalletId: 1,
              toWalletId: 3,
              amount: 5,
            ),
          ) !=
          TransferCreate.exists) {
        return false;
      }
      if (prefs.getString(storageKey) != bad) return false;
    }
    await prefs.remove(storageKey);
    return true;
  });

  await _check(
    'a valid exact max-safe raw record is accepted with its key',
    () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(storageKey, raw(amount: '$max'));
      final r = await SharedPrefsTransferOperationStore().read(31);
      await prefs.remove(storageKey);
      return r.status == TransferLoadStatus.found &&
          r.op!.amount == max &&
          r.op!.key == 'wt-${'a' * 32}';
    },
  );

  final posts = <String>[];
  WalletController ctrlWith(
    TransferOperationStore store, {
    bool failPost = false,
  }) {
    final client = ApiClient(
      client: http_testing.MockClient((req) async {
        if (req.method == 'POST' &&
            req.url.path.endsWith('/wallets/transfer')) {
          posts.add(req.body);
          if (failPost) throw Exception('lost response');
        }
        return http.Response(
          jsonEncode([
            for (final id in [1, 3])
              {
                'id': id,
                'userId': 31,
                'name': 'W\$id',
                'walletType': 'CASH',
                'balance': 100,
                'currency': 'VND',
                'linked': false,
                'defaultWallet': false,
              },
          ]),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    return WalletController(ApiWalletRepo(client: client), store: store);
  }

  await _check(
    'controller + real store: an adversarial record causes ZERO transfer POSTs',
    () async {
      final prefs = await SharedPreferences.getInstance();
      for (final bad in badRecords) {
        await prefs.setString(storageKey, bad);
        posts.clear();
        final c = ctrlWith(SharedPrefsTransferOperationStore());
        await c.loadWallets(31);
        final a = await c.recoverTransfer();
        final b = await c.transfer(
          userId: 31,
          fromWalletId: 1,
          toWalletId: 3,
          amount: 5,
        );
        if (a || b || posts.isNotEmpty || !c.transferStorageUnreadable) {
          return false;
        }
        if (prefs.getString(storageKey) != bad) return false;
      }
      await prefs.remove(storageKey);
      return true;
    },
  );

  await _check('controller + real store: a valid record is restored without a POST; recovery resends the identical request once', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(storageKey, raw(amount: '$max'));
    posts.clear();
    final c = ctrlWith(SharedPrefsTransferOperationStore());
    await c.loadWallets(31);
    if (posts.isNotEmpty || c.pendingTransfer?.amount != max) return false;
    final ok = await c.recoverTransfer();
    final body = posts.length == 1
        ? jsonDecode(posts.single) as Map<String, dynamic>
        : null;
    final cleared = prefs.getString(storageKey) == null;
    await prefs.remove(storageKey);
    return ok &&
        body != null &&
        body['amount'] == max &&
        body['idempotencyKey'] == 'wt-${'a' * 32}' &&
        cleared;
  });

  // ---- FINAL P3/P4: other new persistence / parsing boundaries (raw tokens) ----
  Future<bool> rejects(Future<Object?> Function() call) async {
    try {
      await call();
      return false;
    } on ApiDataException {
      return true;
    }
  }

  final badNumbers = [
    '1e3',
    '40000.0',
    '9007199254740990.5',
    '9007199254740992',
  ];

  await _check('payment store: adversarial raw stored numeric tokens are unreadable and never repaired', () async {
    final prefs = await SharedPreferences.getInstance();
    final k = 'member_payment_u41_mp-${'a' * 32}';
    String rec(String amount) =>
        '{"v":1,"key":"mp-${'a' * 32}","userId":41,"debtId":10,'
        '"recipientUserId":7,"fromWalletId":4,"toWalletId":19,'
        '"amount":$amount,"expectedRoutingVersion":"r1:2",'
        '"expectedDebtVersion":4,"recipientName":"L","fromWalletName":"V",'
        '"toWalletName":"W","createdAtMs":1,"state":"unresolved"}';
    for (final bad in badNumbers) {
      await prefs.setString(k, rec(bad));
      final r = await SharedPrefsMemberPaymentStore().read(41);
      if (!r.unreadable || r.ops.isNotEmpty) return false;
      if (prefs.getString(k) != rec(bad)) return false;
    }
    await prefs.setString(k, rec('9007199254740991'));
    final ok = await SharedPrefsMemberPaymentStore().read(41);
    await prefs.remove(k);
    return !ok.unreadable && ok.ops.length == 1 && ok.ops.single.amount == max;
  });

  await _check(
    'savings store: exponent / fractional / unsafe raw tokens are untrusted',
    () async {
      final prefs = await SharedPreferences.getInstance();
      final k = SavingsGoalStore.keyFor(41);
      for (final bad in badNumbers) {
        await prefs.setString(k, '{"title":"t","target":$bad,"saved":0}');
        final r = await SavingsGoalStore().load(41);
        if (r.status != SavingsLoadStatus.unreadable) return false;
      }
      final store = SavingsGoalStore();
      final saved = await store.save(
        41,
        const SavingsGoal(title: 't', target: 9007199254740991, saved: 0),
      );
      final back = await SavingsGoalStore().load(41);
      await prefs.remove(k);
      return saved &&
          back.status == SavingsLoadStatus.found &&
          back.goal!.target == max;
    },
  );

  ApiClient clientReturning(String body) => ApiClient(
    client: http_testing.MockClient(
      (req) async => http.Response(
        body,
        200,
        headers: {'content-type': 'application/json'},
      ),
    ),
  );

  await _check('AI parser: exponent / fractional / unsafe amount tokens are rejected by the compiled decoder', () async {
    for (final bad in badNumbers) {
      final svc = ApiAiParserService(
        client: clientReturning(
          '[{"title":"x","amount":$bad,"categoryId":1,"date":"2026-12-01T10:00:00"}]',
        ),
      );
      if (!await rejects(() => svc.parseExpenses('x'))) return false;
    }
    final good = ApiAiParserService(
      client: clientReturning(
        '[{"title":"a","amount":5000,"categoryId":1,"date":"2026-12-01T10:00:00"},'
        '{"title":"b","amount":7000,"categoryId":null,"date":"2026-12-01T10:00:00"}]',
      ),
    );
    final rows = await good.parseExpenses('x');
    return rows.length == 2 && rows[1].categoryId == null;
  });

  await _check('analytics trend: exponent / fractional money tokens are rejected, valid ones kept', () async {
    for (final bad in badNumbers) {
      final repo = ApiTransactionRepo(
        client: clientReturning(
          '{"monthlyTrend":[{"year":2026,"month":11,"spending":$bad,"budgetLimit":0}]}',
        ),
      );
      if (!await rejects(() => repo.getMonthlyTrend(2))) return false;
    }
    final ok = await ApiTransactionRepo(
      client: clientReturning(
        '{"monthlyTrend":[{"year":2026,"month":11,"spending":9007199254740991,"budgetLimit":0}]}',
      ),
    ).getMonthlyTrend(2);
    return ok.single.spending == max && ok.single.budgetLimit == null;
  });

  _log('SUMMARY pass=$_pass fail=$_fail expected=$expectedChecks');
  _log('RESULT ${_fail == 0 && _pass == expectedChecks ? "OK" : "FAILED"}');
}
