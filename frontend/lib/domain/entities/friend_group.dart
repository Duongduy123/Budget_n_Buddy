import 'trip.dart';

/// A person in a group.
class FriendGroupMember {
  final int userId;
  final String? name;
  final String? email;
  final String role; // 'OWNER' | 'MEMBER'

  const FriendGroupMember({
    required this.userId,
    this.name,
    this.email,
    this.role = 'MEMBER',
  });

  bool get isOwner => role == 'OWNER';

  String get displayName {
    final n = name?.trim();
    if (n != null && n.isNotEmpty) return n;
    final e = email?.trim();
    if (e != null && e.isNotEmpty) return e;
    return 'Thành viên #$userId';
  }

  factory FriendGroupMember.fromJson(Map<String, dynamic> json) {
    final id = json['userId'];
    if (id is! int || id <= 0) {
      throw FormatException('Group member userId must be a positive integer, got $id');
    }
    return FriendGroupMember(
      userId: id,
      name: json['name'] as String?,
      email: json['email'] as String?,
      role: (json['role'] as String?) ?? 'MEMBER',
    );
  }
}

/// A group of people that contains many events (trips).
/// List endpoints fill only the counts; the detail endpoint also fills members and events.
class FriendGroup {
  final int id;
  final String name;
  final int createdBy;
  final String myRole;
  final int memberCount;
  final int eventCount;
  final List<FriendGroupMember> members;
  final List<Trip> events;

  const FriendGroup({
    required this.id,
    required this.name,
    required this.createdBy,
    this.myRole = 'MEMBER',
    this.memberCount = 0,
    this.eventCount = 0,
    this.members = const [],
    this.events = const [],
  });

  bool get isOwner => myRole == 'OWNER';

  factory FriendGroup.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    if (id is! int || id <= 0) {
      throw FormatException('Group id must be a positive integer, got $id');
    }
    final rawName = json['name'];
    if (rawName is! String || rawName.trim().isEmpty) {
      throw const FormatException('Group name is required');
    }
    final createdBy = json['createdBy'];
    if (createdBy is! int || createdBy <= 0) {
      throw FormatException('Group createdBy must be a positive integer, got $createdBy');
    }

    final members = (json['members'] is List)
        ? (json['members'] as List)
            .whereType<Map<String, dynamic>>()
            .map(FriendGroupMember.fromJson)
            .toList()
        : const <FriendGroupMember>[];
    final events = (json['events'] is List)
        ? (json['events'] as List)
            .whereType<Map<String, dynamic>>()
            .map((e) => Trip.fromJson(e))
            .toList()
        : const <Trip>[];

    return FriendGroup(
      id: id,
      name: rawName.trim(),
      createdBy: createdBy,
      myRole: (json['myRole'] as String?) ?? 'MEMBER',
      memberCount: (json['memberCount'] as int?) ?? members.length,
      eventCount: (json['eventCount'] as int?) ?? events.length,
      members: members,
      events: events,
    );
  }

  FriendGroup copyWith({
    String? name,
    String? myRole,
    int? memberCount,
    int? eventCount,
    List<FriendGroupMember>? members,
    List<Trip>? events,
  }) {
    return FriendGroup(
      id: id,
      name: name ?? this.name,
      createdBy: createdBy,
      myRole: myRole ?? this.myRole,
      memberCount: memberCount ?? this.memberCount,
      eventCount: eventCount ?? this.eventCount,
      members: members ?? this.members,
      events: events ?? this.events,
    );
  }
}
