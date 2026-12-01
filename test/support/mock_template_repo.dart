import 'mock_data.dart';
import 'package:budget_buddy/domain/entities/activity_template.dart';
import 'package:budget_buddy/domain/repos/template_repo.dart';

/// In-memory mock implementation of TemplateRepo.
/// Draws from MockData.activityTemplates and allows adding/editing/deleting custom templates.
class MockTemplateRepo implements TemplateRepo {
  int _nextId = 20;
  final List<ActivityTemplate> _templates = [];

  MockTemplateRepo() {
    _templates.addAll(MockData.activityTemplates);
  }

  @override
  Future<List<ActivityTemplate>> getTemplates() async {
    return List.unmodifiable(_templates);
  }

  @override
  Future<ActivityTemplate> addTemplate(ActivityTemplate template) async {
    final newTemplate = template.copyWith(
      id: (template.id == null || template.id! <= 0) ? _nextId++ : template.id,
      isCustom: true,
    );
    _templates.add(newTemplate);
    return newTemplate;
  }

  @override
  Future<ActivityTemplate> updateTemplate(ActivityTemplate template) async {
    final idx = _templates.indexWhere((t) => t.id == template.id);
    if (idx == -1) throw Exception('Mẫu chi tiêu không tồn tại: ${template.id}');

    // Do not allow overwriting built-in flag
    final existing = _templates[idx];
    final updated = template.copyWith(isCustom: existing.isCustom);
    _templates[idx] = updated;
    return updated;
  }

  @override
  Future<void> deleteTemplate(int id) async {
    final idx = _templates.indexWhere((t) => t.id == id);
    if (idx == -1) return;
    if (!_templates[idx].isCustom) {
      throw Exception('Không thể xóa mẫu chi tiêu mặc định của hệ thống.');
    }
    _templates.removeAt(idx);
  }
}
