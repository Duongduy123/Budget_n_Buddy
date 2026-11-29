class Transaction {
  final int? id;
  final int userId;
  final int categoryId;
  final int amount; // VND integer
  final DateTime date;
  final String title;
  final String? note;
  final String? paymentMethod;
  final int? walletId;
  final int? tripId;
  final int? paidByUserId;
  final DateTime createdAt;
  final DateTime? updatedAt;

  const Transaction({
    this.id,
    required this.userId,
    required this.categoryId,
    required this.amount,
    required this.date,
    required this.title,
    this.note,
    this.paymentMethod,
    this.walletId,
    this.tripId,
    this.paidByUserId,
    required this.createdAt,
    this.updatedAt,
  });

  Transaction copyWith({
    int? id,
    int? userId,
    int? categoryId,
    int? amount,
    DateTime? date,
    String? title,
    String? note,
    String? paymentMethod,
    int? walletId,
    int? tripId,
    int? paidByUserId,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Transaction(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      categoryId: categoryId ?? this.categoryId,
      amount: amount ?? this.amount,
      date: date ?? this.date,
      title: title ?? this.title,
      note: note ?? this.note,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      walletId: walletId ?? this.walletId,
      tripId: tripId ?? this.tripId,
      paidByUserId: paidByUserId ?? this.paidByUserId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Maps a backend `TransactionDto` (used by the Event transactions endpoint).
  factory Transaction.fromJson(Map<String, dynamic> json) {
    DateTime? parse(dynamic v) =>
        v == null ? null : DateTime.tryParse(v.toString());
    return Transaction(
      id: (json['id'] as num?)?.toInt(),
      userId: (json['userId'] as num).toInt(),
      categoryId: (json['categoryId'] as num).toInt(),
      amount: (json['amount'] as num?)?.toInt() ?? 0,
      date: parse(json['date']) ?? DateTime.now(),
      title: json['title']?.toString() ?? '',
      note: json['note']?.toString(),
      paymentMethod: json['paymentMethod']?.toString(),
      walletId: (json['walletId'] as num?)?.toInt(),
      tripId: (json['tripId'] as num?)?.toInt(),
      paidByUserId: (json['paidByUserId'] as num?)?.toInt(),
      createdAt: parse(json['createdAt']) ?? DateTime.now(),
      updatedAt: parse(json['updatedAt']),
    );
  }
}
