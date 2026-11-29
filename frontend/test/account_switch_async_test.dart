import 'dart:async';

import 'package:budget_buddy/domain/entities/activity_template.dart';
import 'package:budget_buddy/domain/repos/template_repo.dart';
import 'package:budget_buddy/features/ai_buddy/data/models/buddy_chat_message.dart';
import 'package:budget_buddy/features/ai_buddy/domain/repos/buddy_repo.dart';
import 'package:budget_buddy/features/ai_buddy/presentation/controllers/buddy_controller.dart';
import 'package:budget_buddy/features/templates/presentation/controllers/template_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PendingBuddyRepo implements BuddyRepo {
  final reply = Completer<BuddyChatMessage>();
  final action = Completer<Map<String, dynamic>>();

  @override
  Future<BuddyChatMessage> sendMessage({required int userId, required String message,
    required String currentStep, int? dailyBudget, String? selectedPlan,
    String? selectedSubOption, required List<BuddyChatMessage> history,
    String? imageBase64, String? replyToText}) => reply.future;

  @override
  Future<BuddyChatMessage> recommendActivities({required int userId,
    required int budget, required int groupSize, required String setting,
    String? preferences}) => reply.future;

  @override
  Future<Map<String, dynamic>> executeAction({required int userId,
    required String actionType, required Map<String, dynamic> payload}) => action.future;
}

class PendingTemplateRepo implements TemplateRepo {
  final mutation = Completer<ActivityTemplate>();
  final deletion = Completer<void>();
  final loading = Completer<List<ActivityTemplate>>();
  @override
  Future<List<ActivityTemplate>> getTemplates() => loading.future;
  @override
  Future<ActivityTemplate> addTemplate(ActivityTemplate template) => mutation.future;
  @override
  Future<ActivityTemplate> updateTemplate(ActivityTemplate template) => mutation.future;
  @override
  Future<void> deleteTemplate(int id) => deletion.future;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final operation in ['message', 'recommendation', 'action']) {
    test('Buddy discards old account $operation completion', () async {
      int? userId = 11;
      final repo = PendingBuddyRepo();
      final controller = BuddyController(repo: repo, getUserId: () => userId);
      await controller.initSession();
      final action = BuddyActionData(actionType: 'CREATE_TRANSACTION', description: 'A only', payload: {});
      final Future<dynamic> pending;
      if (operation == 'message') {
        pending = controller.sendUserMessage('A private message');
      } else if (operation == 'recommendation') {
        pending = controller.recommendGroupActivities(budget: 100000, groupSize: 4, setting: 'ANY');
      } else {
        pending = controller.executeAction(action);
      }
      userId = 22;
      controller.clear();
      await controller.initSession();
      if (operation == 'action') {
        repo.action.complete({'success': true, 'message': 'A private result'});
      } else {
        repo.reply.complete(BuddyChatMessage(sender: 'buddy', text: 'A private result', timestamp: DateTime.now()));
      }
      await pending;
      expect(controller.messages.any((message) => message.text.contains('A private')), isFalse);
      expect(action.isExecuted, isFalse);
      expect(controller.isThinking, isFalse);
      final preferences = await SharedPreferences.getInstance();
      expect(preferences.getString('buddy_session_user_22'), isNot(contains('A private')));
      controller.dispose();
    });
  }

  for (final operation in ['add', 'update', 'delete', 'loadError']) {
    test('Templates discard old account $operation completion', () async {
      final repo = PendingTemplateRepo();
      final controller = TemplateController(repo);
      final template = ActivityTemplate(id: 7, name: 'A private template', categoryId: 3,
        emoji: '', isCustom: true);
      final Future<dynamic> pending;
      if (operation == 'add') {
        pending = controller.addCustomTemplate(name: template.name, categoryId: 3);
      } else if (operation == 'update') {
        pending = controller.updateCustomTemplate(template);
      } else if (operation == 'delete') {
        pending = controller.deleteCustomTemplate(7);
      } else {
        pending = controller.loadTemplates();
      }
      controller.clear();
      if (operation == 'loadError') {
        repo.loading.completeError(StateError('A failed'));
      } else if (operation == 'delete') {
        repo.deletion.complete();
      } else {
        repo.mutation.complete(template);
      }
      await pending;
      expect(controller.templates, isEmpty);
      expect(controller.errorMessage, isNull);
      expect(controller.isSubmitting, isFalse);
      expect(controller.isLoading, isFalse);
      controller.dispose();
    });
  }
}
