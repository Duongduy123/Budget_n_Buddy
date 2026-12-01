import 'api_fields.dart';

/// Classification of a failed WRITE and the small "outcome unknown" barrier the
/// non-idempotent creates (expense, wallet, Event) share.
///
/// A definite rejection is an HTTP 4xx answer (the server refused: nothing was
/// applied). Anything else after dispatch (timeout, dropped connection, 5xx, an
/// unusable 2xx body) may have been applied: the outcome is UNKNOWN. A later
/// list/balance read never proves either way, so the barrier is released only by
/// the user's explicit acknowledgement; the original intent is never retried
/// automatically and is never presented as a retry of a different intent.
class WriteOutcome {
  WriteOutcome._();

  static final RegExp _status = RegExp(r'API Error \[(\d{3})\]');

  /// HTTP status carried by an [Exception] thrown for a non-2xx answer.
  static int? statusOf(Object e) {
    final m = _status.firstMatch(e.toString());
    return m == null ? null : int.parse(m.group(1)!);
  }

  /// True when the server definitively refused the write (4xx), or the request
  /// was rejected locally before anything was sent ([ArgumentError]).
  static bool isDefinitiveRejection(Object e) {
    if (e is ArgumentError) return true;
    if (e is ApiDataException) return false;
    final s = statusOf(e);
    return s != null && s >= 400 && s < 500;
  }
}

/// Barrier armed by an unknown write outcome.
class WriteOutcomeGuard {
  bool _unknown = false;

  /// A previous submission may or may not have been applied.
  bool get isUnknown => _unknown;

  void markUnknown() => _unknown = true;

  /// The user confirmed they inspected the data; a NEW submission may proceed.
  void acknowledge() => _unknown = false;

  void reset() => _unknown = false;
}
