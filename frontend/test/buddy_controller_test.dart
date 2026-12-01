import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:budget_buddy/features/ai_buddy/data/models/buddy_chat_message.dart';
import 'package:budget_buddy/features/ai_buddy/domain/repos/buddy_repo.dart';
import 'package:budget_buddy/features/ai_buddy/presentation/controllers/buddy_controller.dart';

class MockBuddyRepo implements BuddyRepo {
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
    if (currentStep == 'ASK_PLAN') {
      return BuddyChatMessage(
        sender: 'buddy',
        text: 'Tuyệt vời, ngân sách hôm nay là 200.000đ! Kế hoạch chính của bạn là gì?',
        timestamp: DateTime.now(),
        quickOptions: const ['🏃 Thể thao & Rèn luyện', '🥗 Ăn kiêng & Sống khỏe'],
      );
    }
    if (currentStep == 'ASK_DETAILS') {
      return BuddyChatMessage(
        sender: 'buddy',
        text: 'Bạn muốn chơi môn thể thao nào?',
        timestamp: DateTime.now(),
        quickOptions: const ['🏸 Cầu lông', '🏊 Bơi lội'],
      );
    }
    if (currentStep == 'SUGGEST_ITINERARY') {
      return BuddyChatMessage(
        sender: 'buddy',
        text: 'Buddy đã lên lịch trình chi tiết cho bạn!',
        timestamp: DateTime.now(),
        places: const [
          BuddyPlaceCardData(
            name: 'CLB Cầu Lông Kỳ Hòa',
            category: 'Thể thao',
            address: 'Quận 10',
            estimatedCost: 70000,
            rating: 4.6,
            googleMapsUri: 'https://maps.google.com',
          ),
        ],
        itinerary: const BuddyItineraryData(
          title: 'Lịch trình Cầu lông',
          totalBudget: 200000,
          totalAllocated: 200000,
          items: [
            BuddyItineraryItemData(
              timeSlot: 'Chiều',
              activityTitle: 'Cầu lông',
              categoryName: 'Thể thao',
              estimatedAmount: 70000,
            ),
          ],
        ),
        action: BuddyActionData(
          actionType: 'CREATE_EVENT_BUDGET',
          description: 'Tạo sự kiện chơi cầu lông',
          payload: {
            'name': 'Cầu lông',
            'totalLimit': 70000,
            'startDate': '2026-12-20',
            'endDate': '2026-12-21',
          },
        ),
      );
    }
    return BuddyChatMessage(
      sender: 'buddy',
      text: 'Buddy phản hồi tự do!',
      timestamp: DateTime.now(),
    );
  }

  @override
  Future<BuddyChatMessage> recommendActivities({
    required int userId,
    required int budget,
    required int groupSize,
    required String setting,
    String? preferences,
  }) async {
    return BuddyChatMessage(
      sender: 'buddy',
      text: 'Chuỗi hoạt động cho nhóm $groupSize người ($setting) trong ngân sách $budgetđ',
      timestamp: DateTime.now(),
      itinerary: BuddyItineraryData(
        title: 'Chuỗi hoạt động nhóm $groupSize người',
        totalBudget: budget,
        totalAllocated: budget,
        items: const [
          BuddyItineraryItemData(
            timeSlot: 'Chặng 1',
            activityTitle: 'Board Game Cafe',
            categoryName: 'Giải trí',
            estimatedAmount: 260000,
          ),
        ],
      ),
      action: BuddyActionData(
        actionType: 'CREATE_EVENT_BUDGET',
        description: 'Tạo Event Budget cho nhóm',
        payload: {
          'name': 'Hoạt động nhóm',
          'totalLimit': budget,
          'startDate': '2026-12-20',
          'endDate': '2026-12-21',
        },
      ),
    );
  }

  @override
  Future<Map<String, dynamic>> executeAction({
    required int userId,
    required String actionType,
    required Map<String, dynamic> payload,
  }) async {
    return {
      'success': true,
      'message': 'Đã tạo chi tiêu thành công!',
    };
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('BuddyController Unit Tests', () {
    late BuddyController controller;
    late MockBuddyRepo mockRepo;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      mockRepo = MockBuddyRepo();
      controller = BuddyController(
        repo: mockRepo,
        getUserId: () => 1,
      );
    });

    test('initSession creates initial greeting with quick budget options', () async {
      await controller.initSession();

      expect(controller.messages.length, 1);
      final firstMsg = controller.messages.first;
      expect(firstMsg.isBuddy, isTrue);
      expect(firstMsg.text, contains('Budget dự tính cho ngày hôm nay'));
      expect(firstMsg.quickOptions, contains('200.000đ'));
      expect(controller.currentStep, 'ASK_BUDGET');
    });

    test('Full planning step progression works properly', () async {
      await controller.initSession();

      // Step 1: User sends Budget
      await controller.sendUserMessage('200k');
      expect(controller.dailyBudget, 200000);
      expect(controller.messages.length, 3); // Greeting + User 200k + Buddy Ask Plan
      expect(controller.messages.last.text, contains('Kế hoạch chính'));

      // Step 2: User sends Plan
      await controller.sendUserMessage('Thể thao & Rèn luyện');
      expect(controller.messages.last.text, contains('môn thể thao nào'));

      // Step 3: User sends Sub-option
      await controller.sendUserMessage('Cầu lông');
      expect(controller.messages.last.places.length, 1);
      expect(controller.messages.last.places.first.name, 'CLB Cầu Lông Kỳ Hòa');
      expect(controller.messages.last.itinerary, isNotNull);
      expect(controller.messages.last.action, isNotNull);
      expect(controller.currentStep, 'COMPLETED');
    });

    test('executeAction successfully marks action executed and posts confirmation message', () async {
      await controller.initSession();
      await controller.sendUserMessage('200k');
      await controller.sendUserMessage('Thể thao & Rèn luyện');
      await controller.sendUserMessage('Cầu lông');

      final action = controller.messages.last.action!;
      expect(action.isExecuted, isFalse);

      final success = await controller.executeAction(action);
      expect(success, isTrue);
      expect(action.isExecuted, isTrue);
      expect(controller.messages.last.text, contains('Đã thực hiện thành công'));
    });

    test('resetSession resets all messages and restarts greeting', () async {
      await controller.initSession();
      await controller.sendUserMessage('200k');
      expect(controller.messages.length, 3);

      await controller.resetSession();

      expect(controller.messages.length, 1);
      expect(controller.messages.first.text, contains('Budget dự tính cho ngày hôm nay'));
      expect(controller.currentStep, 'ASK_BUDGET');
      expect(controller.dailyBudget, isNull);
    });

    test('Replying state management and message with reply & image works properly', () async {
      await controller.initSession();
      final greetingMsg = controller.messages.first;

      // 1. Set replying to greeting message
      controller.setReplyingTo(greetingMsg);
      expect(controller.replyingToMessage, equals(greetingMsg));

      // 2. Cancel reply
      controller.cancelReplying();
      expect(controller.replyingToMessage, isNull);

      // 3. Set replying again and send message with image
      controller.setReplyingTo(greetingMsg);
      const testImageBase64 = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=';
      await controller.sendUserMessage('Đây là hóa đơn của tôi', imageBase64: testImageBase64);

      // Active replying state should be reset
      expect(controller.replyingToMessage, isNull);

      // User message should contain reply info and imageBase64
      final userMsg = controller.messages[1];
      expect(userMsg.text, 'Đây là hóa đơn của tôi');
      expect(userMsg.replyToText, greetingMsg.text);
      expect(userMsg.replyToSender, 'Buddy');
      expect(userMsg.imageBase64, testImageBase64);

      // Verify JSON serialization round-trip
      final json = userMsg.toJson();
      final restored = BuddyChatMessage.fromJson(json);
      expect(restored.text, userMsg.text);
      expect(restored.replyToText, greetingMsg.text);
      expect(restored.replyToSender, 'Buddy');
      expect(restored.imageBase64, testImageBase64);
    });

    test('recommendGroupActivities generates itinerary and CREATE_EVENT_BUDGET action', () async {
      await controller.initSession();
      await controller.recommendGroupActivities(
        budget: 800000,
        groupSize: 4,
        setting: 'INDOOR',
        preferences: 'board game',
      );

      final last = controller.messages.last;
      expect(last.itinerary, isNotNull);
      expect(last.itinerary!.totalBudget, 800000);
      expect(last.action, isNotNull);
      expect(last.action!.actionType, 'CREATE_EVENT_BUDGET');
      expect(controller.currentStep, 'COMPLETED');
    });
  });
}

