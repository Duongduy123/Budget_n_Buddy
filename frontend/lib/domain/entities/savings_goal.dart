/// Personal savings goal ("hũ tiết kiệm"). Amounts are whole VND.
/// [id] is the database id; a goal that has not been saved yet uses id 0.
class SavingsGoal {
  final int id;
  final int userId;
  final String name;
  final int targetAmount;
  final int currentAmount;
  final DateTime? targetDate;
  final String category;
  final String icon;
  final String color;
  final DateTime createdAt;

  const SavingsGoal({
    required this.id,
    required this.userId,
    required this.name,
    required this.targetAmount,
    this.currentAmount = 0,
    this.targetDate,
    this.category = 'General',
    this.icon = 'savings',
    this.color = '#10B981',
    required this.createdAt,
  });

  double get progress => targetAmount > 0 ? (currentAmount / targetAmount).clamp(0.0, 1.0) : 0.0;
  int get progressPercent => (progress * 100).round();
  int get remainingAmount => (targetAmount - currentAmount).clamp(0, targetAmount);

  SavingsGoal copyWith({
    int? id,
    int? userId,
    String? name,
    int? targetAmount,
    int? currentAmount,
    DateTime? targetDate,
    String? category,
    String? icon,
    String? color,
    DateTime? createdAt,
  }) {
    return SavingsGoal(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      targetAmount: targetAmount ?? this.targetAmount,
      currentAmount: currentAmount ?? this.currentAmount,
      targetDate: targetDate ?? this.targetDate,
      category: category ?? this.category,
      icon: icon ?? this.icon,
      color: color ?? this.color,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory SavingsGoal.fromJson(Map<String, dynamic> json) {
    final rawDate = json['targetDate'];
    final rawCreated = json['createdAt'];
    return SavingsGoal(
      id: (json['id'] as num).toInt(),
      userId: (json['userId'] as num?)?.toInt() ?? 0,
      name: json['name'] as String,
      targetAmount: (json['targetAmount'] as num).toInt(),
      currentAmount: (json['currentAmount'] as num?)?.toInt() ?? 0,
      targetDate: rawDate is String && rawDate.isNotEmpty ? DateTime.parse(rawDate) : null,
      category: json['category'] as String? ?? 'General',
      icon: json['icon'] as String? ?? 'savings',
      color: json['color'] as String? ?? '#10B981',
      createdAt: rawCreated is String && rawCreated.isNotEmpty ? DateTime.parse(rawCreated) : DateTime.now(),
    );
  }

  /// Payload for create/update. The owner is taken from the session on the server, never from the client.
  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'targetAmount': targetAmount,
      if (targetDate != null) 'targetDate': targetDate!.toIso8601String().substring(0, 10),
      'category': category,
      'icon': icon,
      'color': color,
    };
  }
}
