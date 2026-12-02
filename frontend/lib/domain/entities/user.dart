class User {
  final int id;
  final String name;
  final String email;
  final String? avatarUrl;
  final String currency;
  final bool notificationsEnabled;
  final bool budgetAlertsEnabled;
  final DateTime? createdAt;

  const User({
    required this.id,
    required this.name,
    required this.email,
    this.avatarUrl,
    this.currency = 'VND',
    this.notificationsEnabled = true,
    this.budgetAlertsEnabled = true,
    this.createdAt,
  });

  User copyWith({
    int? id,
    String? name,
    String? email,
    String? avatarUrl,
    String? currency,
    bool? notificationsEnabled,
    bool? budgetAlertsEnabled,
    DateTime? createdAt,
    bool clearAvatar = false,
  }) {
    return User(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      avatarUrl: clearAvatar ? null : (avatarUrl ?? this.avatarUrl),
      currency: currency ?? this.currency,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      budgetAlertsEnabled: budgetAlertsEnabled ?? this.budgetAlertsEnabled,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
