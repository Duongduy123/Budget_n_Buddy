import '../../core/utils/api_fields.dart';
import '../../core/utils/vnd_amount.dart';

/// Strict non-negative counter within the exact integer range.
int _count(Map<String, dynamic> j, String key) {
  final v = j[key];
  if (v is int && v >= 0 && v <= VndAmount.maxSafe) return v;
  throw ApiDataException('$key: not a valid non-negative integer');
}

Map<String, dynamic> _object(Map<String, dynamic> j, String key) {
  final v = j[key];
  if (v is Map<String, dynamic>) return v;
  throw ApiDataException('$key: expected an object');
}

/// One person the actor currently owes / is owed by (current snapshot).
class StatisticsCounterparty {
  final int userId;
  final String? name;
  final int receivable;
  final int payable;
  final int debtCount;

  const StatisticsCounterparty({
    required this.userId,
    this.name,
    required this.receivable,
    required this.payable,
    required this.debtCount,
  });

  factory StatisticsCounterparty.fromJson(Map<String, dynamic> j) {
    final rawName = j['name'];
    if (rawName != null && rawName is! String) {
      throw const ApiDataException('name: not a string');
    }
    final trimmed = (rawName as String?)?.trim();
    return StatisticsCounterparty(
      userId: ApiFields.id(j, 'userId'),
      name: (trimmed == null || trimmed.isEmpty) ? null : trimmed,
      receivable: ApiFields.money(j, 'receivable'),
      payable: ApiFields.money(j, 'payable'),
      debtCount: _count(j, 'debtCount'),
    );
  }

  /// Name for display; a missing name is never invented.
  String get label => name ?? 'Thành viên #$userId';
}

/// Personal finance statistics for one calendar month (backend
/// `GET /finance/statistics`). Recorded expenses are the GROSS amounts the
/// actor recorded (the Personal Budget basis) — not wallet cash flow. Debt
/// repayments are money movements, never income or expense. Outstanding
/// receivables/payables are a CURRENT snapshot, not a month-end balance.
class FinanceStatistics {
  final int year;
  final int month;
  final String startDate;
  final String endDateExclusive;
  final String timezone;
  final String currency;
  final DateTime asOf;

  final int grossRecordedExpenses;
  final int recordedTransactionCount;

  final int receivables;
  final int payables;
  final int receivableCount;
  final int payableCount;
  final List<StatisticsCounterparty> counterparties;

  final int repaymentsReceived;
  final int repaymentsSent;
  final int repaymentsReceivedCount;
  final int repaymentsSentCount;

  const FinanceStatistics({
    required this.year,
    required this.month,
    required this.startDate,
    required this.endDateExclusive,
    required this.timezone,
    required this.currency,
    required this.asOf,
    required this.grossRecordedExpenses,
    required this.recordedTransactionCount,
    required this.receivables,
    required this.payables,
    required this.receivableCount,
    required this.payableCount,
    required this.counterparties,
    required this.repaymentsReceived,
    required this.repaymentsSent,
    required this.repaymentsReceivedCount,
    required this.repaymentsSentCount,
  });

  factory FinanceStatistics.fromJson(Map<String, dynamic> j) {
    final period = _object(j, 'period');
    final year = period['year'];
    final month = period['month'];
    if (year is! int || year < 2000 || year > 9999) {
      throw const ApiDataException('period.year: not a valid year');
    }
    if (month is! int || month < 1 || month > 12) {
      throw const ApiDataException('period.month: not a valid month');
    }
    String day(String key) {
      final v = period[key];
      if (v is! String ||
          !ApiFields.isValidIso(v, allowOffset: false, allowTime: false)) {
        throw ApiDataException('period.$key: not a valid YYYY-MM-DD date');
      }
      return v;
    }

    final timezone = period['timezone'];
    if (timezone is! String || timezone.isEmpty) {
      throw const ApiDataException('period.timezone: missing');
    }
    if (j['currency'] != 'VND') {
      throw const ApiDataException('currency: only VND is supported');
    }
    final asOfText = j['asOf'];
    var hasOffset = false;
    if (asOfText is! String ||
        !ApiFields.isValidIso(asOfText, onOffset: (o) => hasOffset = o) ||
        !hasOffset) {
      throw const ApiDataException('asOf: not an offset-bearing timestamp');
    }
    final asOf = DateTime.tryParse(asOfText);
    if (asOf == null) throw const ApiDataException('asOf: not a timestamp');

    final recorded = _object(j, 'recordedExpenses');
    final outstanding = _object(j, 'outstanding');
    final repayments = _object(j, 'debtRepayments');

    final rawCounterparties = outstanding['counterparties'];
    if (rawCounterparties is! List) {
      throw const ApiDataException(
        'outstanding.counterparties: expected a list',
      );
    }
    final people = <StatisticsCounterparty>[];
    final seen = <int>{};
    for (var i = 0; i < rawCounterparties.length; i++) {
      final e = rawCounterparties[i];
      if (e is! Map<String, dynamic>) {
        throw ApiDataException(
          'outstanding.counterparties[$i]: expected an object',
        );
      }
      final p = StatisticsCounterparty.fromJson(e);
      if (!seen.add(p.userId)) {
        throw ApiDataException(
          'outstanding.counterparties: duplicate user ${p.userId}',
        );
      }
      people.add(p);
    }

    final receivables = ApiFields.money(outstanding, 'receivables');
    final payables = ApiFields.money(outstanding, 'payables');
    // The per-person rows must account for the totals exactly; an inconsistent
    // response is a data error, never two numbers that disagree on screen.
    var sumReceivable = 0;
    var sumPayable = 0;
    for (final p in people) {
      sumReceivable += p.receivable;
      sumPayable += p.payable;
    }
    if (sumReceivable != receivables || sumPayable != payables) {
      throw const ApiDataException(
        'outstanding: counterparties do not add up to the totals',
      );
    }

    return FinanceStatistics(
      year: year,
      month: month,
      startDate: day('startDate'),
      endDateExclusive: day('endDateExclusive'),
      timezone: timezone,
      currency: 'VND',
      asOf: asOf,
      grossRecordedExpenses: ApiFields.money(recorded, 'gross'),
      recordedTransactionCount: _count(recorded, 'transactionCount'),
      receivables: receivables,
      payables: payables,
      receivableCount: _count(outstanding, 'receivableCount'),
      payableCount: _count(outstanding, 'payableCount'),
      counterparties: List.unmodifiable(people),
      repaymentsReceived: ApiFields.money(repayments, 'received'),
      repaymentsSent: ApiFields.money(repayments, 'sent'),
      repaymentsReceivedCount: _count(repayments, 'receivedCount'),
      repaymentsSentCount: _count(repayments, 'sentCount'),
    );
  }

  /// People who still owe the actor, largest first (settled ones never appear).
  List<StatisticsCounterparty> get owingMe =>
      (counterparties.where((p) => p.receivable > 0).toList()
        ..sort((a, b) => b.receivable.compareTo(a.receivable)));

  /// People the actor still owes, largest first.
  List<StatisticsCounterparty> get iOwe =>
      (counterparties.where((p) => p.payable > 0).toList()
        ..sort((a, b) => b.payable.compareTo(a.payable)));
}
