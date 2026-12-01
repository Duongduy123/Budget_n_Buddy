import 'package:flutter/foundation.dart';

import '../../../../domain/entities/transaction.dart';
import '../../../../domain/entities/trip.dart';
import '../../../../domain/repos/trip_repo.dart';

enum EventWorkspaceStatus { loading, ready, error }

/// Loads the event-wide ledger shown by the Event Details workspace:
/// all event expenses and the authoritative per-member summaries.
///
/// It consumes existing backend capabilities only
/// (`GET /events/{id}/transactions`, `GET /events/{id}/members/summary`).
/// When the data source cannot provide them (session-local or unavailable source) the
/// lists stay `null` and [isSessionLocal] is true, so the UI can say so
/// instead of silently presenting personal data as the full event ledger.
class EventWorkspaceController extends ChangeNotifier {
  final TripRepo _repo;
  final int tripId;

  EventWorkspaceController(this._repo, this.tripId);

  EventWorkspaceStatus _status = EventWorkspaceStatus.loading;
  List<Transaction>? _transactions;
  List<EventMemberSummary>? _summaries;
  bool _summariesFailed = false;
  String? _errorMessage;
  int _requestId = 0;
  bool _disposed = false;

  EventWorkspaceStatus get status => _status;
  bool get isLoading => _status == EventWorkspaceStatus.loading;
  bool get hasError => _status == EventWorkspaceStatus.error;
  String? get errorMessage => _errorMessage;

  /// Event-wide expenses from the backend, or `null` if not provided.
  List<Transaction>? get transactions => _transactions;

  /// Authoritative member summaries, or `null` if unavailable.
  List<EventMemberSummary>? get summaries => _summaries;

  /// The summaries request failed while expenses loaded (non-fatal).
  bool get summariesFailed => _summariesFailed;

  /// True once loaded and the data source provides no event-wide ledger.
  bool get isSessionLocal =>
      _status == EventWorkspaceStatus.ready && _transactions == null;

  /// Fetches both resources. [silent] keeps current data visible while
  /// refreshing (after adding an expense or pull-to-refresh).
  Future<void> load({bool silent = false}) async {
    final int id = ++_requestId;
    if (!silent || _status != EventWorkspaceStatus.ready) {
      _status = EventWorkspaceStatus.loading;
      _errorMessage = null;
      _notify();
    }

    List<Transaction>? txs;
    try {
      txs = await _repo.getEventTransactions(tripId);
    } catch (_) {
      if (id != _requestId) return;
      _status = EventWorkspaceStatus.error;
      _errorMessage = 'Không thể tải chi tiêu của sự kiện.';
      _notify();
      return;
    }

    List<EventMemberSummary>? sums;
    var sumsFailed = false;
    try {
      sums = await _repo.getMemberSummaries(tripId);
    } catch (_) {
      sumsFailed = true;
    }

    if (id != _requestId) return; // stale response
    _transactions = txs;
    _summaries = sums;
    _summariesFailed = sumsFailed;
    _status = EventWorkspaceStatus.ready;
    _errorMessage = null;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
