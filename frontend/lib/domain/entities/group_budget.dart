import '../../core/utils/api_fields.dart';

/// Fixed GroupBudget tag codes (domain contract GB-13). Historical unknown
/// codes are shown as OTHER; the stored code is never invented client-side.
enum GroupTag {
  family('FAMILY', 'Gia đình'),
  friends('FRIENDS', 'Bạn bè'),
  work('WORK', 'Công việc'),
  travel('TRAVEL', 'Du lịch'),
  celebration('CELEBRATION', 'Sự kiện vui'),
  other('OTHER', 'Khác');

  final String code;
  final String label;
  const GroupTag(this.code, this.label);

  static GroupTag fromCode(String? code) {
    for (final t in GroupTag.values) {
      if (t.code == code) return t;
    }
    return GroupTag.other;
  }
}

/// A GroupBudget: the canonical shared financial scope. It is either
/// STANDALONE (no Event) or EVENT_LINKED (exactly one Event). The group id and
/// the Event id are different namespaces and are never interchanged.
class GroupBudget {
  final int id;
  final String name;
  final String tag;

  /// Owner user id (server-issued).
  final int ownerId;

  /// Lifetime limit in whole VND; `null` = tracking-only (never zero).
  final int? totalLimit;

  /// The linked Event id, or `null` for a standalone group.
  final int? eventId;

  /// `OWNER` / `MEMBER` of the authenticated actor (server-derived).
  final String? actorRole;

  const GroupBudget({
    required this.id,
    required this.name,
    required this.tag,
    required this.ownerId,
    this.totalLimit,
    this.eventId,
    this.actorRole,
  });

  bool get isStandalone => eventId == null;
  bool get isEventLinked => eventId != null;
  bool get actorIsOwner => actorRole == 'OWNER';
  GroupTag get groupTag => GroupTag.fromCode(tag);

  factory GroupBudget.fromJson(Map<String, dynamic> json, {bool write = false}) {
    final name = json['name'];
    if (name is! String || name.trim().isEmpty) {
      throw ApiDataException(
        'group name: required text',
        writeOutcomeUnknown: write,
      );
    }
    final kind = json['kind'];
    final eventId = ApiFields.optionalId(json, 'eventId', write: write);
    if (kind != null &&
        kind != 'STANDALONE' &&
        kind != 'EVENT_LINKED') {
      throw ApiDataException(
        'group kind: unknown value',
        writeOutcomeUnknown: write,
      );
    }
    if (kind == 'STANDALONE' && eventId != null ||
        kind == 'EVENT_LINKED' && eventId == null) {
      throw ApiDataException(
        'group kind and eventId disagree',
        writeOutcomeUnknown: write,
      );
    }
    return GroupBudget(
      id: ApiFields.id(json, 'id', write: write),
      name: name.trim(),
      tag: json['tag'] is String ? json['tag'] as String : 'OTHER',
      ownerId: ApiFields.id(json, 'ownerId', write: write),
      totalLimit: ApiFields.optionalMoney(json, 'totalLimit', write: write),
      eventId: eventId,
      actorRole: json['actorRole'] is String ? json['actorRole'] as String : null,
    );
  }

  GroupBudget copyWith({
    String? name,
    String? tag,
    int? ownerId,
    int? totalLimit,
    bool clearLimit = false,
    String? actorRole,
  }) => GroupBudget(
    id: id,
    name: name ?? this.name,
    tag: tag ?? this.tag,
    ownerId: ownerId ?? this.ownerId,
    totalLimit: clearLimit ? null : (totalLimit ?? this.totalLimit),
    eventId: eventId,
    actorRole: actorRole ?? this.actorRole,
  );
}
