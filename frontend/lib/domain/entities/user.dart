class User {
  final String id;
  final String name;
  final String email;
  final String? avatarUrl;
  final String currency;
  final bool notificationsEnabled;
  final bool budgetAlertsEnabled;
  final DateTime createdAt;

  const User({
    required this.id,
    required this.name,
    required this.email,
    this.avatarUrl,
    this.currency = 'VND',
    this.notificationsEnabled = true,
    this.budgetAlertsEnabled = true,
    required this.createdAt,
  });

  User copyWith({
    String? id,
    String? name,
    String? email,
    String? avatarUrl,
    String? currency,
    bool? notificationsEnabled,
    bool? budgetAlertsEnabled,
    DateTime? createdAt,
  }) {
    return User(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      currency: currency ?? this.currency,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      budgetAlertsEnabled: budgetAlertsEnabled ?? this.budgetAlertsEnabled,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
