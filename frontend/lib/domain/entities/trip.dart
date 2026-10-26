class Trip {
  final String id;
  final String name;
  final String ownerId;
  final DateTime startDate;
  final DateTime? endDate;
  final int? budgetLimit; // VND integer, optional
  final String? description;
  final List<TripMember> members;
  final DateTime createdAt;

  const Trip({
    required this.id,
    required this.name,
    required this.ownerId,
    required this.startDate,
    this.endDate,
    this.budgetLimit,
    this.description,
    this.members = const [],
    required this.createdAt,
  });

  Trip copyWith({
    String? id,
    String? name,
    String? ownerId,
    DateTime? startDate,
    DateTime? endDate,
    int? budgetLimit,
    String? description,
    List<TripMember>? members,
    DateTime? createdAt,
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
    );
  }
}

class TripMember {
  final String userId;
  final String name;
  final String? email;
  final bool isOwner;

  const TripMember({
    required this.userId,
    required this.name,
    this.email,
    this.isOwner = false,
  });
}
