import '../../../../core/utils/vnd_amount.dart';

class BuddyPlaceCardData {
  final String name;
  final String category;
  final String address;
  final int estimatedCost;
  final double rating;
  final String? googleMapsUri;

  const BuddyPlaceCardData({
    required this.name,
    required this.category,
    required this.address,
    required this.estimatedCost,
    required this.rating,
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
        estimatedCost:
            (json['estimatedCost'] == null
                ? null
                : readVnd(json['estimatedCost'])) ??
            0,
        rating: (json['rating'] as num?)?.toDouble() ?? 4.5,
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
            (json['estimatedAmount'] == null
                ? null
                : readVnd(json['estimatedAmount'])) ??
            0,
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

  factory BuddyItineraryData.fromJson(
    Map<String, dynamic> json,
  ) => BuddyItineraryData(
    title: json['title']?.toString() ?? 'Lịch trình ngày',
    totalBudget:
        (json['totalBudget'] == null ? null : readVnd(json['totalBudget'])) ??
        0,
    totalAllocated:
        (json['totalAllocated'] == null
            ? null
            : readVnd(json['totalAllocated'])) ??
        0,
    items:
        (json['items'] as List<dynamic>?)
            ?.map(
              (item) =>
                  BuddyItineraryItemData.fromJson(item as Map<String, dynamic>),
            )
            .toList() ??
        [],
  );
}

class BuddyActionData {
  final String actionType; // "CREATE_TRANSACTION", "SET_BUDGET", "SAVE_PLAN"
  final String description;
  final Map<String, dynamic> payload;
  bool isExecuted;

  BuddyActionData({
    required this.actionType,
    required this.description,
    required this.payload,
    this.isExecuted = false,
  });

  Map<String, dynamic> toJson() => {
    'actionType': actionType,
    'description': description,
    'payload': payload,
    'isExecuted': isExecuted,
  };

  factory BuddyActionData.fromJson(Map<String, dynamic> json) =>
      BuddyActionData(
        actionType: json['actionType']?.toString() ?? '',
        description: json['description']?.toString() ?? '',
        payload: (json['payload'] as Map<String, dynamic>?) ?? {},
        isExecuted: json['isExecuted'] == true,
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

  factory BuddyChatMessage.fromJson(
    Map<String, dynamic> json,
  ) => BuddyChatMessage(
    sender: json['sender']?.toString() ?? 'buddy',
    text: json['text']?.toString() ?? '',
    timestamp: json['timestamp'] != null
        ? DateTime.tryParse(json['timestamp'].toString()) ?? DateTime.now()
        : DateTime.now(),
    quickOptions:
        (json['quickOptions'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        [],
    places:
        (json['places'] as List<dynamic>?)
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
