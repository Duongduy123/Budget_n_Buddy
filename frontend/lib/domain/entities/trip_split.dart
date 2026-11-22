class TripExpense {
  final String id;
  final String tripId;
  final String title;
  final int amount;
  final String category; // 'dining', 'hotel', 'transport', 'activity', 'shopping', 'other'
  final String payerUserId;
  final String payerName;
  final List<String> splitMembers;
  final String? receiptImageBase64;
  final DateTime date;

  const TripExpense({
    required this.id,
    required this.tripId,
    required this.title,
    required this.amount,
    this.category = 'dining',
    required this.payerUserId,
    required this.payerName,
    this.splitMembers = const [],
    this.receiptImageBase64,
    required this.date,
  });

  TripExpense copyWith({
    String? id,
    String? tripId,
    String? title,
    int? amount,
    String? category,
    String? payerUserId,
    String? payerName,
    List<String>? splitMembers,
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
    return TripExpense(
      id: json['id'] as String,
      tripId: json['tripId'] as String,
      title: json['title'] as String,
      amount: (json['amount'] as num).toInt(),
      category: json['category'] as String? ?? 'dining',
      payerUserId: json['payerUserId'] as String,
      payerName: json['payerName'] as String,
      splitMembers: (json['splitMembers'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      receiptImageBase64: json['receiptImageBase64'] as String?,
      date: json['date'] != null ? DateTime.parse(json['date'] as String) : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'tripId': tripId,
      'title': title,
      'amount': amount,
      'category': category,
      'payerUserId': payerUserId,
      'payerName': payerName,
      'splitMembers': splitMembers,
      'receiptImageBase64': receiptImageBase64,
      'date': date.toIso8601String(),
    };
  }
}

class SettlementDebt {
  final String fromUserId;
  final String fromUserName;
  final String toUserId;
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
      fromUserId: json['fromUserId'] as String,
      fromUserName: json['fromUserName'] as String,
      toUserId: json['toUserId'] as String,
      toUserName: json['toUserName'] as String,
      amount: (json['amount'] as num).toInt(),
    );
  }
}

class SplitSummary {
  final int totalSpent;
  final Map<String, int> paidByUser;
  final Map<String, int> shareByUser;
  final Map<String, int> netBalanceByUser;
  final List<SettlementDebt> settlementDebts;

  const SplitSummary({
    required this.totalSpent,
    required this.paidByUser,
    required this.shareByUser,
    required this.netBalanceByUser,
    required this.settlementDebts,
  });

  factory SplitSummary.fromJson(Map<String, dynamic> json) {
    final paid = <String, int>{};
    if (json['paidByUser'] != null) {
      (json['paidByUser'] as Map<String, dynamic>).forEach((k, v) {
        paid[k] = (v as num).toInt();
      });
    }

    final share = <String, int>{};
    if (json['shareByUser'] != null) {
      (json['shareByUser'] as Map<String, dynamic>).forEach((k, v) {
        share[k] = (v as num).toInt();
      });
    }

    final net = <String, int>{};
    if (json['netBalanceByUser'] != null) {
      (json['netBalanceByUser'] as Map<String, dynamic>).forEach((k, v) {
        net[k] = (v as num).toInt();
      });
    }

    final debts = (json['settlementDebts'] as List<dynamic>?)
            ?.map((e) => SettlementDebt.fromJson(e as Map<String, dynamic>))
            .toList() ??
        [];

    return SplitSummary(
      totalSpent: (json['totalSpent'] as num?)?.toInt() ?? 0,
      paidByUser: paid,
      shareByUser: share,
      netBalanceByUser: net,
      settlementDebts: debts,
    );
  }
}
