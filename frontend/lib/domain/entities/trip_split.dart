class TripExpense {
  final String id;
  final String tripId;
  final String title;
  final int amount;
  final String payerUserId;
  final String payerName;
  final List<String> splitMembers;
  final DateTime date;

  const TripExpense({
    required this.id,
    required this.tripId,
    required this.title,
    required this.amount,
    required this.payerUserId,
    required this.payerName,
    this.splitMembers = const [],
    required this.date,
  });

  factory TripExpense.fromJson(Map<String, dynamic> json) {
    return TripExpense(
      id: json['id'] as String,
      tripId: json['tripId'] as String,
      title: json['title'] as String,
      amount: (json['amount'] as num).toInt(),
      payerUserId: json['payerUserId'] as String,
      payerName: json['payerName'] as String,
      splitMembers: (json['splitMembers'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      date: json['date'] != null ? DateTime.parse(json['date'] as String) : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'tripId': tripId,
      'title': title,
      'amount': amount,
      'payerUserId': payerUserId,
      'payerName': payerName,
      'splitMembers': splitMembers,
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
