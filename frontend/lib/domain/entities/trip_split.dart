/// A shared expense inside a trip (who paid, who shares it, optional receipt photo).
/// Amounts are whole VND. [id] 0 means "not saved yet".
class TripExpense {
  final int id;
  final int tripId;
  final String title;
  final int amount;
  final String category; // 'dining', 'hotel', 'transport', 'activity', 'shopping', 'other'
  final int payerUserId;
  final String payerName;
  final List<int> splitMembers;
  final String? receiptImageBase64;
  final DateTime date;

  const TripExpense({
    required this.id,
    required this.tripId,
    required this.title,
    required this.amount,
    this.category = 'dining',
    required this.payerUserId,
    this.payerName = '',
    this.splitMembers = const [],
    this.receiptImageBase64,
    required this.date,
  });

  TripExpense copyWith({
    int? id,
    int? tripId,
    String? title,
    int? amount,
    String? category,
    int? payerUserId,
    String? payerName,
    List<int>? splitMembers,
    String? receiptImageBase64,
    DateTime? date,
  }) {
    return TripExpense(
      id: id ?? this.id,
      tripId: tripId ?? this.tripId,
      title: title ?? this.title,
      amount: amount ?? this.amount,
      category: category ?? this.category,
      payerUserId: payerUserId ?? this.payerUserId,
      payerName: payerName ?? this.payerName,
      splitMembers: splitMembers ?? this.splitMembers,
      receiptImageBase64: receiptImageBase64 ?? this.receiptImageBase64,
      date: date ?? this.date,
    );
  }

  factory TripExpense.fromJson(Map<String, dynamic> json) {
    final rawDate = json['date'];
    return TripExpense(
      id: (json['id'] as num).toInt(),
      tripId: (json['tripId'] as num).toInt(),
      title: json['title'] as String,
      amount: (json['amount'] as num).toInt(),
      category: json['category'] as String? ?? 'other',
      payerUserId: (json['payerUserId'] as num).toInt(),
      payerName: json['payerName'] as String? ?? '',
      splitMembers: (json['splitMembers'] as List<dynamic>?)?.map((e) => (e as num).toInt()).toList() ?? const [],
      receiptImageBase64: json['receiptImageBase64'] as String?,
      date: rawDate is String && rawDate.isNotEmpty ? DateTime.parse(rawDate) : DateTime.now(),
    );
  }

  /// Request payload. The acting user is taken from the session on the server.
  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'amount': amount,
      'category': category,
      'payerUserId': payerUserId,
      'splitMembers': splitMembers,
      if (receiptImageBase64 != null && receiptImageBase64!.isNotEmpty) 'receiptImageBase64': receiptImageBase64,
      'date': date.toUtc().toIso8601String(),
    };
  }
}

class SettlementDebt {
  final int fromUserId;
  final String fromUserName;
  final int toUserId;
  final String toUserName;
  final int amount;

  const SettlementDebt({
    required this.fromUserId,
    required this.fromUserName,
    required this.toUserId,
    required this.toUserName,
    required this.amount,
  });

  factory SettlementDebt.fromJson(Map<String, dynamic> json) {
    return SettlementDebt(
      fromUserId: (json['fromUserId'] as num).toInt(),
      fromUserName: json['fromUserName'] as String? ?? '',
      toUserId: (json['toUserId'] as num).toInt(),
      toUserName: json['toUserName'] as String? ?? '',
      amount: (json['amount'] as num).toInt(),
    );
  }
}

class SplitSummary {
  final int totalSpent;
  final Map<int, int> paidByUser;
  final Map<int, int> shareByUser;
  final Map<int, int> netBalanceByUser;
  final List<SettlementDebt> settlementDebts;

  const SplitSummary({
    required this.totalSpent,
    required this.paidByUser,
    required this.shareByUser,
    required this.netBalanceByUser,
    required this.settlementDebts,
  });

  static Map<int, int> _intMap(dynamic raw) {
    final result = <int, int>{};
    if (raw is Map) {
      raw.forEach((k, v) {
        result[int.parse(k.toString())] = (v as num).toInt();
      });
    }
    return result;
  }

  factory SplitSummary.fromJson(Map<String, dynamic> json) {
    final debts = (json['settlementDebts'] as List<dynamic>?)
            ?.map((e) => SettlementDebt.fromJson(e as Map<String, dynamic>))
            .toList() ??
        <SettlementDebt>[];

    return SplitSummary(
      totalSpent: (json['totalSpent'] as num?)?.toInt() ?? 0,
      paidByUser: _intMap(json['paidByUser']),
      shareByUser: _intMap(json['shareByUser']),
      netBalanceByUser: _intMap(json['netBalanceByUser']),
      settlementDebts: debts,
    );
  }

  static const SplitSummary empty = SplitSummary(
    totalSpent: 0,
    paidByUser: {},
    shareByUser: {},
    netBalanceByUser: {},
    settlementDebts: [],
  );
}
