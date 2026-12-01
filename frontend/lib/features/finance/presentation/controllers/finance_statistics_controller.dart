import 'package:flutter/foundation.dart';

import '../../../../domain/entities/finance_statistics.dart';
import '../../../../domain/repos/finance_statistics_repo.dart';

enum StatisticsLoadState { initial, loading, loaded, error }

/// Holds the CURRENT account's personal finance statistics for one month.
///
/// Same lifecycle rules as the other account-scoped controllers: [clear]
/// (logout / account switch) wipes data and invalidates pending reads and
/// closes the controller until [activate]; a read that finishes for an older
/// account or an older request is discarded. A failed read never turns into a
/// zero: [statistics] keeps the last confirmed value (shown as stale) or null.
class FinanceStatisticsController extends ChangeNotifier {
  final FinanceStatisticsRepo _repo;
  final DateTime Function() _now;

  FinanceStatisticsController(this._repo, {DateTime Function()? now})
    : _now = now ?? DateTime.now {
    final n = _now();
    _month = DateTime(n.year, n.month);
  }

  StatisticsLoadState _state = StatisticsLoadState.initial;
  FinanceStatistics? _statistics;
  late DateTime _month;
  int? _currentUserId;
  bool _closed = false;
  int _epoch = 0;
  int _readSeq = 0;
  int _reads = 0;

  StatisticsLoadState get state => _state;

  /// Last confirmed statistics for [month] of the current account (may be stale
  /// when [state] is error after a failed refresh).
  FinanceStatistics? get statistics => _statistics;
  DateTime get month => _month;
  int? get currentUserId => _currentUserId;
  bool get isClosed => _closed;
  bool get isLoaded => _statistics != null;

  /// Number of read requests started (diagnostics / tests).
  int get readCount => _reads;

  bool get canGoNext {
    final n = _now();
    return _month.isBefore(DateTime(n.year, n.month));
  }

  void activate() => _closed = false;

  void clear() {
    _closed = true;
    _loading = null;
    _lastAttemptAt = null;
    _epoch++;
    _readSeq++;
    _currentUserId = null;
    _statistics = null;
    _state = StatisticsLoadState.initial;
    final n = _now();
    _month = DateTime(n.year, n.month);
    notifyListeners();
  }

  Future<void>? _loading;
  int? _loadingUser;
  DateTime? _loadingMonth;

  /// A read attempt (successful or not) for the same account/month started
  /// within this window is not repeated by a screen that merely re-mounts.
  @visibleForTesting
  static Duration freshFor = const Duration(seconds: 5);
  DateTime? _lastAttemptAt;
  int? _lastAttemptUser;
  DateTime? _lastAttemptMonth;

  /// [load], unless the same account/month was just attempted. An explicit
  /// retry ("Tải lại") calls [load] directly.
  Future<void> loadIfNeeded(int userId) {
    final at = _lastAttemptAt;
    if (!_closed &&
        at != null &&
        _lastAttemptUser == userId &&
        _lastAttemptMonth == _month &&
        DateTime.now().difference(at) < freshFor) {
      return _loading ?? Future.value();
    }
    return load(userId);
  }

  /// Reads [month] for [userId]. Nothing of a previous account (or month)
  /// stays visible while the new read is pending.

  /// An identical load (same account and month) already running is joined
  /// instead of repeated (e.g. the section is mounted twice while the page
  /// settles its layout).
  Future<void> load(int userId) {
    if (_closed) return Future.value();
    final running = _loading;
    if (running != null && _loadingUser == userId && _loadingMonth == _month) {
      return running;
    }
    if (_currentUserId != userId) _statistics = null;
    _currentUserId = userId;
    _lastAttemptAt = DateTime.now();
    _lastAttemptUser = userId;
    _lastAttemptMonth = _month;
    final started = _read(userId, keepVisible: false);
    _loading = started;
    _loadingUser = userId;
    _loadingMonth = _month;
    started.whenComplete(() {
      if (identical(_loading, started)) _loading = null;
    });
    return started;
  }

  /// Authoritative re-read after a confirmed financial change (payment,
  /// expense). No-op for an account that has not loaded or has left.
  Future<void> refresh() async {
    final userId = _currentUserId;
    if (_closed || userId == null) return;
    await _read(userId, keepVisible: true);
  }

  Future<void> _read(int userId, {required bool keepVisible}) async {
    final epoch = _epoch;
    final seq = ++_readSeq;
    final requested = _month;
    if (!keepVisible) _statistics = null;
    _state = StatisticsLoadState.loading;
    _reads++;
    notifyListeners();
    try {
      final stats = await _repo.load(
        year: requested.year,
        month: requested.month,
      );
      if (epoch != _epoch || seq != _readSeq) return; // stale
      _statistics = stats;
      _state = StatisticsLoadState.loaded;
    } catch (_) {
      if (epoch != _epoch || seq != _readSeq) return;
      _state = StatisticsLoadState.error;
    }
    notifyListeners();
  }

  void previousMonth() => _select(DateTime(_month.year, _month.month - 1));

  void nextMonth() {
    if (!canGoNext) return;
    _select(DateTime(_month.year, _month.month + 1));
  }

  void _select(DateTime month) {
    final userId = _currentUserId;
    if (_closed || userId == null) return;
    _month = month;
    // A different month's numbers must never be shown under this month.
    _statistics = null;
    load(userId);
  }
}
