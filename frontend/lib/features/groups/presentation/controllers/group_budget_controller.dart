import 'package:flutter/foundation.dart';

import '../../../../core/utils/write_outcome.dart';
import '../../../../domain/entities/group_budget.dart';
import '../../../../domain/entities/trip.dart';
import '../../../../domain/repos/group_budget_repo.dart';
import '../group_errors.dart';

/// Result of one per-category limit request. [limit] null = removal.
class GroupCategoryLimitOutcome {
  final int categoryId;
  final int? limit;
  final bool ok;
  const GroupCategoryLimitOutcome(this.categoryId, this.limit, this.ok);
}

/// Account-scoped state of the actor's GroupBudgets (standalone AND Event
/// groups; Event identity stays a separate field). Stale responses and work
/// started under another account are discarded (epoch fencing, like
/// `TripController`).
class GroupBudgetController extends ChangeNotifier {
  final GroupBudgetRepo _repo;
  GroupBudgetController(this._repo);

  List<GroupBudget> _groups = const [];
  bool _isLoading = false;
  bool _isSubmitting = false;
  bool _isLoaded = false;
  String? _errorMessage;
  bool _financeDisabled = false;
  int? _currentUserId;
  int _requestId = 0;
  int _epoch = 0;
  GroupBudget? _lastCreated;

  final Map<int, List<TripMember>> _members = {};
  final WriteOutcomeGuard _unknownCreate = WriteOutcomeGuard();

  List<GroupBudget> get groups => List.unmodifiable(_groups);
  List<GroupBudget> get standalone =>
      List.unmodifiable(_groups.where((g) => g.isStandalone));
  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  bool get isLoaded => _isLoaded;
  String? get errorMessage => _errorMessage;
  int? get currentUserId => _currentUserId;
  GroupBudget? get lastCreated => _lastCreated;

  /// The server answered 409 GROUP_FINANCE_NOT_ENABLED for the last action:
  /// standalone financial writes are switched off on this backend.
  bool get financeDisabled => _financeDisabled;
  bool get createOutcomeUnknown => _unknownCreate.isUnknown;

  GroupBudget? findById(int id) {
    for (final g in _groups) {
      if (g.id == id) return g;
    }
    return null;
  }

  /// Group of an Event (by the Event id), if the actor can see it.
  GroupBudget? findByEvent(int eventId) {
    for (final g in _groups) {
      if (g.eventId == eventId) return g;
    }
    return null;
  }

  List<TripMember>? membersOf(int groupId) => _members[groupId];

  void clearError() {
    _errorMessage = null;
    _financeDisabled = false;
    notifyListeners();
  }

  void acknowledgeUnknownCreate() {
    _unknownCreate.acknowledge();
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> load(int userId, {bool force = false}) async {
    if (!force && _currentUserId == userId && _isLoaded && !_isLoading) return;
    if (_currentUserId != userId) {
      _epoch++;
      _groups = const [];
      _members.clear();
      _isLoaded = false;
      _unknownCreate.reset();
    }
    _currentUserId = userId;
    _isLoading = true;
    _errorMessage = null;
    final id = ++_requestId;
    notifyListeners();
    try {
      final list = await _repo.list(kind: 'ALL');
      if (id != _requestId) return;
      _groups = list;
      _isLoaded = true;
    } catch (_) {
      if (id != _requestId) return;
      _errorMessage = 'Không thể tải danh sách nhóm chi tiêu.';
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<void> refresh() async {
    final u = _currentUserId;
    if (u == null) return;
    await load(u, force: true);
  }

  void clear() {
    ++_requestId;
    ++_epoch;
    _groups = const [];
    _members.clear();
    _currentUserId = null;
    _isLoaded = false;
    _isLoading = false;
    _isSubmitting = false;
    _errorMessage = null;
    _financeDisabled = false;
    _lastCreated = null;
    _unknownCreate.reset();
    notifyListeners();
  }

  // ── Members ─────────────────────────────────────────────────────────────

  /// Authoritative active members of [groupId] (cached per account). Returns
  /// null when they cannot be read; a failure is never shown as "no members".
  Future<List<TripMember>?> loadMembers(int groupId, {bool force = false}) async {
    if (!force && _members.containsKey(groupId)) return _members[groupId];
    final epoch = _epoch;
    try {
      final list = await _repo.members(groupId);
      if (epoch != _epoch) return null;
      _members[groupId] = list;
      notifyListeners();
      return list;
    } catch (_) {
      return null;
    }
  }

  // ── Mutations ───────────────────────────────────────────────────────────

  bool _guardStart() {
    if (_currentUserId == null) {
      _errorMessage = 'Chưa đăng nhập; chưa gửi yêu cầu nào.';
      notifyListeners();
      return false;
    }
    if (_isSubmitting) return false;
    _isSubmitting = true;
    _errorMessage = null;
    _financeDisabled = false;
    notifyListeners();
    return true;
  }

  void _fail(Object e, String fallback, {bool write = true}) {
    final err = GroupError.of(e);
    _financeDisabled = err.financeDisabled;
    if (e is ArgumentError) {
      _errorMessage = e.message?.toString() ?? fallback;
    } else if (!write || err.hasDefinitiveAnswer) {
      _errorMessage = err.describe(fallback);
    } else {
      _errorMessage =
          'Chưa xác định được kết quả. Hãy làm mới để kiểm tra trước khi thử lại.';
    }
  }

  Future<bool> create({
    required String name,
    required String tag,
    int? totalLimit,
  }) async {
    if (_unknownCreate.isUnknown) {
      _errorMessage =
          'Kết quả lần tạo nhóm trước chưa xác định. Hãy kiểm tra danh sách nhóm rồi xác nhận trước khi tạo nhóm mới.';
      notifyListeners();
      return false;
    }
    if (!_guardStart()) return false;
    final epoch = _epoch;
    try {
      final g = await _repo.create(name: name, tag: tag, totalLimit: totalLimit);
      if (epoch != _epoch) return true;
      _lastCreated = g;
      _groups = [..._groups, g];
      _isSubmitting = false;
      notifyListeners();
      return true;
    } catch (e) {
      if (epoch != _epoch) return false;
      if (WriteOutcome.isDefinitiveRejection(e)) {
        _fail(e, 'Không thể tạo nhóm.');
      } else {
        _unknownCreate.markUnknown();
        _errorMessage =
            'Chưa xác định nhóm đã được tạo hay chưa. Hãy làm mới danh sách nhóm trước khi tạo lại.';
      }
      _isSubmitting = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> _mutate(
    Future<GroupBudget?> Function() write,
    String fallback,
  ) async {
    if (!_guardStart()) return false;
    final epoch = _epoch;
    try {
      final updated = await write();
      if (epoch != _epoch) return true;
      if (updated != null) _replace(updated);
      _isSubmitting = false;
      notifyListeners();
      return true;
    } catch (e) {
      if (epoch != _epoch) return false;
      _fail(e, fallback);
      _isSubmitting = false;
      notifyListeners();
      return false;
    }
  }

  void _replace(GroupBudget g) {
    _groups = [for (final x in _groups) x.id == g.id ? g : x];
  }

  Future<bool> rename(int id, {String? name, String? tag}) => _mutate(
    () => _repo.patch(id, name: name, tag: tag),
    'Không thể cập nhật nhóm.',
  );

  Future<bool> setBudget(int id, int? totalLimit) => _mutate(
    () => _repo.setBudget(id, totalLimit),
    'Không thể cập nhật hạn mức nhóm.',
  );

  Future<bool> transferOwnership(int id, int userId) async {
    final ok = await _mutate(
      () => _repo.transferOwnership(id, userId),
      'Không thể chuyển quyền sở hữu.',
    );
    if (ok) _members.remove(id);
    return ok;
  }

  Future<bool> archive(int id) async {
    final ok = await _mutate(() async {
      await _repo.archive(id);
      return null;
    }, 'Không thể lưu trữ nhóm.');
    if (ok) _drop(id);
    return ok;
  }

  Future<bool> leave(int id) async {
    final ok = await _mutate(() async {
      await _repo.leave(id);
      return null;
    }, 'Không thể rời nhóm.');
    if (ok) _drop(id);
    return ok;
  }

  void _drop(int id) {
    _groups = [for (final g in _groups) if (g.id != id) g];
    _members.remove(id);
    notifyListeners();
  }

  Future<bool> removeMember(int id, int userId) async {
    final ok = await _mutate(() async {
      await _repo.removeMember(id, userId);
      return null;
    }, 'Không thể xóa thành viên.');
    if (ok) await loadMembers(id, force: true);
    return ok;
  }

  Future<bool> addMemberByEmail(int id, String email) async {
    final ok = await _mutate(() async {
      await _repo.addMemberByEmail(id, email);
      return null;
    }, 'Không thể thêm thành viên.');
    if (ok) await loadMembers(id, force: true);
    return ok;
  }

  // ── Per-category limits (each category has its own outcome) ────────────

  Future<Map<int, int>> loadCategoryLimits(int id) async {
    final list = await _repo.categoryLimits(id);
    return {for (final l in list) l.categoryId: l.limit};
  }

  Future<List<GroupCategoryLimitOutcome>> applyCategoryLimits(
    int id, {
    required Map<int, int> desired,
    required Map<int, int> current,
  }) async {
    final out = <GroupCategoryLimitOutcome>[];
    final epoch = _epoch;
    for (final e in desired.entries) {
      if (current[e.key] == e.value) continue;
      if (epoch != _epoch) break;
      out.add(await _setOne(id, e.key, e.value));
    }
    for (final cid in current.keys) {
      if (desired.containsKey(cid)) continue;
      if (epoch != _epoch) break;
      out.add(await _setOne(id, cid, null));
    }
    return out;
  }

  Future<List<GroupCategoryLimitOutcome>> retryCategoryLimits(
    int id,
    List<GroupCategoryLimitOutcome> failed,
  ) async {
    final out = <GroupCategoryLimitOutcome>[];
    final epoch = _epoch;
    for (final f in failed) {
      if (epoch != _epoch) break;
      out.add(await _setOne(id, f.categoryId, f.limit));
    }
    return out;
  }

  Future<GroupCategoryLimitOutcome> _setOne(int id, int cat, int? limit) async {
    try {
      if (limit == null) {
        await _repo.deleteCategoryLimit(id, cat);
      } else {
        await _repo.setCategoryLimit(id, cat, limit);
      }
      return GroupCategoryLimitOutcome(cat, limit, true);
    } catch (_) {
      return GroupCategoryLimitOutcome(cat, limit, false);
    }
  }
}
