import '../../../../core/constants/api_constants.dart';
import '../../../../core/services/api_client.dart';
import '../../domain/repos/buddy_repo.dart';
import '../models/buddy_chat_message.dart';

class ApiBuddyRepo implements BuddyRepo {
  final ApiClient _client;

  ApiBuddyRepo({ApiClient? client}) : _client = client ?? ApiClient();

  @override
  Future<BuddyChatMessage> sendMessage({
    required int userId,
    required String message,
    required String currentStep,
    int? dailyBudget,
    String? selectedPlan,
    String? selectedSubOption,
    required List<BuddyChatMessage> history,
    String? imageBase64,
    String? replyToText,
  }) async {
    final historyDto = history
        .map(
          (m) => {
            'role': m.isBuddy ? 'buddy' : 'user',
            'content': m.text,
            'timestamp': m.timestamp.toIso8601String(),
          },
        )
        .toList();

    final body = <String, dynamic>{
      'userId': userId,
      'message': message,
      'currentStep': currentStep,
      'dailyBudget': dailyBudget,
      'selectedPlan': selectedPlan,
      'selectedSubOption': selectedSubOption,
      'history': historyDto,
    };
    if (imageBase64 != null) body['imageBase64'] = imageBase64;
    if (replyToText != null) body['replyToText'] = replyToText;

    final res = await _client.post(
      ApiConstants.aiBuddyChat,
      body: body,
      timeout: const Duration(seconds: 60),
    );
    return _parseBuddyResponse(res);
  }

  @override
  Future<BuddyChatMessage> recommendActivities({
    required int userId,
    required int budget,
    required int groupSize,
    required String setting,
    String? preferences,
  }) async {
    final res = await _client.post(
      ApiConstants.aiBuddyRecommendActivities,
      body: {
        'userId': userId,
        'budget': budget,
        'groupSize': groupSize,
        'setting': setting,
        if (preferences != null && preferences.trim().isNotEmpty)
          'preferences': preferences.trim(),
      },
      timeout: const Duration(seconds: 60),
    );
    return _parseBuddyResponse(res);
  }

  BuddyChatMessage _parseBuddyResponse(dynamic res) {
    if (res is Map<String, dynamic>) {
      final replyText =
          res['replyText']?.toString() ?? 'Buddy đã nhận thông tin!';
      final quickOptions =
          (res['quickOptions'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [];

      final places =
          (res['suggestedPlaces'] as List<dynamic>?)
              ?.map(
                (p) => BuddyPlaceCardData.fromJson(p as Map<String, dynamic>),
              )
              .toList() ??
          [];

      final itinerary = res['itinerary'] != null
          ? BuddyItineraryData.fromJson(
              res['itinerary'] as Map<String, dynamic>,
            )
          : null;

      final action = res['proposedAction'] != null
          ? BuddyActionData.fromJson(
              res['proposedAction'] as Map<String, dynamic>,
            )
          : null;

      return BuddyChatMessage(
        sender: 'buddy',
        text: replyText,
        timestamp: DateTime.now(),
        quickOptions: quickOptions,
        places: places,
        itinerary: itinerary,
        action: action,
      );
    }

    return BuddyChatMessage(
      sender: 'buddy',
      text: 'Không thể kết nối với Buddy lúc này. Vui lòng thử lại sau!',
      timestamp: DateTime.now(),
    );
  }

  @override
  Future<Map<String, dynamic>> executeAction({
    required int userId,
    required String actionType,
    required Map<String, dynamic> payload,
  }) async {
    final body = {
      'userId': userId,
      'actionType': actionType,
      'payload': payload,
    };

    final res = await _client.post(
      ApiConstants.aiBuddyExecuteAction,
      body: body,
    );
    if (res is Map<String, dynamic>) {
      return res;
    }
    return {'success': false, 'message': 'Lỗi thực thi action'};
  }
}
