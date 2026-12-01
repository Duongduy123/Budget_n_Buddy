// Compiled Flutter Web regression for the exact numeric response boundary (R6).
//
// This is an app entry point (NOT a `flutter test` file). It is built with
// dart2js and loaded in headless Chrome by test/web/run_exact_number_web.js,
// which fails on any FAIL line, a wrong platform, a timeout, a page error or any
// request that is not served by the local static host. It exercises the real
// production boundary (ApiClient financial mode -> ExactJson -> repositories ->
// ApiFields) against a stub transport: no backend is contacted.
import 'dart:convert';

import 'package:budget_buddy/core/services/api_client.dart';
import 'package:budget_buddy/core/utils/api_fields.dart';
import 'package:budget_buddy/core/utils/vnd_amount.dart';
import 'package:budget_buddy/data/repos/api_budget_repo.dart';
import 'package:budget_buddy/data/repos/api_template_repo.dart';
import 'package:budget_buddy/data/repos/api_transaction_repo.dart';
import 'package:budget_buddy/data/repos/api_trip_repo.dart';
import 'package:budget_buddy/data/repos/api_wallet_repo.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart' as http_testing;

/// Number of checks the runner expects; a different PASS count fails the run.
const int expectedChecks = 24;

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

ApiClient _client(http.Response Function(http.Request) h) =>
    ApiClient(client: http_testing.MockClient((r) async => h(r)));

http.Response _raw(String body, [int status = 200]) =>
    http.Response.bytes(utf8.encode(body), status);

Future<bool> _rejected(
  Future<Object?> Function() act, {
  bool? unknownWrite,
}) async {
  try {
    await act();
    return false;
  } on ApiDataException catch (e) {
    return unknownWrite == null || e.writeOutcomeUnknown == unknownWrite;
  }
}

Future<Object?> _wallets(String balance) => ApiWalletRepo(
  client: _client(
    (_) => _raw(
      '[{"id":1,"userId":2,"name":"W","walletType":"CASH","balance":$balance,"currency":"VND"}]',
    ),
  ),
).getWallets(2);

Future<Object?> _walletsId(String id) => ApiWalletRepo(
  client: _client(
    (_) => _raw('[{"id":$id,"userId":2,"name":"W","balance":1}]'),
  ),
).getWallets(2);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SizedBox.shrink());
  _log('BEGIN');

  await _check('platform is compiled Flutter Web (kIsWeb)', () async => kIsWeb);

  await _check('premise: a plain decoder normalizes 40000.0, 1e3 and 9007199254740990.5 into ints', () async {
    for (final t in ['40000.0', '1e3', '9007199254740990.5']) {
      final v = (jsonDecode('{"a":$t}') as Map<String, dynamic>)['a'];
      if (v is! int) return false;
    }
    return true;
  });

  await _check(
    'typed input: safe maximum exact, max+1 and max+2 rejected',
    () async {
      return VndAmount.parse('9007199254740991').value == 9007199254740991 &&
          !VndAmount.parse('9007199254740992').isValid &&
          !VndAmount.parse('9007199254740993').isValid;
    },
  );

  for (final t in ['40000.0', '1e3', '1E3', '9007199254740990.5', '1.0e0']) {
    await _check(
      'decimal/exponent/rounding money token $t is rejected',
      () => _rejected(() => _wallets(t)),
    );
  }
  for (final t in [
    '9007199254740992',
    '9007199254740993',
    '9007199254740995',
  ]) {
    await _check(
      'unsafe integer money token $t is rejected',
      () => _rejected(() => _wallets(t)),
    );
  }
  await _check(
    'negative money token -1 is rejected',
    () => _rejected(() => _wallets('-1')),
  );
  await _check(
    'fractional money token 150.5 is rejected',
    () => _rejected(() => _wallets('150.5')),
  );
  await _check(
    'inexact and unsafe ID tokens 5.0 and 9007199254740993 are rejected',
    () async {
      return await _rejected(() => _walletsId('5.0')) &&
          await _rejected(() => _walletsId('9007199254740993'));
    },
  );

  await _check(
    'canonical integers 0, 40000 and the safe maximum are accepted exactly',
    () async {
      for (final t in ['0', '40000', '9007199254740991']) {
        final w = await _wallets(t) as List;
        if (w.length != 1) return false;
      }
      final w = (await _wallets('9007199254740991')) as List;
      return (w.single as dynamic).balance == 9007199254740991;
    },
  );

  await _check('signed netBalance: -250 accepted, -250.0 rejected', () async {
    Future<Object?> s(String n) => ApiTripRepo(
      client: _client((_) => _raw('[{"userId":2,"name":"A","netBalance":$n}]')),
    ).getMemberSummaries(5);
    final ok = (await s('-250')) as List;
    return (ok.single as dynamic).netBalance == -250 &&
        await _rejected(() => s('-250.0'));
  });

  await _check('nullable field stays null; zero amount stays zero', () async {
    final txs = await ApiTransactionRepo(
      client: _client(
        (_) => _raw(
          '[{"id":1,"userId":2,"categoryId":3,"amount":0,"date":"2026-12-01","walletId":null}]',
        ),
      ),
    ).getTransactions(2);
    final t = (txs as List).single as dynamic;
    return t.amount == 0 && t.walletId == null;
  });

  await _check(
    'string content with number-like text is preserved untouched',
    () async {
      final repo = ApiTemplateRepo(
        client: _client(
          (_) => _raw(
            r'[{"id":1,"name":"40000.0 and 1e3 \"q\" \\ [1.5]","categoryId":3,"suggestedAmount":50000,"description":"9007199254740993.5","emoji":"x"}]',
          ),
        ),
      );
      final t = (await repo.getTemplates()).single;
      return t.name == '40000.0 and 1e3 "q" \\ [1.5]' &&
          t.description == '9007199254740993.5' &&
          t.suggestedAmount == 50000;
    },
  );

  await _check(
    'non-JSON 201 to a write is an unknown outcome carrying HTTP 201',
    () async {
      try {
        await ApiWalletRepo(client: _client((_) => _raw('<html>', 201)))
            .createWallet((await _wallets('1') as List).single as dynamic);
        return false;
      } on ApiDataException catch (e) {
        return e.writeOutcomeUnknown && e.statusCode == 201;
      }
    },
  );

  await _check(
    'HTTP 204 is absence for a month budget; empty/null 200 is a data error',
    () async {
      ApiBudgetRepo b(http.Response r) =>
          ApiBudgetRepo(client: _client((_) => r));
      final absent = await b(http.Response('', 204))
          .getBudgetForMonth(2, 2026, 12);
      return absent == null &&
          await _rejected(
            () => b(_raw('', 200)).getBudgetForMonth(2, 2026, 12),
          ) &&
          await _rejected(
            () => b(_raw('null', 200)).getBudgetForMonth(2, 2026, 12),
          );
    },
  );

  await _check('transaction business date with an offset is rejected; offset-free accepted', () async {
    Future<Object?> tx(String d) => ApiTransactionRepo(
      client: _client(
        (_) =>
            _raw('[{"id":1,"userId":2,"categoryId":3,"amount":5,"date":"$d"}]'),
      ),
    ).getTransactions(2);
    await tx('2026-12-01T09:30:00');
    return await _rejected(() => tx('2026-12-01T00:30:00+07:00'));
  });

  await _check('event date-time shape is rejected; YYYY-MM-DD accepted', () async {
    Future<Object?> ev(String d) => ApiTripRepo(
      client: _client(
        (r) => r.url.path.endsWith('/budget')
            ? _raw('{"totalLimit":null}')
            : _raw(
                '[{"id":5,"name":"T","createdBy":2,"startDate":"$d","endDate":"2026-12-02","members":[]}]',
              ),
      ),
    ).getTrips(2);
    await ev('2026-12-01');
    try {
      await ev('2026-12-01T00:00:00');
      return false;
    } on FormatException {
      return true;
    }
  });

  await _check('malformed event detail is an error, 204 is absence', () async {
    ApiTripRepo t(http.Response r) => ApiTripRepo(client: _client((_) => r));
    final absent = await t(http.Response('', 204)).getTripById(5);
    return absent == null &&
        await _rejected(() => t(_raw('[]')).getTripById(5));
  });

  await _check(
    'canonical wallet list with an id token 7 is accepted',
    () async {
      final w = (await _walletsId('7')) as List;
      return (w.single as dynamic).id == 7;
    },
  );

  _log('SUMMARY pass=$_pass fail=$_fail expected=$expectedChecks');
  _log('RESULT ${_fail == 0 && _pass == expectedChecks ? "OK" : "FAILED"}');
}
