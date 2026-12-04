enum NotificationType { budgetAlert, monthlySummary, tripUpdate, system }

class NotificationItem {
  final int? id;
  final String title;
  final String message;
  final DateTime createdAt;
  final bool isRead;
  final NotificationType type;
  final int? budgetId;
  final int? groupBudgetId;
  final int? tripId;
  final int? paymentId;
  final int? offsetProposalId;
  final int? categoryId;
  final int? observedAmount;
  final int? thresholdAmount;
  final String? rawType;

  const NotificationItem({
    this.id,
    required this.title,
    required this.message,
    required this.createdAt,
    this.isRead = false,
    this.type = NotificationType.system,
    this.budgetId,
    this.groupBudgetId,
    this.tripId,
    this.paymentId,
    this.offsetProposalId,
    this.categoryId,
    this.observedAmount,
    this.thresholdAmount,
    this.rawType,
  });

  factory NotificationItem.fromJson(Map<String, dynamic> json) {
    // Determine notification type
    final typeStr = (json['type'] ?? json['notificationType'] ?? '').toString();
    NotificationType determinedType = NotificationType.system;
    if (typeStr == 'budgetAlert' ||
        typeStr.contains('BUDGET') ||
        typeStr.contains('OVERRUN') ||
        typeStr.contains('ALERT')) {
      determinedType = NotificationType.budgetAlert;
    } else if (typeStr == 'monthlySummary' || typeStr.contains('MONTHLY')) {
      determinedType = NotificationType.monthlySummary;
    } else if (typeStr == 'tripUpdate' ||
        typeStr.contains('TRIP') ||
        typeStr.contains('GROUP')) {
      // Events, group budgets and friend groups: shared-activity notifications.
      determinedType = NotificationType.tripUpdate;
    }

    // Parse created timestamp (default UTC / ISO8601)
    DateTime created;
    try {
      final rawCreated = json['createdAt']?.toString();
      created = rawCreated != null
          ? DateTime.parse(rawCreated).toLocal()
          : DateTime.now();
    } catch (_) {
      created = DateTime.now();
    }

    // Determine read state
    final bool read = json['isRead'] == true || json['readAt'] != null;

    return NotificationItem(
      id: (json['id'] as num?)?.toInt(),
      title: json['title']?.toString() ?? '',
      message: json['message']?.toString() ?? '',
      createdAt: created,
      isRead: read,
      type: determinedType,
      budgetId: (json['budgetId'] as num?)?.toInt(),
      groupBudgetId: (json['groupBudgetId'] as num?)?.toInt(),
      tripId: (json['tripId'] as num?)?.toInt(),
      paymentId: (json['paymentId'] as num?)?.toInt(),
      offsetProposalId: (json['offsetProposalId'] as num?)?.toInt(),
      categoryId: (json['categoryId'] as num?)?.toInt(),
      observedAmount: (json['observedAmount'] as num?)?.toInt(),
      thresholdAmount: (json['thresholdAmount'] as num?)?.toInt(),
      rawType: json['notificationType']?.toString() ?? typeStr,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'title': title,
      'message': message,
      'createdAt': createdAt.toIso8601String(),
      'isRead': isRead,
      'type': type.name,
      if (budgetId != null) 'budgetId': budgetId,
      if (groupBudgetId != null) 'groupBudgetId': groupBudgetId,
      if (tripId != null) 'tripId': tripId,
      if (paymentId != null) 'paymentId': paymentId,
      if (offsetProposalId != null) 'offsetProposalId': offsetProposalId,
      if (categoryId != null) 'categoryId': categoryId,
      if (observedAmount != null) 'observedAmount': observedAmount,
      if (thresholdAmount != null) 'thresholdAmount': thresholdAmount,
      if (rawType != null) 'notificationType': rawType,
    };
  }

  NotificationItem copyWith({
    int? id,
    String? title,
    String? message,
    DateTime? createdAt,
    bool? isRead,
    NotificationType? type,
    int? budgetId,
    int? groupBudgetId,
    int? tripId,
    int? paymentId,
    int? offsetProposalId,
    int? categoryId,
    int? observedAmount,
    int? thresholdAmount,
    String? rawType,
  }) {
    return NotificationItem(
      id: id ?? this.id,
      title: title ?? this.title,
      message: message ?? this.message,
      createdAt: createdAt ?? this.createdAt,
      isRead: isRead ?? this.isRead,
      type: type ?? this.type,
      budgetId: budgetId ?? this.budgetId,
      groupBudgetId: groupBudgetId ?? this.groupBudgetId,
      tripId: tripId ?? this.tripId,
      paymentId: paymentId ?? this.paymentId,
      offsetProposalId: offsetProposalId ?? this.offsetProposalId,
      categoryId: categoryId ?? this.categoryId,
      observedAmount: observedAmount ?? this.observedAmount,
      thresholdAmount: thresholdAmount ?? this.thresholdAmount,
      rawType: rawType ?? this.rawType,
    );
  }
}
