import '../../../../core/utils/api_fields.dart';
import '../../../../core/utils/vnd_amount.dart';

/// Exact whole-VND reader for AI-produced numbers: an int in 0..2^53-1, or null
/// when absent. A fraction, an exponent token or any other type is a data
/// error (nothing is truncated or defaulted).
int? _exactMoneyOrNull(Object? v, String field) {
  if (v == null) return null;
  if (v is int && v >= 0 && v <= VndAmount.maxSafe) return v;
  throw ApiDataException('$field: not an exact whole-VND amount');
}

class BuddyPlaceCardData {
  final String name;
  final String category;
  final String address;

  /// Buddy's ESTIMATE of the spend (never a verified price); null = none given.
  final int? estimatedCost;

  /// Null when the source gave no rating: no rating is invented.
  final double? rating;
  final String? googleMapsUri;

  const BuddyPlaceCardData({
    required this.name,
    required this.category,
    required this.address,
    this.estimatedCost,
    this.rating,
    this.googleMapsUri,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'category': category,
        'address': address,
        'estimatedCost': estimatedCost,
        'rating': rating,
        'googleMapsUri': googleMapsUri,
      };

  factory BuddyPlaceCardData.fromJson(Map<String, dynamic> json) =>
      BuddyPlaceCardData(
        name: json['name']?.toString() ?? '',
        category: json['category']?.toString() ?? '',
        address: json['address']?.toString() ?? '',
        estimatedCost: _exactMoneyOrNull(json['estimatedCost'], 'estimatedCost'),
        rating: json['rating'] is num ? (json['rating'] as num).toDouble() : null,
        googleMapsUri: json['googleMapsUri']?.toString(),
      );
}

class BuddyItineraryItemData {
  final String timeSlot;
  final String activityTitle;
  final String categoryName;
  final int? categoryId;
  final int estimatedAmount;
  final String? venueName;
  final String? venueAddress;
  final String? googleMapsUri;

  const BuddyItineraryItemData({
    required this.timeSlot,
    required this.activityTitle,
    required this.categoryName,
    this.categoryId,
    required this.estimatedAmount,
    this.venueName,
    this.venueAddress,
    this.googleMapsUri,
  });

  Map<String, dynamic> toJson() => {
        'timeSlot': timeSlot,
        'activityTitle': activityTitle,
        'categoryName': categoryName,
        'categoryId': categoryId,
        'estimatedAmount': estimatedAmount,
        'venueName': venueName,
        'venueAddress': venueAddress,
        'googleMapsUri': googleMapsUri,
      };

  factory BuddyItineraryItemData.fromJson(Map<String, dynamic> json) =>
      BuddyItineraryItemData(
        timeSlot: json['timeSlot']?.toString() ?? '',
        activityTitle: json['activityTitle']?.toString() ?? '',
        categoryName: json['categoryName']?.toString() ?? '',
        categoryId: (json['categoryId'] as num?)?.toInt(),
        estimatedAmount:
            _exactMoneyOrNull(json['estimatedAmount'], 'estimatedAmount') ?? 0,
        venueName: json['venueName']?.toString(),
        venueAddress: json['venueAddress']?.toString(),
        googleMapsUri: json['googleMapsUri']?.toString(),
      );
}

class BuddyItineraryData {
  final String title;
  final int totalBudget;
  final int totalAllocated;
  final List<BuddyItineraryItemData> items;

  const BuddyItineraryData({
    required this.title,
    required this.totalBudget,
    required this.totalAllocated,
    required this.items,
  });

  Map<String, dynamic> toJson() => {
        'title': title,
        'totalBudget': totalBudget,
        'totalAllocated': totalAllocated,
        'items': items.map((i) => i.toJson()).toList(),
      };

  factory BuddyItineraryData.fromJson(Map<String, dynamic> json) =>
      BuddyItineraryData(
        title: json['title']?.toString() ?? 'Lịch trình ngày',
        totalBudget: _exactMoneyOrNull(json['totalBudget'], 'totalBudget') ?? 0,
        totalAllocated:
            _exactMoneyOrNull(json['totalAllocated'], 'totalAllocated') ?? 0,
        items: (json['items'] as List<dynamic>?)
                ?.map((item) => BuddyItineraryItemData.fromJson(item as Map<String, dynamic>))
                .toList() ??
            [],
      );
}

class BuddyActionData {
  static int _seq = 0;
  static String _newId() =>
      'act${DateTime.now().microsecondsSinceEpoch}_${_seq++}';

  /// Stable identity, so a stored copy of this proposal can be found again
  /// (for example to record a late success under the account that owns it).
  final String id;
  final String actionType; // "CREATE_TRANSACTION", "SET_BUDGET", "SAVE_PLAN"
  final String description;
  final Map<String, dynamic> payload;

  /// Action types the client may send to the generic execute-action endpoint
  /// after an explicit typed review. Everything else (SET_BUDGET,
  /// TRANSFER_WALLET, SAVE_PLAN, unknown types) is never executed, and a
  /// CREATE_TRANSACTION proposal is reviewed in the ordinary expense form
  /// instead (the endpoint resolves categories by name and uses its own date).
  static const Set<String> directExecuteTypes = {'CREATE_EVENT_BUDGET'};

  /// Proposals that open a reviewed form instead of executing remotely.
  static const Set<String> reviewTypes = {'CREATE_TRANSACTION'};

  bool get canExecuteDirectly => directExecuteTypes.contains(actionType);
  bool get needsReview => reviewTypes.contains(actionType);

  /// Known successful completion.
  bool isExecuted;

  /// The real resource id (transaction / Event) once the result is known.
  int? resourceId;

  /// Set and persisted BEFORE the confirmation request is dispatched. A
  /// submitted action that is not [isExecuted] has an unresolved outcome and
  /// is never offered as a fresh executable proposal again, including after
  /// the account leaves and the history is restored.
  bool isSubmitted;

  BuddyActionData({
    String? id,
    required this.actionType,
    required this.description,
    required this.payload,
    this.isExecuted = false,
    bool isSubmitted = false,
    this.resourceId,
  })  : id = id ?? _newId(),
        isSubmitted = isSubmitted || isExecuted;

  /// Submitted but not known to have completed: not executable.
  bool get isUnresolved => isSubmitted && !isExecuted;

  Map<String, dynamic> toJson() => {
        'id': id,
        'actionType': actionType,
        'description': description,
        'payload': payload,
        'isExecuted': isExecuted,
        'isSubmitted': isSubmitted,
        if (resourceId != null) 'resourceId': resourceId,
      };

  factory BuddyActionData.fromJson(Map<String, dynamic> json) =>
      BuddyActionData(
        id: json['id']?.toString(),
        actionType: json['actionType']?.toString() ?? '',
        description: json['description']?.toString() ?? '',
        payload: (json['payload'] as Map<String, dynamic>?) ?? {},
        isExecuted: json['isExecuted'] == true,
        isSubmitted: json['isSubmitted'] == true,
        resourceId: json['resourceId'] is int ? json['resourceId'] as int : null,
      );
}

class BuddyChatMessage {
  final String sender; // "buddy" or "user"
  final String text;
  final DateTime timestamp;
  final List<String> quickOptions;
  final List<BuddyPlaceCardData> places;
  final BuddyItineraryData? itinerary;
  final BuddyActionData? action;
  final String? replyToText;
  final String? replyToSender;
  final String? imageBase64;

  const BuddyChatMessage({
    required this.sender,
    required this.text,
    required this.timestamp,
    this.quickOptions = const [],
    this.places = const [],
    this.itinerary,
    this.action,
    this.replyToText,
    this.replyToSender,
    this.imageBase64,
  });

  bool get isBuddy => sender == 'buddy';

  Map<String, dynamic> toJson() => {
        'sender': sender,
        'text': text,
        'timestamp': timestamp.toIso8601String(),
        'quickOptions': quickOptions,
        'places': places.map((p) => p.toJson()).toList(),
        'itinerary': itinerary?.toJson(),
        'action': action?.toJson(),
        'replyToText': replyToText,
        'replyToSender': replyToSender,
        'imageBase64': imageBase64,
      };

  factory BuddyChatMessage.fromJson(Map<String, dynamic> json) =>
      BuddyChatMessage(
        sender: json['sender']?.toString() ?? 'buddy',
        text: json['text']?.toString() ?? '',
        timestamp: json['timestamp'] != null
            ? DateTime.tryParse(json['timestamp'].toString()) ?? DateTime.now()
            : DateTime.now(),
        quickOptions: (json['quickOptions'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            [],
        places: (json['places'] as List<dynamic>?)
                ?.map((p) => BuddyPlaceCardData.fromJson(p as Map<String, dynamic>))
                .toList() ??
            [],
        itinerary: json['itinerary'] != null
                ? BuddyItineraryData.fromJson(json['itinerary'] as Map<String, dynamic>)
                : null,
        action: json['action'] != null
                ? BuddyActionData.fromJson(json['action'] as Map<String, dynamic>)
                : null,
        replyToText: json['replyToText']?.toString(),
        replyToSender: json['replyToSender']?.toString(),
        imageBase64: json['imageBase64']?.toString(),
      );
}



/// What a CREATE_EVENT_BUDGET proposal will do, shown BEFORE confirmation. Every
/// field must be explicit and valid in the proposal: nothing is defaulted (the
/// server's own defaults for a missing name or dates are never relied on).
class BuddyEventBudgetPreview {
  final String name;
  final DateTime startDate;
  final DateTime endDate;
  final int totalLimit;

  const BuddyEventBudgetPreview({
    required this.name,
    required this.startDate,
    required this.endDate,
    required this.totalLimit,
  });

  static final RegExp _date = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  /// Null when the proposal is incomplete or malformed (then it is not
  /// executable).
  static BuddyEventBudgetPreview? tryParse(Map<String, dynamic> payload) {
    final name = payload['name'];
    final limit = payload['totalLimit'];
    final start = payload['startDate'];
    final end = payload['endDate'];
    if (name is! String || name.trim().isEmpty || name.length > 255) return null;
    if (limit is! int || !VndAmount.isValidAmount(limit)) return null;
    if (start is! String || end is! String) return null;
    if (!_date.hasMatch(start) || !_date.hasMatch(end)) return null;
    if (!ApiFields.isValidIso(start, allowOffset: false, allowTime: false) ||
        !ApiFields.isValidIso(end, allowOffset: false, allowTime: false)) {
      return null;
    }
    final s = DateTime.tryParse(start);
    final e = DateTime.tryParse(end);
    if (s == null || e == null || e.isBefore(s)) return null;
    return BuddyEventBudgetPreview(
      name: name.trim(),
      startDate: s,
      endDate: e,
      totalLimit: limit,
    );
  }
}

/// A proposed expense (CREATE_TRANSACTION) turned into a REVIEW draft: only a
/// valid exact positive amount and the text fields are carried over. Category,
/// wallet and date are chosen by the user in the ordinary expense form.
class BuddyExpenseDraft {
  final int amount;
  final String title;
  final String? note;
  const BuddyExpenseDraft({required this.amount, required this.title, this.note});

  static BuddyExpenseDraft? tryParse(Map<String, dynamic> payload, String fallbackTitle) {
    final amount = payload['amount'];
    if (amount is! int || !VndAmount.isValidAmount(amount)) return null;
    final title = payload['title'];
    final note = payload['note'];
    return BuddyExpenseDraft(
      amount: amount,
      title: title is String && title.trim().isNotEmpty ? title.trim() : fallbackTitle,
      note: note is String && note.trim().isNotEmpty ? note.trim() : null,
    );
  }
}
