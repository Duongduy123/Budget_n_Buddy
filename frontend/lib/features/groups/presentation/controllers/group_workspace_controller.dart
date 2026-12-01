import 'package:flutter/foundation.dart';

import '../../../../domain/entities/transaction.dart';
import '../../../../domain/entities/trip.dart';
import '../../../../domain/repos/group_budget_repo.dart';
import '../group_errors.dart';

enum GroupWorkspaceStatus { loading, ready, error }

/// Loads the authoritative ledger of ONE group: expenses, the group summary
/// and the per-member summaries. Each resource has its own failure state; a
/// failed read is "unavailable", never zero. Only the newest request applies
/// (stale responses are dropped).
class GroupWorkspaceController extends ChangeNotifier {
  final GroupBudgetRepo _repo;
  final int groupId;

  GroupWorkspaceController(this._repo, this.groupId);

  GroupWorkspaceStatus _status = GroupWorkspaceStatus.loading;
  List<Transaction>? _transactions;
  EventSummary? _summary;
  List<EventMemberSummary>? _memberSummaries;
  bool _summaryFailed = false;
  bool _summariesFailed = false;
  bool _financeDisabled = false;
  String? _errorMessage;
  int _requestId = 0;
  bool _disposed = false;

  GroupWorkspaceStatus get status => _status;
  bool get isLoading => _status == GroupWorkspaceStatus.loading;
  bool get hasError => _status == GroupWorkspaceStatus.error;
  String? get errorMessage => _errorMessage;
  List<Transaction>? get transactions => _transactions;
  EventSummary? get summary => _summary;
  List<EventMemberSummary>? get memberSummaries => _memberSummaries;
  bool get summaryFailed => _summaryFailed;
  bool get summariesFailed => _summariesFailed;

  /// Standalone financial writes/reads are switched off on the server.
  bool get financeDisabled => _financeDisabled;

  Future<void> load({bool silent = false}) async {
    final id = ++_requestId;
    if (!silent || _status != GroupWorkspaceStatus.ready) {
      _status = GroupWorkspaceStatus.loading;
      _errorMessage = null;
      _notify();
    }

    // Independent reads run together; each has its own failure. Every future
    // gets its handler immediately, so an early failure never becomes an
    // unhandled error while another read is still awaited.
    final txF = _settle(_repo.transactions(groupId));
    final sumF = _settle(_repo.summary(groupId));
    final memF = _settle(_repo.memberSummaries(groupId));

    final txR = await txF;
    final sumR = await sumF;
    final memR = await memF;
    final List<Transaction>? txs = txR.value;
    final Object? txError = txR.error;
    final EventSummary? sum = sumR.value;
    final sumFailed = sumR.error != null;
    final List<EventMemberSummary>? mems = memR.value;
    final memFailed = memR.error != null;
    if (id != _requestId) return;

    if (txError != null) {
      final err = GroupError.of(txError);
      _financeDisabled = err.financeDisabled;
      _status = GroupWorkspaceStatus.error;
      _errorMessage = err.financeDisabled
          ? err.describe('')
          : 'Không thể tải chi tiêu của nhóm.';
      // Keep any earlier authoritative values visible only for a silent reload.
      _summary = sum ?? _summary;
      _summaryFailed = sumFailed;
      _notify();
      return;
    }
    _financeDisabled = false;
    _transactions = txs;
    _summary = sum;
    _summaryFailed = sumFailed;
    _memberSummaries = mems;
    _summariesFailed = memFailed;
    _status = GroupWorkspaceStatus.ready;
    _errorMessage = null;
    _notify();
  }

  static Future<({T? value, Object? error})> _settle<T>(Future<T> f) =>
      f.then<({T? value, Object? error})>(
        (v) => (value: v, error: null),
        onError: (Object e) => (value: null, error: e),
      );

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
