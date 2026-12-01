import 'package:flutter/foundation.dart';

import '../../../../core/utils/write_outcome.dart';
import '../../../../domain/entities/group_budget.dart';
import '../../../../domain/entities/trip.dart';
import '../../../../domain/repos/group_budget_repo.dart';
import '../group_errors.dart';

/// One user offered for import, deduplicated by the server-issued user id.
class ImportCandidate {
  final int userId;
  final String name;
  final String? email;

  /// Names of the selected source groups that contain this user (display only).
  final List<String> sourceNames;
  const ImportCandidate({
    required this.userId,
    required this.name,
    this.email,
    required this.sourceNames,
  });
}

enum ImportStatus {
  /// Not sent yet.
  pending,

  /// Server confirmed the addition (2xx) or the target member list shows them.
  added,

  /// 409: the target already has this user.
  alreadyMember,

  /// Definitive refusal (403/404/400 ...): nothing was applied.
  rejected,

  /// No definitive answer (timeout, dropped connection, 5xx): the member may or
  /// may not have been added. Never auto-retried before the target is re-read.
  unknown,
}

class ImportOutcome {
  final int userId;
  final ImportStatus status;
  final String? message;
  const ImportOutcome(this.userId, this.status, [this.message]);
}

/// Selects members of the actor's accessible groups and adds them, one request
/// each, to a target group/Event through the EXISTING member API.
///
/// Rules: only identities are copied (never roles, expenses, limits, debts or
/// allocations); users are deduplicated by user id; the target's current
/// members and the actor (its owner) are never offered; there is no
/// synchronization and no atomic bulk job: every user has its own outcome.
class MemberImportController extends ChangeNotifier {
  final GroupBudgetRepo _repo;
  final int actorUserId;

  MemberImportController(this._repo, {required this.actorUserId})
    : _excluded = {actorUserId};

  /// Source groups the actor can read (the target group itself excluded).
  List<GroupBudget> _sources = const [];
  bool _loadingSources = false;
  String? _sourcesError;
  final Set<int> _selectedGroups = {};
  final Map<int, List<TripMember>> _groupMembers = {};
  final Set<int> _loadingMembers = {};
  final Map<int, String> _memberErrors = {};

  final Set<int> _selectedUsers = {};
  Set<int> _excluded;

  final Map<int, ImportOutcome> _outcomes = {};
  final Map<int, ImportCandidate> _sent = {};
  bool _running = false;
  bool _disposed = false;
  int _epoch = 0;

  Future<List<TripMember>> Function()? _loadTarget;
  Future<void> Function(int userId)? _addToTarget;

  List<GroupBudget> get sources => _sources;
  bool get loadingSources => _loadingSources;
  String? get sourcesError => _sourcesError;
  Set<int> get selectedGroupIds => Set.unmodifiable(_selectedGroups);
  bool isGroupSelected(int id) => _selectedGroups.contains(id);
  bool isLoadingMembers(int id) => _loadingMembers.contains(id);
  String? memberError(int id) => _memberErrors[id];
  Set<int> get selectedUserIds => Set.unmodifiable(_selectedUsers);
  Map<int, ImportOutcome> get outcomes => Map.unmodifiable(_outcomes);

  /// Display name of an imported user (as seen when the import started).
  String nameOf(int userId) {
    final n = _sent[userId]?.name ?? '';
    return n.isEmpty ? 'Tài khoản #$userId' : n;
  }
  bool get running => _running;
  bool get hasTarget => _loadTarget != null && _addToTarget != null;

  /// Excludes users who are already members of the target (and the actor).
  void setExcluded(Iterable<int> userIds) {
    _excluded = {actorUserId, ...userIds};
    _selectedUsers.removeWhere(_excluded.contains);
    _notify();
  }

  /// Binds the target once it exists (an Event is only known after creation).
  void bindTarget({
    required Future<List<TripMember>> Function() loadMembers,
    required Future<void> Function(int userId) addMember,
  }) {
    _loadTarget = loadMembers;
    _addToTarget = addMember;
  }

  Future<void> loadSources({int? excludeGroupId}) async {
    final epoch = ++_epoch;
    _loadingSources = true;
    _sourcesError = null;
    _notify();
    try {
      final list = await _repo.list(kind: 'ALL');
      if (epoch != _epoch) return;
      _sources = [
        for (final g in list)
          if (g.id != excludeGroupId) g,
      ];
    } catch (_) {
      if (epoch != _epoch) return;
      _sourcesError = 'Không tải được danh sách nhóm của bạn.';
    }
    _loadingSources = false;
    _notify();
  }

  Future<void> toggleGroup(int groupId, bool on) async {
    if (!on) {
      _selectedGroups.remove(groupId);
      // A user is only offered through a selected group: drop users that no
      // selected group contains any more.
      final keep = {for (final c in candidates) c.userId};
      _selectedUsers.removeWhere((u) => !keep.contains(u));
      _notify();
      return;
    }
    _selectedGroups.add(groupId);
    _notify();
    if (_groupMembers.containsKey(groupId)) return;
    _loadingMembers.add(groupId);
    _memberErrors.remove(groupId);
    _notify();
    final epoch = _epoch;
    try {
      final members = await _repo.members(groupId);
      if (epoch != _epoch) return;
      _groupMembers[groupId] = members;
    } catch (_) {
      if (epoch != _epoch) return;
      _memberErrors[groupId] = 'Không tải được thành viên của nhóm này.';
      _selectedGroups.remove(groupId);
    }
    _loadingMembers.remove(groupId);
    _notify();
  }

  /// Unique candidates across the selected groups (first-seen order).
  List<ImportCandidate> get candidates {
    final byUser = <int, List<TripMember>>{};
    final sources = <int, List<String>>{};
    for (final g in _sources) {
      if (!_selectedGroups.contains(g.id)) continue;
      for (final m in _groupMembers[g.id] ?? const <TripMember>[]) {
        if (_excluded.contains(m.userId)) continue;
        (byUser[m.userId] ??= []).add(m);
        (sources[m.userId] ??= []).add(g.name);
      }
    }
    return [
      for (final e in byUser.entries)
        ImportCandidate(
          userId: e.key,
          name: e.value
              .map((m) => m.name)
              .firstWhere((n) => n.isNotEmpty, orElse: () => ''),
          email: e.value
              .map((m) => m.email)
              .firstWhere((x) => x != null && x.isNotEmpty, orElse: () => null),
          sourceNames: sources[e.key]!,
        ),
    ];
  }

  bool isUserSelected(int id) => _selectedUsers.contains(id);

  void toggleUser(int userId, bool on) {
    if (_running || _excluded.contains(userId)) return;
    if (on) {
      _selectedUsers.add(userId);
    } else {
      _selectedUsers.remove(userId);
    }
    _notify();
  }

  bool get allSelected {
    final c = candidates;
    return c.isNotEmpty && c.every((x) => _selectedUsers.contains(x.userId));
  }

  void setAll(bool on) {
    if (_running) return;
    if (on) {
      _selectedUsers.addAll(candidates.map((c) => c.userId));
    } else {
      _selectedUsers.clear();
    }
    _notify();
  }

  // ── Execution ───────────────────────────────────────────────────────────

  bool get hasUnresolved => _outcomes.values.any(
    (o) => o.status == ImportStatus.unknown,
  );

  /// Sends one add request per selected user that has no outcome yet. A user
  /// is never sent twice here; one failure never stops the others.
  Future<void> run() async {
    if (_running || !hasTarget) return;
    _running = true;
    _notify();
    final epoch = _epoch;
    for (final c in candidates) {
      if (_selectedUsers.contains(c.userId)) _sent[c.userId] = c;
    }
    for (final id in _selectedUsers.toList()) {
      if (_disposed || epoch != _epoch) break;
      if (_outcomes.containsKey(id)) continue;
      _outcomes[id] = await _addOne(id);
      _notify();
    }
    _running = false;
    _notify();
  }

  /// After an unknown outcome: re-read the target first. Users that appear are
  /// confirmed; ONLY the ones still absent are sent again, once. If the target
  /// cannot be read, nothing is retried.
  Future<void> retryUnresolved() async {
    if (_running || !hasTarget) return;
    final pending = [
      for (final e in _outcomes.entries)
        if (e.value.status == ImportStatus.unknown) e.key,
    ];
    if (pending.isEmpty) return;
    _running = true;
    _notify();
    List<TripMember> now;
    try {
      now = await _loadTarget!();
    } catch (_) {
      _running = false;
      _notify();
      return; // cannot decide: keep them unresolved, send nothing
    }
    final present = {for (final m in now) m.userId};
    for (final id in pending) {
      if (_disposed) break;
      if (present.contains(id)) {
        _outcomes[id] = ImportOutcome(
          id,
          ImportStatus.added,
          'Đã xác nhận qua danh sách thành viên.',
        );
        continue;
      }
      _outcomes[id] = await _addOne(id);
      _notify();
    }
    _running = false;
    _notify();
  }

  Future<ImportOutcome> _addOne(int userId) async {
    try {
      await _addToTarget!(userId);
      return ImportOutcome(userId, ImportStatus.added);
    } catch (e) {
      final err = GroupError.of(e);
      if (err.status == 409) {
        return ImportOutcome(
          userId,
          ImportStatus.alreadyMember,
          'Đã là thành viên.',
        );
      }
      if (WriteOutcome.isDefinitiveRejection(e)) {
        return ImportOutcome(
          userId,
          ImportStatus.rejected,
          err.describe('Máy chủ từ chối thêm người này.'),
        );
      }
      return ImportOutcome(
        userId,
        ImportStatus.unknown,
        'Chưa xác định đã thêm hay chưa.',
      );
    }
  }

  int count(ImportStatus s) => _outcomes.values.where((o) => o.status == s).length;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _epoch++;
    super.dispose();
  }
}
