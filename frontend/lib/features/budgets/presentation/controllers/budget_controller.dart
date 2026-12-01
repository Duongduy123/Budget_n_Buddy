import 'package:flutter/foundation.dart';

import '../../../../core/utils/api_fields.dart';
import '../../../../core/utils/vnd_amount.dart';
import '../../../../domain/entities/budget.dart';
import '../../../../domain/repos/budget_repo.dart';
import '../../../../domain/usecases/budget_usecases.dart';

enum BudgetLoadState { initial, loading, loaded, error }

class BudgetController extends ChangeNotifier {
  final BudgetRepo _budgetRepo;
  final GetBudgetProgress _getBudgetProgress;

  BudgetController(this._budgetRepo, this._getBudgetProgress);

  BudgetLoadState _state = BudgetLoadState.initial;
  List<Budget> _budgets = [];
  BudgetProgress? _currentProgress;
  String? _errorMessage;
  bool _isSubmitting = false;
  DateTime _selectedMonth = DateTime.now();

  BudgetLoadState get state => _state;
  List<Budget> get budgets => _budgets;
  BudgetProgress? get currentProgress => _currentProgress;
  String? get errorMessage => _errorMessage;
  bool get isSubmitting => _isSubmitting;
  DateTime get selectedMonth => _selectedMonth;
  Budget? get currentBudget => _budgets.firstWhere(
    (b) => b.year == _selectedMonth.year && b.month == _selectedMonth.month,
    orElse: () => Budget(
      userId: 0,
      year: _selectedMonth.year,
      month: _selectedMonth.month,
      totalLimit: 0,
      createdAt: DateTime.now(),
    ),
  );

  bool get hasCurrentBudget => _budgets.any(
    (b) =>
        b.year == _selectedMonth.year &&
        b.month == _selectedMonth.month &&
        b.id != null &&
        b.id! > 0,
  );

  /// Account the current data belongs to.
  int? _currentUserId;

  /// Logout barrier. [clear] closes the controller: no load and no mutation
  /// is started until the app re-opens it with [activate] for a signed-in
  /// account. (Epoch checks only discard results; this refuses new work.)
  bool _closed = false;
  bool get isClosed => _closed;

  /// Re-opens the controller for an authenticated account (no notification).
  void activate() => _closed = false;

  /// Account generation (bumped by [clear]), latest-read-wins sequence for
  /// full loads, a counter of locally applied writes, and ONE progress
  /// revision shared by every path that assigns [_currentProgress].
  int _epoch = 0;
  int _readSeq = 0;
  int _writeSeq = 0;
  int _progressRev = 0;

  int? get currentUserId => _currentUserId;

  /// Wipes all account data (logout / account switch) and invalidates pending
  /// reads and writes started for the previous account.
  void clear() {
    _closed = true;
    _epoch++;
    _readSeq++;
    _progressRev++;
    _loading = null;
    _loadedAt = null;
    _currentUserId = null;
    _state = BudgetLoadState.initial;
    _budgets = [];
    _currentProgress = null;
    _errorMessage = null;
    _isSubmitting = false;
    _selectedMonth = DateTime.now();
    notifyListeners();
  }

  /// The full load currently running, so an identical request (same account and
  /// month, e.g. a screen opening while the notification target is already
  /// loading it) joins it instead of repeating four GETs. Cleared by [clear].
  Future<void>? _loading;
  int? _loadingUser;
  int? _loadingMonthKey;

  Future<void> load(int userId) {
    if (_closed) return Future.value();
    final monthKey = _selectedMonth.year * 100 + _selectedMonth.month;
    final running = _loading;
    if (running != null && _loadingUser == userId && _loadingMonthKey == monthKey) {
      return running;
    }
    final started = _load(userId);
    _loading = started;
    _loadingUser = userId;
    _loadingMonthKey = monthKey;
    started.whenComplete(() {
      if (identical(_loading, started)) _loading = null;
    });
    return started;
  }

  /// A completed full load is considered fresh for this long: a screen opened
  /// right after the same data was read (e.g. through a notification target)
  /// does not read it all again. Writes update local state themselves.
  @visibleForTesting
  static Duration freshFor = const Duration(seconds: 5);
  DateTime? _loadedAt;
  int? _loadedUser;
  int? _loadedMonthKey;

  /// [load], unless the same account/month was loaded moments ago.
  Future<void> loadIfNeeded(int userId) {
    final at = _loadedAt;
    final monthKey = _selectedMonth.year * 100 + _selectedMonth.month;
    if (!_closed &&
        _state == BudgetLoadState.loaded &&
        at != null &&
        _loadedUser == userId &&
        _loadedMonthKey == monthKey &&
        DateTime.now().difference(at) < freshFor) {
      return Future.value();
    }
    return load(userId);
  }

  Future<void> _load(int userId) async {
    if (_currentUserId != userId) {
      _budgets = [];
      _currentProgress = null;
    }
    _currentUserId = userId;
    final epoch = _epoch;
    final seq = ++_readSeq;
    _state = BudgetLoadState.loading;
    notifyListeners();
    // A read that started before a local write is re-read (a GET) rather than
    // allowed to overwrite the newer state; bounded to two re-reads.
    for (var attempt = 0; ; attempt++) {
      final writes = _writeSeq;
      final pRev = ++_progressRev; // this read is now the latest progress read
      try {
        final budgets = await _budgetRepo.getBudgets(userId);
        final progress = await _getBudgetProgress(
          userId,
          _selectedMonth.year,
          _selectedMonth.month,
        );
        if (epoch != _epoch || seq != _readSeq) return; // stale
        if (writes != _writeSeq) {
          if (attempt < 2) continue;
          _state = BudgetLoadState.loaded; // keep the newer local state
          break;
        }
        _budgets = budgets;
        // Only the latest progress request may assign progress.
        if (pRev == _progressRev) _currentProgress = progress;
        _state = BudgetLoadState.loaded;
        _errorMessage = null;
        _loadedAt = DateTime.now();
        _loadedUser = userId;
        _loadedMonthKey = _selectedMonth.year * 100 + _selectedMonth.month;
      } catch (e) {
        if (epoch != _epoch || seq != _readSeq) return;
        _errorMessage = 'Không thể tải ngân sách. Vui lòng thử lại.';
        _state = BudgetLoadState.error;
      }
      break;
    }
    notifyListeners();
  }

  Future<void> refreshProgress(int userId) async {
    if (_closed) return;
    final epoch = _epoch;
    final pRev = ++_progressRev;
    try {
      final progress = await _getBudgetProgress(
        userId,
        _selectedMonth.year,
        _selectedMonth.month,
      );
      if (epoch != _epoch || pRev != _progressRev) return; // stale
      _currentProgress = progress;
      _errorMessage = null;
      notifyListeners();
    } catch (_) {
      // Read-only refresh failure: the previous progress stays (now stale) and
      // the caller is told; a confirmed write elsewhere is never reversed.
      if (epoch != _epoch || pRev != _progressRev) return;
      _errorMessage = 'Chưa làm mới được tiến độ ngân sách.';
      notifyListeners();
    }
  }

  Future<bool> saveBudget({
    required int userId,
    required int totalLimit,
    required List<CategoryBudgetLimit> categoryLimits,
    int? existingId,
  }) async {
    if (_closed || _isSubmitting) return false;
    if (!VndAmount.isValidAmount(totalLimit)) {
      _errorMessage = 'Ngân sách phải là số nguyên VND lớn hơn 0 và trong giới hạn cho phép';
      notifyListeners();
      return false;
    }
    for (final lim in categoryLimits) {
      if (!VndAmount.isValidAmount(lim.limit)) {
        _errorMessage = 'Giới hạn danh mục phải là số nguyên VND lớn hơn 0; hãy cập nhật giới hạn danh mục bằng 0 trước khi lưu.';
        notifyListeners();
        return false;
      }
    }
    _isSubmitting = true;
    final epoch = _epoch;
    notifyListeners();
    final budget = Budget(
      id: existingId,
      userId: userId,
      year: _selectedMonth.year,
      month: _selectedMonth.month,
      totalLimit: totalLimit,
      categoryLimits: categoryLimits,
      createdAt: DateTime.now(),
    );

    // 1. The write. Only a failure here is reported as a failed save.
    final Budget saved;
    try {
      saved = (existingId != null && existingId > 0)
          ? await _budgetRepo.updateBudget(budget)
          : await _budgetRepo.addBudget(budget);
    } catch (e) {
      if (epoch != _epoch) return false;
      _errorMessage = (e is ApiDataException && e.writeOutcomeUnknown)
          ? e
                .toString() // unknown outcome: not a definite failure
          : 'Không thể lưu ngân sách. Vui lòng thử lại.';
      _isSubmitting = false;
      notifyListeners();
      return false;
    }
    if (epoch != _epoch) return true; // account changed: caller only

    // 2. The write is confirmed: apply it and fence older reads.
    if (existingId != null && existingId > 0) {
      final idx = _budgets.indexWhere((b) => b.id == saved.id);
      if (idx != -1) _budgets[idx] = saved;
    } else {
      _budgets.removeWhere(
        (b) => b.year == saved.year && b.month == saved.month,
      );
      _budgets.add(saved);
    }
    _writeSeq++; // older in-flight full loads must not overwrite this state
    final pRev = ++_progressRev; // older progress reads can no longer assign

    // 3. The follow-up progress read. Its failure never turns the confirmed
    // save into a failure.
    try {
      final progress = await _getBudgetProgress(
        userId,
        _selectedMonth.year,
        _selectedMonth.month,
      );
      if (epoch != _epoch) return true;
      if (pRev == _progressRev) _currentProgress = progress;
    } catch (_) {
      if (epoch != _epoch) return true;
      _errorMessage = 'Đã lưu ngân sách; chưa tải được tiến độ mới.';
    }
    _isSubmitting = false;
    notifyListeners();
    return true;
  }

  void selectMonth(DateTime month, int userId) {
    _selectedMonth = month;
    load(userId);
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}
