import '../../core/utils/api_fields.dart';
import '../../core/utils/vnd_amount.dart';
class Trip {
  final int? id;
  final String name;
  final int ownerId;
  final DateTime startDate;
  final DateTime? endDate;
  final int? budgetLimit; // VND integer, optional
  final String? description;
  final List<TripMember> members;
  final DateTime? createdAt;
  final int? groupBudgetId;
  /// Parent friend group, or null for an event that belongs to no group.
  final int? groupId;

  const Trip({
    this.id,
    required this.name,
    required this.ownerId,
    required this.startDate,
    this.endDate,
    this.budgetLimit,
    this.description,
    this.members = const [],
    this.createdAt,
    this.groupBudgetId,
    this.groupId,
  });

  Trip copyWith({
    int? id,
    String? name,
    int? ownerId,
    DateTime? startDate,
    DateTime? endDate,
    int? budgetLimit,
    String? description,
    List<TripMember>? members,
    DateTime? createdAt,
    int? groupBudgetId,
    int? groupId,
  }) {
    return Trip(
      id: id ?? this.id,
      name: name ?? this.name,
      ownerId: ownerId ?? this.ownerId,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      budgetLimit: budgetLimit ?? this.budgetLimit,
      description: description ?? this.description,
      members: members ?? this.members,
      createdAt: createdAt ?? this.createdAt,
      groupBudgetId: groupBudgetId ?? this.groupBudgetId,
      groupId: groupId ?? this.groupId,
    );
  }

  factory Trip.fromJson(
    Map<String, dynamic> json, {
    int? budgetLimit,
    // True when [budgetLimit] is an authoritative value even if null (explicit
    // tracking-only); false means no override was supplied.
    bool budgetLimitOverride = false,
    List<TripMember>? members,
  }) {
    DateTime parseDate(dynamic val, String fieldName) {
      if (val is String &&
          ApiFields.isValidIso(val, allowOffset: false, allowTime: false)) {
        return DateTime.parse(val);
      }
      throw FormatException('$fieldName is required and must be an ISO date String, got ${val.runtimeType}');
    }

    final id = _parseStrictNullablePositiveInt(json['id'], 'id');

    final ownerVal = json['createdBy'] ?? json['ownerId'];
    if (ownerVal == null) {
      throw const FormatException('Trip ownerId/createdBy is required');
    }
    final int ownerId = _parseStrictPositiveInt(ownerVal, 'ownerId/createdBy');

    // Every PRESENT response limit is validated (exact positive integer; a
    // marker or fraction is rejected) whether or not an override is supplied.
    final rawLim = json['totalLimit'] ?? json['budgetLimit'];
    final int? embeddedLimit = rawLim == null
        ? null
        : _parseStrictPositiveInt(rawLim, 'totalLimit/budgetLimit');
    int? totalLimit = embeddedLimit;
    if (budgetLimitOverride) {
      if (budgetLimit != null &&
          (budgetLimit <= 0 || budgetLimit > VndAmount.maxSafe)) {
        throw FormatException('budgetLimit must be a positive integer, got $budgetLimit');
      }
      totalLimit = budgetLimit; // may be an explicit authoritative null
    } else if (budgetLimit != null) {
      if (budgetLimit <= 0 || budgetLimit > VndAmount.maxSafe) {
        throw FormatException('budgetLimit must be a positive integer, got $budgetLimit');
      }
      totalLimit = budgetLimit;
    }

    List<TripMember> memberList = members ?? const [];
    if (members == null && json['members'] is List) {
      memberList = (json['members'] as List)
          .whereType<Map<String, dynamic>>()
          .map((m) => TripMember.fromJson(m))
          .toList();
    }

    final groupBudgetId = _parseStrictNullablePositiveInt(json['groupBudgetId'], 'groupBudgetId');
    final groupId = _parseStrictNullablePositiveInt(json['groupId'], 'groupId');

    final startDate = parseDate(json['startDate'], 'startDate');
    final endDate = parseDate(json['endDate'], 'endDate');
    if (endDate.isBefore(startDate)) {
      throw const FormatException('Trip endDate cannot be before startDate');
    }

    final rawName = json['name'];
    if (rawName is! String || rawName.trim().isEmpty) {
      throw const FormatException('Trip name is required and cannot be empty');
    }

    final createdAt = ApiFields.optionalUtc(json, 'createdAt'); // never invented

    return Trip(
      id: id,
      name: rawName.trim(),
      ownerId: ownerId,
      startDate: startDate,
      endDate: endDate,
      budgetLimit: totalLimit,
      description: json['description'] as String?,
      members: memberList,
      createdAt: createdAt,
      groupBudgetId: groupBudgetId,
      groupId: groupId,
    );
  }

  Map<String, dynamic> toJson() {
    String formatDate(DateTime dt) =>
        '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

    return {
      if (id != null) 'id': id,
      'name': name,
      'startDate': formatDate(startDate),
      if (endDate != null) 'endDate': formatDate(endDate!),
      if (budgetLimit != null) 'totalLimit': budgetLimit,
      'createdBy': ownerId,
      if (groupBudgetId != null) 'groupBudgetId': groupBudgetId,
      if (description != null) 'description': description,
    };
  }
}

int _parseStrictPositiveInt(dynamic val, String fieldName) {
  if (val is int && val > 0 && val <= VndAmount.maxSafe) {
    return val;
  }
  throw FormatException('$fieldName must be a positive integer, got ${val.runtimeType} ($val)');
}

int? _parseStrictNullablePositiveInt(dynamic val, String fieldName) {
  if (val == null) return null;
  return _parseStrictPositiveInt(val, fieldName);
}

class TripMember {
  final int userId;
  final String name;
  final String? email;
  final bool isOwner;
  final int? groupBudgetId;
  final String? role;

  const TripMember({
    required this.userId,
    required this.name,
    this.email,
    this.isOwner = false,
    this.groupBudgetId,
    this.role,
  });

  factory TripMember.fromJson(Map<String, dynamic> json) {
    final roleVal = json['role'] as String?;
    final isOwnerVal = json['isOwner'] as bool?;
    final isOwner = isOwnerVal ?? (roleVal == 'OWNER');

    final userIdVal = json['userId'];
    if (userIdVal == null) {
      throw const FormatException('TripMember userId is required');
    }
    final userId = _parseStrictPositiveInt(userIdVal, 'userId');

    final groupBudgetId = _parseStrictNullablePositiveInt(json['groupBudgetId'], 'groupBudgetId');

    return TripMember(
      userId: userId,
      name: json['name'] as String? ?? '',
      email: json['email'] as String?,
      isOwner: isOwner,
      groupBudgetId: groupBudgetId,
      role: roleVal,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'userId': userId,
      'name': name,
      if (email != null) 'email': email,
      'isOwner': isOwner,
      if (groupBudgetId != null) 'groupBudgetId': groupBudgetId,
      if (role != null) 'role': role,
    };
  }
}

/// Authoritative per-member financial summary of an event
/// (`GET /api/events/{id}/members/summary`, `EventMemberSummaryDto`).
///
/// Semantics (do not mix them up):
/// * [totalPaid]: amount the member paid for event expenses.
/// * [fairShare]: expense responsibility allocated to the member.
/// * [netBalance]: `totalPaid - fairShare`. It is NOT the current debt.
/// * [outstandingPayable] / [outstandingReceivable]: the current unpaid
///   obligation / receivable. Only these describe what is still owed.
/// * [active]: `false` for historical members who have left the event.
class EventMemberSummary {
  final int userId;
  final String name;
  final String? email;
  final String? role;
  final int totalPaid;
  final int fairShare;
  final int netBalance;
  final int transactionCount;
  final int outstandingPayable;
  final int outstandingReceivable;
  final int unallocatedAmount;
  final bool active;

  const EventMemberSummary({
    required this.userId,
    required this.name,
    this.email,
    this.role,
    this.totalPaid = 0,
    this.fairShare = 0,
    this.netBalance = 0,
    this.transactionCount = 0,
    this.outstandingPayable = 0,
    this.outstandingReceivable = 0,
    this.unallocatedAmount = 0,
    this.active = true,
  });

  factory EventMemberSummary.fromJson(Map<String, dynamic> json) {
    // Absent summary figures keep their documented default of 0; a present
    // value must be an exact in-range integer (never truncated or rounded).
    int n(String key, {bool signed = false}) =>
        ApiFields.optionalMoney(json, key, allowNegative: signed) ?? 0;
    return EventMemberSummary(
      userId: ApiFields.id(json, 'userId'),
      name: json['name'] as String? ?? '',
      email: json['email'] as String?,
      role: json['role'] as String?,
      totalPaid: n('totalPaid'),
      fairShare: n('fairShare'),
      netBalance: n('netBalance', signed: true),
      transactionCount: n('transactionCount'),
      outstandingPayable: n('outstandingPayable'),
      outstandingReceivable: n('outstandingReceivable'),
      unallocatedAmount: n('unallocatedAmount'),
      active: json['active'] as bool? ?? true,
    );
  }
}


/// Authoritative Event spending summary from
/// `GET /api/group-budgets/{groupBudgetId}/summary` (the Event's own
/// `groupBudgetId`; the Event id and the GroupBudget id are different
/// namespaces). Every member's expenses are included.
class EventSummary {
  final int groupBudgetId;

  /// Tracking-only Events have no limit (null).
  final int? totalLimit;
  final int totalSpent;

  /// Null for tracking-only; negative when over the limit.
  final int? remainingBudget;
  final int activeMemberCount;

  /// Group-wide unpaid debt (not the actor's own obligation).
  final int totalOutstandingDebt;
  final int unallocatedAmount;

  const EventSummary({
    required this.groupBudgetId,
    this.totalLimit,
    required this.totalSpent,
    this.remainingBudget,
    required this.activeMemberCount,
    required this.totalOutstandingDebt,
    required this.unallocatedAmount,
  });

  factory EventSummary.fromJson(Map<String, dynamic> j) {
    final members = j['activeMemberCount'];
    if (members is! int || members < 0) {
      throw const ApiDataException('activeMemberCount: not a count');
    }
    return EventSummary(
      groupBudgetId: ApiFields.id(j, 'groupBudgetId'),
      totalLimit: ApiFields.optionalMoney(j, 'totalLimit'),
      totalSpent: ApiFields.money(j, 'totalSpent'),
      remainingBudget: ApiFields.optionalMoney(
        j,
        'remainingBudget',
        allowNegative: true,
      ),
      activeMemberCount: members,
      totalOutstandingDebt: ApiFields.money(j, 'totalOutstandingDebt'),
      unallocatedAmount: ApiFields.money(j, 'unallocatedAmount'),
    );
  }
}
