import '../../core/utils/api_fields.dart';
import 'expense_allocation.dart';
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

  /// Canonical shared financial scope (a GroupBudget id: standalone group or
  /// the group of an Event). `tripId` is only the Event compatibility mirror.
  final int? groupBudgetId;
  final int? paidByUserId;

  /// Provenance as stored by the backend: `MANUAL` or `AI` (database check
  /// constraint). Null means not stated; it is never fabricated.
  final String? inputSource;

  /// Mutation input only (never read from a response): the explicit Event
  /// allocation sent inside the same create/update request.
  final ExpenseAllocation? allocation;

  /// Audit timestamps are display data only and are not guaranteed on write
  /// responses: absent is a legitimate state (never fabricated).
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Shared (group) expense: classified by the canonical group scope. A legacy
  /// row that only carries the Event mirror is still shared.
  bool get isGroupScoped => groupBudgetId != null || tripId != null;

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
    this.groupBudgetId,
    this.paidByUserId,
    this.inputSource,
    this.allocation,
    this.createdAt,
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
    int? groupBudgetId,
    int? paidByUserId,
    String? inputSource,
    ExpenseAllocation? allocation,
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
      groupBudgetId: groupBudgetId ?? this.groupBudgetId,
      paidByUserId: paidByUserId ?? this.paidByUserId,
      inputSource: inputSource ?? this.inputSource,
      allocation: allocation ?? this.allocation,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Maps a backend `TransactionDto`. Identity, amount and date are required
  /// and validated exactly (FDI-013/028): nothing is defaulted or truncated.
  /// Audit timestamps are nullable and parsed as UTC; they are never invented.
  factory Transaction.fromJson(Map<String, dynamic> json, {bool write = false}) {
    return Transaction(
      id: ApiFields.id(json, 'id', write: write),
      userId: ApiFields.id(json, 'userId', write: write),
      categoryId: ApiFields.id(json, 'categoryId', write: write),
      amount: ApiFields.money(json, 'amount', write: write),
      date: ApiFields.localDateTime(json, 'date', write: write),
      title: json['title']?.toString() ?? '',
      note: json['note']?.toString(),
      paymentMethod: json['paymentMethod']?.toString(),
      walletId: ApiFields.optionalId(json, 'walletId', write: write),
      tripId: ApiFields.optionalId(json, 'tripId', write: write),
      groupBudgetId: ApiFields.optionalId(json, 'groupBudgetId', write: write),
      paidByUserId: ApiFields.optionalId(json, 'paidByUserId', write: write),
      inputSource: json['inputSource'] is String ? json['inputSource'] as String : null,
      createdAt: ApiFields.optionalUtc(json, 'createdAt', write: write),
      updatedAt: ApiFields.optionalUtc(json, 'updatedAt', write: write),
    );
  }
}
