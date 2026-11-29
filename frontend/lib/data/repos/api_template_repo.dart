import '../../core/utils/vnd_amount.dart';
import '../../core/constants/api_constants.dart';
import '../../core/services/api_client.dart';
import '../../domain/entities/activity_template.dart';
import '../../domain/repos/template_repo.dart';

/// Real API-backed implementation of TemplateRepo.
/// Connects to Spring Boot /api/templates backed by PostgreSQL.
class ApiTemplateRepo implements TemplateRepo {
  final ApiClient _client;

  ApiTemplateRepo({ApiClient? client}) : _client = client ?? ApiClient();

  @override
  Future<List<ActivityTemplate>> getTemplates() async {
    final data = await _client.get(ApiConstants.templates);
    if (data is List) {
      return data
          .whereType<Map<String, dynamic>>()
          .map((m) => _fromJson(m))
          .toList();
    }
    return [];
  }

  @override
  Future<ActivityTemplate> addTemplate(ActivityTemplate template) async {
    final body = _toJson(template);
    final data = await _client.post(ApiConstants.templates, body: body);
    if (data is Map<String, dynamic>) {
      return _fromJson(data);
    }
    throw Exception('Failed to create template: unexpected response format');
  }

  @override
  Future<ActivityTemplate> updateTemplate(ActivityTemplate template) async {
    if (template.id == null || template.id! <= 0) {
      throw ArgumentError('Template ID must be positive to update');
    }
    final body = _toJson(template);
    final data = await _client.put(
      '${ApiConstants.templates}/${template.id}',
      body: body,
    );
    if (data is Map<String, dynamic>) {
      return _fromJson(data);
    }
    throw Exception('Failed to update template: unexpected response format');
  }

  @override
  Future<void> deleteTemplate(int id) async {
    if (id <= 0) {
      throw ArgumentError('Template ID must be positive to delete');
    }
    await _client.delete('${ApiConstants.templates}/$id');
  }

  ActivityTemplate _fromJson(Map<String, dynamic> json) {
    return ActivityTemplate(
      id: (json['id'] as num?)?.toInt(),
      name: json['name']?.toString() ?? '',
      categoryId: (json['categoryId'] as num?)?.toInt() ?? 1,
      suggestedAmount: (json['suggestedAmount'] == null
          ? null
          : readVnd(json['suggestedAmount'])),
      description: json['description']?.toString(),
      emoji: json['emoji']?.toString() ?? '📝',
      isCustom: json['isCustom'] == true,
    );
  }

  Map<String, dynamic> _toJson(ActivityTemplate template) {
    return {
      if (template.id != null) 'id': template.id,
      'name': template.name,
      'categoryId': template.categoryId,
      'suggestedAmount': template.suggestedAmount,
      'description': template.description,
      'emoji': template.emoji,
      'isCustom': template.isCustom,
    };
  }
}
