import 'package:flutter/foundation.dart';
import '../../../../domain/entities/activity_template.dart';
import '../../../../domain/repos/template_repo.dart';

class TemplateController extends ChangeNotifier {
  final TemplateRepo _repo;

  TemplateController(this._repo);

  List<ActivityTemplate> _templates = [];
  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  List<ActivityTemplate> get templates => _templates;
  List<ActivityTemplate> get builtInTemplates => _templates.where((t) => !t.isCustom).toList();
  List<ActivityTemplate> get customTemplates => _templates.where((t) => t.isCustom).toList();
  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;

  int _generation = 0;
  int _loadRequest = 0;
  void clear() {
    ++_generation;
    _templates = [];
    _isLoading = false;
    _isSubmitting = false;
    _errorMessage = null;
    notifyListeners();
  }
  Future<void> loadTemplates() async {
    final generation = _generation;
    final request = ++_loadRequest;
    _isLoading = true;
    notifyListeners();
    try {
      final templates = await _repo.getTemplates();
      if (generation != _generation || request != _loadRequest) return;
      _templates = templates;
      _errorMessage = null;
    } catch (e) {
      if (generation != _generation || request != _loadRequest) return;
      _errorMessage = 'Không thể tải danh sách mẫu chi tiêu.';
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<bool> addCustomTemplate({
    required String name,
    required int categoryId,
    int? suggestedAmount,
    String? description,
    String emoji = '📝',
  }) async {
    final generation = _generation;
    if (name.trim().isEmpty) {
      _errorMessage = 'Tên mẫu không được để trống.';
      notifyListeners();
      return false;
    }
    if (suggestedAmount != null && suggestedAmount <= 0) {
      _errorMessage = 'Số tiền gợi ý phải lớn hơn 0.';
      notifyListeners();
      return false;
    }

    _isSubmitting = true;
    notifyListeners();
    try {
      final template = ActivityTemplate(
        id: null,
        name: name.trim(),
        categoryId: categoryId,
        suggestedAmount: suggestedAmount,
        description: description?.trim().isEmpty ?? true ? null : description!.trim(),
        emoji: emoji,
        isCustom: true,
      );

      final added = await _repo.addTemplate(template);
      if (generation != _generation) return false;
      _templates = [..._templates, added];
      _errorMessage = null;
      _isSubmitting = false;
      notifyListeners();
      return true;
    } catch (e) {
      if (generation != _generation) return false;
      _errorMessage = 'Không thể tạo mẫu chi tiêu mới.';
      _isSubmitting = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateCustomTemplate(ActivityTemplate template) async {
    final generation = _generation;
    if (template.name.trim().isEmpty) {
      _errorMessage = 'Tên mẫu không được để trống.';
      notifyListeners();
      return false;
    }
    if (template.suggestedAmount != null && template.suggestedAmount! <= 0) {
      _errorMessage = 'Số tiền gợi ý phải lớn hơn 0.';
      notifyListeners();
      return false;
    }

    _isSubmitting = true;
    notifyListeners();
    try {
      final updated = await _repo.updateTemplate(template);
      if (generation != _generation) return false;
      final idx = _templates.indexWhere((t) => t.id == updated.id);
      if (idx != -1) {
        _templates = [
          ..._templates.sublist(0, idx),
          updated,
          ..._templates.sublist(idx + 1),
        ];
      }
      _errorMessage = null;
      _isSubmitting = false;
      notifyListeners();
      return true;
    } catch (e) {
      if (generation != _generation) return false;
      _errorMessage = 'Không thể cập nhật mẫu chi tiêu.';
      _isSubmitting = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteCustomTemplate(int id) async {
    final generation = _generation;
    try {
      await _repo.deleteTemplate(id);
      if (generation != _generation) return false;
      _templates = _templates.where((t) => t.id != id).toList();
      _errorMessage = null;
      notifyListeners();
      return true;
    } catch (e) {
      if (generation != _generation) return false;
      _errorMessage = e.toString().contains('Không thể xóa')
          ? 'Không thể xóa mẫu mặc định của hệ thống.'
          : 'Không thể xóa mẫu chi tiêu.';
      notifyListeners();
      return false;
    }
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    ++_generation;
    super.dispose();
  }
}
