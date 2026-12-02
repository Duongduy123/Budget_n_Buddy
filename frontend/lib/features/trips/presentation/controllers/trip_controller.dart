import 'dart:async';
import 'package:flutter/foundation.dart';

import '../../../../core/utils/write_outcome.dart';

import '../../../../domain/entities/expense_allocation.dart';
import '../../../../domain/entities/trip.dart';
import '../../../../domain/repos/trip_repo.dart';

/// Controller for managing Trip and Group Budget state.
/// Supports user scoping, account switching guards, and stale response rejection.
class TripController extends ChangeNotifier {
  final TripRepo _repo;

  TripController(this._repo);

  List<Trip> _trips = [];
  bool _isLoading = false;

  /// Completes when the Event-list read in flight finishes (any outcome).
  Completer<void>? _readDone;
  bool _isSubmitting = false;
  String? _errorMessage;
  int? _currentUserId;
  bool _isLoaded = false;

  /// Race-condition guard: increments on every new fetch or clear request.
  /// Asynchronous responses with an outdated requestId are discarded.
  int _activeRequestId = 0;

  /// Account generation: bumped ONLY by [clear] and by switching to another
  /// account (never by a same-account refresh). Work started under an older
  /// generation never edits or notifies current state.
  int _epoch = 0;

  /// Per-Event authoritative summaries for the Event list, keyed by Event id,
  /// loaded lazily for the visible account. A failed read stays "unavailable";
  /// it is never shown as zero spending.
  final Map<int, EventSummary> _summaries = {};
  final Set<int> _summaryLoading = {};
  final Set<int> _summaryFailed = {};

  EventSummary? summaryOf(int tripId) => _summaries[tripId];
  bool summaryLoading(int tripId) => _summaryLoading.contains(tripId);
  bool summaryFailed(int tripId) => _summaryFailed.contains(tripId);

  /// Loads one Event's summary (once; [force] re-reads). Events without a
  /// `groupBudgetId` have no summary source and stay unavailable.
  Future<void> loadSummary(Trip trip, {bool force = false}) async {
    final id = trip.id;
    final gb = trip.groupBudgetId;
    if (id == null || gb == null || _currentUserId == null) return;
    if (_summaryLoading.contains(id)) return;
    if (!force && (_summaries.containsKey(id) || _summaryFailed.contains(id))) {
      return;
    }
    final epoch = _epoch;
    _summaryLoading.add(id);
    _summaryFailed.remove(id);
    try {
      final s = await _repo.getEventSummary(gb);
      if (epoch != _epoch) return;
      if (s == null || s.groupBudgetId != gb) {
        _summaryFailed.add(id);
      } else {
        _summaries[id] = s;
      }
    } catch (_) {
      if (epoch != _epoch) return;
      _summaryFailed.add(id);
    } finally {
      if (epoch == _epoch) {
        _summaryLoading.remove(id);
        notifyListeners();
      }
    }
  }

  /// Drops cached summaries so the next visible read fetches them again (after
  /// an expense, member or limit change). Only the named Events when given.
  void invalidateSummaries([Iterable<int>? tripIds]) {
    if (tripIds == null) {
      _summaries.clear();
    } else {
      for (final id in tripIds) {
        _summaries.remove(id);
      }
    }
    notifyListeners();
  }

  /// An Event create whose outcome is unknown: a NEW create waits for the
  /// user's acknowledgement after they inspected the Event list.
  final WriteOutcomeGuard _unknownCreate = WriteOutcomeGuard();
  bool get createOutcomeUnknown => _unknownCreate.isUnknown;
  void acknowledgeUnknownCreate() {
    _unknownCreate.acknowledge();
    _errorMessage = null;
    notifyListeners();
  }

  /// The Event created by the most recent confirmed [addTrip] (server identity).
  Trip? _lastCreated;
  Trip? get lastCreated => _lastCreated;

  List<Trip> get trips => List.unmodifiable(_trips);
  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;
  int? get currentUserId => _currentUserId;
  bool get isLoaded => _isLoaded;

  /// Loads trips for the specified [userId].
  /// On account switch, immediately wipes the previous user's trips.
  Future<void> load(int userId, {bool force = false}) async {
    if (!force && _currentUserId == userId && _isLoaded && !_isLoading) {
      return;
    }
    // A non-forced caller (Home asking again at start-up) joins the read that is
    // already in flight for this account instead of sending a second request.
    if (!force && _currentUserId == userId && _isLoading) {
      final running = _readDone;
      if (running != null) return running.future;
    }

    // Account switch or initial load: wipe immediately
    if (_currentUserId != userId) {
      _epoch++;
      _trips = [];
      _isLoaded = false;
      _clearSummaries();
    }

    _currentUserId = userId;
    _isLoading = true;
    _errorMessage = null;
    final int requestId = ++_activeRequestId;
    final done = Completer<void>();
    _readDone = done;
    notifyListeners();

    try {
      final fetched = await _repo.getTrips(userId);
      if (_activeRequestId != requestId) {
        // Discard stale response
        return;
      }
      _trips = fetched;
      _isLoaded = true;
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      if (_activeRequestId != requestId) {
        return;
      }
      _errorMessage = 'Không thể tải danh sách chuyến đi.';
      _isLoading = false;
      notifyListeners();
    } finally {
      if (!done.isCompleted) done.complete();
    }
  }

  /// Refreshes trips for the currently authenticated user.
  Future<void> refresh() async {
    if (_currentUserId == null) return;
    await load(_currentUserId!, force: true);
  }

  /// Clears trips and resets user state upon logout.
  void clear() {
    ++_activeRequestId;
    ++_epoch;
    _clearSummaries();
    _unknownCreate.reset();
    _trips = [];
    _currentUserId = null;
    _isLoaded = false;
    _isLoading = false;
    _errorMessage = null;
    notifyListeners();
  }

  void _clearSummaries() {
    _summaries.clear();
    _summaryLoading.clear();
    _summaryFailed.clear();
  }

  /// Current shares of one Event expense (for the edit review). Null when the
  /// Event has no allocation source; throws when it cannot be read.
  Future<List<ExpenseSplitShare>?> loadSplits(Trip trip, int transactionId) {
    final gb = trip.groupBudgetId;
    if (gb == null) return Future.value(null);
    return _repo.getTransactionSplits(gb, transactionId);
  }

  /// The Event's current per-category limits (authoritative GET).
  Future<Map<int, int>> loadCategoryLimits(int tripId) async {
    final list = await _repo.getGroupCategoryLimits(tripId);
    return {for (final l in list) l.categoryId: l.limit};
  }

  /// Applies the difference between [current] and [desired] as INDIVIDUAL
  /// per-category requests (PUT for new/changed, DELETE for removed). Each
  /// category has its own outcome; a retry should pass only the rejected ones.
  Future<List<CategoryLimitOutcome>> applyCategoryLimits(
    int tripId, {
    required Map<int, int> desired,
    required Map<int, int> current,
  }) async {
    final out = <CategoryLimitOutcome>[];
    final actor = _currentUserId;
    final epoch = _epoch;
    for (final e in desired.entries) {
      if (current[e.key] == e.value) continue;
      if (actor == null || epoch != _epoch) break;
      try {
        await _repo.setGroupCategoryLimit(tripId, e.key, e.value);
        out.add(CategoryLimitOutcome(e.key, e.value, true));
      } catch (_) {
        out.add(CategoryLimitOutcome(e.key, e.value, false));
      }
    }
    for (final id in current.keys) {
      if (desired.containsKey(id)) continue;
      if (actor == null || epoch != _epoch) break;
      try {
        await _repo.deleteGroupCategoryLimit(tripId, id);
        out.add(CategoryLimitOutcome(id, null, true));
      } catch (_) {
        out.add(CategoryLimitOutcome(id, null, false));
      }
    }
    if (epoch == _epoch) invalidateSummaries([tripId]);
    return out;
  }

  /// Re-sends ONLY the given rejected per-category requests (one each).
  Future<List<CategoryLimitOutcome>> retryCategoryLimits(
    int tripId,
    List<CategoryLimitOutcome> failed,
  ) async {
    final out = <CategoryLimitOutcome>[];
    final epoch = _epoch;
    for (final f in failed) {
      if (_currentUserId == null || epoch != _epoch) break;
      try {
        if (f.limit == null) {
          await _repo.deleteGroupCategoryLimit(tripId, f.categoryId);
        } else {
          await _repo.setGroupCategoryLimit(tripId, f.categoryId, f.limit!);
        }
        out.add(CategoryLimitOutcome(f.categoryId, f.limit, true));
      } catch (_) {
        out.add(CategoryLimitOutcome(f.categoryId, f.limit, false));
      }
    }
    if (epoch == _epoch) invalidateSummaries([tripId]);
    return out;
  }

  Future<bool> addTrip({
    required int ownerId,
    String ownerName = 'Bạn',
    required String name,
    required DateTime startDate,
    DateTime? endDate,
    int? budgetLimit,
    String? description,
  }) async {
    if (_isSubmitting) return false;
    if (_unknownCreate.isUnknown) {
      _errorMessage = 'Kết quả lần tạo sự kiện trước chưa xác định. Hãy kiểm tra danh sách sự kiện rồi xác nhận trước khi tạo sự kiện mới.';
      notifyListeners();
      return false;
    }
    _isSubmitting = true;
    notifyListeners();

    if (name.trim().isEmpty) {
      _errorMessage = 'Tên chuyến đi không được để trống.';
      _isSubmitting = false;
      notifyListeners();
      return false;
    }
    if (endDate == null) {
      _errorMessage = 'Ngày kết thúc không được để trống.';
      _isSubmitting = false;
      notifyListeners();
      return false;
    }
    if (endDate.isBefore(startDate)) {
      _errorMessage = 'Ngày kết thúc không thể trước ngày bắt đầu.';
      _isSubmitting = false;
      notifyListeners();
      return false;
    }
    final epoch = _epoch;

    try {
      final trip = Trip(
        id: null,
        name: name.trim(),
        ownerId: ownerId,
        startDate: startDate,
        endDate: endDate,
        budgetLimit: budgetLimit,
        description: description,
        members: [
          TripMember(
            userId: ownerId,
            name: ownerName.isNotEmpty ? ownerName : 'Bạn',
            isOwner: true,
          ),
        ],
        createdAt: DateTime.now(),
      );
      final added = await _repo.addTrip(trip);
      if (epoch != _epoch) return true; // account changed: caller only
      _trips.insert(0, added);
      _lastCreated = added;
      _isSubmitting = false;
      notifyListeners();
      return true;
    } catch (e) {
      if (epoch != _epoch) return false;
      if (WriteOutcome.isDefinitiveRejection(e)) {
        _errorMessage = e is ArgumentError
            ? e.message?.toString()
            : 'Không thể tạo chuyến đi.';
      } else {
        _unknownCreate.markUnknown();
        _errorMessage = 'Chưa xác định sự kiện đã được tạo hay chưa. Hãy kiểm tra danh sách sự kiện trước khi tạo lại.';
      }
      _isSubmitting = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateTrip(Trip trip) async {
    if (_isSubmitting) return false;
    _isSubmitting = true;
    notifyListeners();

    if (trip.name.trim().isEmpty) {
      _errorMessage = 'Tên chuyến đi không được để trống.';
      _isSubmitting = false;
      notifyListeners();
      return false;
    }
    if (trip.endDate == null) {
      _errorMessage = 'Ngày kết thúc không được để trống.';
      _isSubmitting = false;
      notifyListeners();
      return false;
    }
    if (trip.endDate!.isBefore(trip.startDate)) {
      _errorMessage = 'Ngày kết thúc không thể trước ngày bắt đầu.';
      _isSubmitting = false;
      notifyListeners();
      return false;
    }

    try {
      final updated = await _repo.updateTrip(trip);
      final idx = _trips.indexWhere((t) => t.id == trip.id);
      if (idx != -1) {
        _trips[idx] = updated;
      }
      _isSubmitting = false;
      notifyListeners();
      return true;
    } catch (e) {
      if (trip.id != null) {
        try {
          final refreshed = await _repo.getTripById(trip.id!);
          if (refreshed != null) {
            final idx = _trips.indexWhere((t) => t.id == trip.id);
            if (idx != -1) {
              _trips[idx] = refreshed;
            }
          }
        } catch (_) {}
      }
      _errorMessage = e.toString().contains('ngân sách thất bại')
          ? e.toString().replaceFirst('Exception: ', '')
          : 'Không thể cập nhật chuyến đi.';
      _isSubmitting = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteTrip(int tripId) async {
    try {
      await _repo.deleteTrip(tripId);
      _trips.removeWhere((t) => t.id == tripId);
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = 'Không thể xóa chuyến đi.';
      notifyListeners();
      return false;
    }
  }

  /// Adds an existing account by its real server ID. The membership shown is
  /// ALWAYS the server's list reloaded after the confirmed mutation; the
  /// submitted draft is never presented as confirmed membership.
  Future<bool> addMember(int tripId, TripMember member) =>
      _addMemberVia(tripId, () => _repo.addMember(tripId, member));

  /// Adds the existing account that owns [email] (exact text entered by the
  /// user). No identity is generated or substituted.
  Future<bool> addMemberByEmail(int tripId, String email) =>
      _addMemberVia(tripId, () => _repo.addMemberByEmail(tripId, email));

  Future<bool> _addMemberVia(int tripId, Future<void> Function() write) async {
    final actor = _currentUserId;
    if (actor == null) {
      _errorMessage = 'Chưa đăng nhập; chưa gửi yêu cầu nào.';
      notifyListeners();
      return false;
    }
    final epoch = _epoch;
    bool current() => epoch == _epoch && _currentUserId == actor;
    try {
      await write();
    } catch (e) {
      if (!current()) return false; // another account now: touch nothing
      _errorMessage = _memberErrorMessage(e);
      notifyListeners();
      return false;
    }
    // The mutation is confirmed. A failed follow-up read does not undo it, and
    // nothing is applied if the account changed meanwhile.
    List<TripMember> members;
    try {
      members = await _repo.getMembers(tripId);
    } catch (_) {
      if (current()) {
        _errorMessage = 'Đã thêm thành viên nhưng chưa tải được danh sách mới. Hãy làm mới để xem.';
        notifyListeners();
      }
      return true;
    }
    if (!current()) return true;
    final idx = _trips.indexWhere((t) => t.id == tripId);
    if (idx != -1) {
      _trips[idx] = _trips[idx].copyWith(members: members);
    }
    _errorMessage = null;
    notifyListeners();
    return true;
  }

  static String _memberErrorMessage(Object e) {
    if (e is ArgumentError) return 'Email không hợp lệ.';
    final text = e.toString();
    if (text.contains('[404]')) {
      return 'Không tìm thấy tài khoản với email này.';
    }
    if (text.contains('[400]')) {
      return 'Email hoặc thông tin thành viên không hợp lệ.';
    }
    if (text.contains('[403]')) return 'Bạn không có quyền thêm thành viên.';
    if (!RegExp(r'API Error \[\d{3}\]').hasMatch(text)) {
      // No definitive server answer (timeout, dropped connection, unusable
      // reply): the member may or may not have been added.
      return 'Chưa xác định được kết quả thêm thành viên. Hãy làm mới danh sách thành viên để kiểm tra trước khi thêm lại.';
    }
    return 'Không thể thêm thành viên.';
  }

  Future<bool> removeMember(int tripId, int memberUserId) async {
    try {
      await _repo.removeMember(tripId, memberUserId);
      final idx = _trips.indexWhere((t) => t.id == tripId);
      if (idx != -1) {
        final current = _trips[idx];
        _trips[idx] = current.copyWith(
          members: current.members
              .where((m) => m.userId != memberUserId)
              .toList(),
        );
      }
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = 'Không thể xóa thành viên.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateBudgetLimit(int tripId, int? totalLimit) async {
    try {
      await _repo.updateBudgetLimit(tripId, totalLimit);
      final idx = _trips.indexWhere((t) => t.id == tripId);
      if (idx != -1) {
        _trips[idx] = _trips[idx].copyWith(budgetLimit: totalLimit);
      }
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = 'Không thể cập nhật hạn mức chuyến đi.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> attachTransaction(int tripId, int transactionId) async {
    try {
      await _repo.attachTransaction(tripId, transactionId);
      return true;
    } catch (e) {
      _errorMessage = 'Không thể gắn giao dịch vào chuyến đi.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> detachTransaction(int tripId, int transactionId) async {
    try {
      await _repo.detachTransaction(tripId, transactionId);
      return true;
    } catch (e) {
      _errorMessage = 'Không thể tách giao dịch khỏi chuyến đi.';
      notifyListeners();
      return false;
    }
  }

  Trip? findById(int id) {
    try {
      return _trips.firstWhere((t) => t.id == id);
    } catch (_) {
      return null;
    }
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}

/// Result of one per-category Event limit request. [limit] null = removal.
class CategoryLimitOutcome {
  final int categoryId;
  final int? limit;
  final bool ok;
  const CategoryLimitOutcome(this.categoryId, this.limit, this.ok);
}
