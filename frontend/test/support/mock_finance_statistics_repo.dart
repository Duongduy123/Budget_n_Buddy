// Test-only fake of the statistics endpoint (never part of the runtime).
import 'dart:async';

import 'package:budget_buddy/domain/entities/finance_statistics.dart';
import 'package:budget_buddy/domain/repos/finance_statistics_repo.dart';

/// Builds a valid statistics JSON document of the frozen contract.
Map<String, dynamic> statisticsJson({
  int year = 2026,
  int month = 12,
  int gross = 500000,
  int transactionCount = 3,
  int receivables = 400000,
  int payables = 0,
  int receivableCount = 2,
  int payableCount = 0,
  List<Map<String, dynamic>>? counterparties,
  int received = 0,
  int sent = 0,
  int receivedCount = 0,
  int sentCount = 0,
}) {
  return {
    'period': <String, dynamic>{
      'year': year,
      'month': month,
      'startDate': '$year-${month.toString().padLeft(2, '0')}-01',
      'endDateExclusive': month == 12
          ? '${year + 1}-01-01'
          : '$year-${(month + 1).toString().padLeft(2, '0')}-01',
      'timezone': 'Asia/Ho_Chi_Minh',
    },
    'currency': 'VND',
    'asOf': '2026-12-02T10:15:30+07:00',
    'recordedExpenses': <String, dynamic>{'gross': gross, 'transactionCount': transactionCount},
    'outstanding': <String, dynamic>{
      'receivables': receivables,
      'payables': payables,
      'receivableCount': receivableCount,
      'payableCount': payableCount,
      'counterparties':
          counterparties ??
          [
            {
              'userId': 2,
              'name': 'Bình',
              'receivable': 250000,
              'payable': 0,
              'debtCount': 1,
            },
            {
              'userId': 3,
              'name': 'Chi',
              'receivable': 150000,
              'payable': 0,
              'debtCount': 1,
            },
          ],
    },
    'debtRepayments': <String, dynamic>{
      'received': received,
      'sent': sent,
      'receivedCount': receivedCount,
      'sentCount': sentCount,
    },
  };
}

/// Scriptable fake: returns [next] (or throws [error]) and counts reads. A
/// [gate] makes the next read wait until completed (stale-response tests).
class MockFinanceStatisticsRepo implements FinanceStatisticsRepo {
  Map<String, dynamic> Function(int year, int month) builder = (y, m) =>
      statisticsJson(year: y, month: m);
  Object? error;
  Completer<void>? gate;
  final List<(int, int)> requests = [];

  @override
  Future<FinanceStatistics> load({
    required int year,
    required int month,
  }) async {
    requests.add((year, month));
    final g = gate;
    if (g != null) await g.future;
    if (error != null) throw error!;
    return FinanceStatistics.fromJson(builder(year, month));
  }
}
