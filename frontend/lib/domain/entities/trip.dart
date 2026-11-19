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

  factory Trip.fromJson(Map<String, dynamic> json) {
    return Trip(
      id: json['id'] as String,
      name: json['name'] as String,
      ownerId: json['ownerId'] as String,
      startDate: DateTime.parse(json['startDate'] as String),
      endDate: json['endDate'] != null ? DateTime.parse(json['endDate'] as String) : null,
      budgetLimit: (json['budgetLimit'] as num?)?.toInt(),
      description: json['description'] as String?,
      members: (json['members'] as List<dynamic>?)
              ?.map((m) => TripMember.fromJson(m as Map<String, dynamic>))
              .toList() ??
          [],
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'ownerId': ownerId,
      'startDate': startDate.toIso8601String().substring(0, 10),
      'endDate': endDate?.toIso8601String().substring(0, 10),
      'budgetLimit': budgetLimit,
      'description': description,
      'members': members.map((m) => m.toJson()).toList(),
      'createdAt': createdAt.toIso8601String(),
    };
  }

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

  factory TripMember.fromJson(Map<String, dynamic> json) {
    return TripMember(
      userId: json['userId'] as String,
      name: json['name'] as String,
      email: json['email'] as String?,
      isOwner: json['isOwner'] as bool? ?? json['owner'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'userId': userId,
      'name': name,
      'email': email,
      'isOwner': isOwner,
    };
  }
}
