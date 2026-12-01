import '../../core/constants/api_constants.dart';
import '../../core/services/api_client.dart';
import '../../core/services/financial_api.dart';
import '../../core/utils/api_fields.dart';
import '../../core/utils/vnd_amount.dart';
import '../../domain/entities/activity_template.dart';
import '../../domain/repos/template_repo.dart';

/// Real API-backed implementation of TemplateRepo.
/// Connects to Spring Boot /api/templates backed by PostgreSQL.
class ApiTemplateRepo implements TemplateRepo {
  final FinancialApi _client;

  ApiTemplateRepo({ApiClient? client}) : _client = FinancialApi(client ?? ApiClient());

  @override
  Future<List<ActivityTemplate>> getTemplates() async {
    final data = await _client.get(ApiConstants.templates);
    return ApiFields.mapList(data, 'templates').map(_fromJson).toList();
  }

  @override
  Future<ActivityTemplate> addTemplate(ActivityTemplate template) async {
    final body = _toJson(template);
    final data = await _client.post(ApiConstants.templates, body: body);
    return ApiFields.decodeWrite(
      () => _fromJson(ApiFields.map(data, 'template', write: true), write: true),
    );
  }

  @override
  Future<ActivityTemplate> updateTemplate(ActivityTemplate template) async {
    if (template.id == null || template.id! <= 0) {
      throw ArgumentError('Template ID must be positive to update');
    }
    final body = _toJson(template);
    final data = await _client.put('${ApiConstants.templates}/${template.id}', body: body);
    return ApiFields.decodeWrite(
      () => _fromJson(ApiFields.map(data, 'template', write: true), write: true),
    );
  }

  @override
  Future<void> deleteTemplate(int id) async {
    if (id <= 0) {
      throw ArgumentError('Template ID must be positive to delete');
    }
    await _client.delete('${ApiConstants.templates}/$id');
  }

  ActivityTemplate _fromJson(Map<String, dynamic> json, {bool write = false}) {
    return ActivityTemplate(
      id: ApiFields.id(json, 'id', write: write),
      name: json['name']?.toString() ?? '',
      categoryId: ApiFields.id(json, 'categoryId', write: write),
      // Optional, nullable suggestion; present values must be exact money.
      suggestedAmount: ApiFields.optionalMoney(json, 'suggestedAmount', write: write),
      description: json['description']?.toString(),
      emoji: json['emoji']?.toString() ?? '📝',
      isCustom: json['isCustom'] == true,
    );
  }

  Map<String, dynamic> _toJson(ActivityTemplate template) {
    final suggested = template.suggestedAmount;
    if (suggested != null) VndAmount.requireValid(suggested, name: 'suggestedAmount');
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
