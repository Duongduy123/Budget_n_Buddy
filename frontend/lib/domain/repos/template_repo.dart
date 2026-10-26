import '../entities/activity_template.dart';

abstract class TemplateRepo {
  Future<List<ActivityTemplate>> getTemplates();
  Future<ActivityTemplate> addTemplate(ActivityTemplate template);
  Future<ActivityTemplate> updateTemplate(ActivityTemplate template);
  Future<void> deleteTemplate(String id);
}
