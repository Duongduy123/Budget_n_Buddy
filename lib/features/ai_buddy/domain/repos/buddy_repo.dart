import '../../data/models/buddy_chat_message.dart';

abstract class BuddyRepo {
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
  });

  Future<BuddyChatMessage> recommendActivities({
    required int userId,
    required int budget,
    required int groupSize,
    required String setting,
    String? preferences,
  });

  Future<Map<String, dynamic>> executeAction({
    required int userId,
    required String actionType,
    required Map<String, dynamic> payload,
  });
}
