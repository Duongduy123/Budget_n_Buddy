import 'package:flutter/foundation.dart';
import '../../../../core/utils/api_fields.dart';
import '../../../../domain/entities/activity_template.dart';
import '../../../../domain/repos/template_repo.dart';

class TemplateController extends ChangeNotifier {
  final TemplateRepo _repo;

  TemplateController(this._repo);

  List<ActivityTemplate> _templates = [];
  bool _isLoading = false;
  bool _isSubmitting = false;

  /// A create answered with an unusable 2xx: repeat is refused until a reload.
  bool _writeOutcomeUnknown = false;
  int _unknownBarrier = 0; // only a read started after this ticket may clear it
  String? _errorMessage;

  List<ActivityTemplate> get templates => _templates;
  List<ActivityTemplate> get builtInTemplates => _templates.where((t) => !t.isCustom).toList();
  List<ActivityTemplate> get customTemplates => _templates.where((t) => t.isCustom).toList();
  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;

  /// Account the current templates belong to (templates carry no user id
  /// themselves; ownership is the authenticated account that loaded them).
  int? _currentUserId;

  /// Logout barrier. [clear] closes the controller: no load and no mutation
  /// is started until the app re-opens it with [activate] for a signed-in
  /// account. (Epoch checks only discard results; this refuses new work.)
  bool _closed = false;
  bool get isClosed => _closed;

  /// Re-opens the controller for an authenticated account (no notification).
  void activate() => _closed = false;

  /// Account generation (bumped by [clear]), latest-read-wins sequence and a
  /// counter of locally applied writes.
  int _epoch = 0;
  int _readSeq = 0;
  int _writeSeq = 0;

  int? get currentUserId => _currentUserId;

  /// Wipes all account data (logout / account switch) and invalidates pending
  /// reads and writes started for the previous account.
  void clear() {
    _closed = true;
    _epoch++;
    _readSeq++;
    _currentUserId = null;
    _templates = [];
    _isLoading = false;
    _isSubmitting = false;
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> loadTemplates({int? userId}) async {
    if (_closed) return;
    if (userId != null && _currentUserId != userId) {
      _templates = [];
    }
    if (userId != null) _currentUserId = userId;
    final epoch = _epoch;
    final seq = ++_readSeq;
    _isLoading = true;
    notifyListeners();
    // A read that started before a local write is re-read (a GET) rather than
    // allowed to overwrite the newer list; bounded to two re-reads.
    for (var attempt = 0;; attempt++) {
      final writes = _writeSeq;
      try {
        final fetched = await _repo.getTemplates();
        if (epoch != _epoch || seq != _readSeq) return; // stale
        if (writes != _writeSeq) {
          if (attempt < 2) continue;
          break; // keep the newer local list
        }
        _templates = fetched;
        _errorMessage = null;
        if (seq > _unknownBarrier) _writeOutcomeUnknown = false;
      } catch (e) {
        if (epoch != _epoch || seq != _readSeq) return;
        _errorMessage = 'Không thể tải danh sách mẫu chi tiêu.';
      }
      break;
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
    if (_closed) return false;
    if (_writeOutcomeUnknown) {
      _errorMessage =
          'Kết quả lần tạo mẫu trước chưa xác định. Hãy tải lại danh sách mẫu để kiểm tra trước khi tạo lại.';
      notifyListeners();
      return false;
    }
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
    final epoch = _epoch;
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
      if (epoch != _epoch) return true; // account changed: caller only
      _writeSeq++;
      _templates = [..._templates, added];
      _errorMessage = null;
      _isSubmitting = false;
      notifyListeners();
      return true;
    } catch (e) {
      if (epoch != _epoch) return false;
      if (e is ApiDataException && e.writeOutcomeUnknown) {
        _writeOutcomeUnknown = true;
        _unknownBarrier = _readSeq;
        _errorMessage = e.toString();
      } else {
        _errorMessage = 'Không thể tạo mẫu chi tiêu mới.';
      }
      _isSubmitting = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateCustomTemplate(ActivityTemplate template) async {
    if (_closed) return false;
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
    final epoch = _epoch;
    notifyListeners();
    try {
      final updated = await _repo.updateTemplate(template);
      if (epoch != _epoch) return true;
      _writeSeq++;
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
      if (epoch != _epoch) return false;
      _errorMessage = (e is ApiDataException && e.writeOutcomeUnknown)
          ? e.toString()
          : 'Không thể cập nhật mẫu chi tiêu.';
      _isSubmitting = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteCustomTemplate(int id) async {
    if (_closed) return false;
    final epoch = _epoch;
    try {
      await _repo.deleteTemplate(id);
      if (epoch != _epoch) return true;
      _writeSeq++;
      _templates = _templates.where((t) => t.id != id).toList();
      _errorMessage = null;
      notifyListeners();
      return true;
    } catch (e) {
      if (epoch != _epoch) return false;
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
}
