import 'vnd_amount.dart';

/// A successful (2xx) backend response whose shape or required fields are not
/// what the canonical contract defines (FDI-013). It is an explicit data error:
/// nothing is substituted, defaulted or silently skipped.
class ApiDataException implements Exception {
  final String message;

  /// True when the failing response answered a WRITE: the server may already
  /// have committed it, so the result is unknown (never a definite failure and
  /// never replayed automatically).
  final bool writeOutcomeUnknown;

  /// HTTP status of the successful (2xx) response that could not be used.
  final int? statusCode;

  const ApiDataException(
    this.message, {
    this.writeOutcomeUnknown = false,
    this.statusCode,
  });

  ApiDataException asUnknownWrite() => writeOutcomeUnknown
      ? this
      : ApiDataException(
          message,
          writeOutcomeUnknown: true,
          statusCode: statusCode,
        );

  @override
  String toString() {
    final http = statusCode == null ? '' : 'HTTP $statusCode, ';
    return writeOutcomeUnknown
        ? 'Máy chủ đã phản hồi nhưng dữ liệu không hợp lệ ($http$message). '
              'Kết quả chưa xác định; hãy kiểm tra lại dữ liệu trước khi thực hiện lại thao tác.'
        : 'Dữ liệu từ máy chủ không hợp lệ ($http$message).';
  }
}

/// Strict readers for authoritative JSON. Money is an exact integer in
/// 0..[VndAmount.maxSafe] (never `toInt()`), IDs are positive integers.
class ApiFields {
  ApiFields._();

  static Never _fail(String field, String why, bool unknownWrite) =>
      throw ApiDataException('$field: $why', writeOutcomeUnknown: unknownWrite);

  /// Required positive integer server ID.
  static int id(Map<String, dynamic> j, String key, {bool write = false}) {
    final v = j[key];
    if (v is int && v > 0 && v <= VndAmount.maxSafe) return v;
    _fail(
      key,
      v == null ? 'missing' : 'not a positive integer within the exact range',
      write,
    );
  }

  static int? optionalId(
    Map<String, dynamic> j,
    String key, {
    bool write = false,
  }) {
    if (j[key] == null) return null;
    return id(j, key, write: write);
  }

  /// Required exact whole-VND amount. Negative only when [allowNegative]
  /// (documented signed balances); always within the safe-integer bound.
  static int money(
    Map<String, dynamic> j,
    String key, {
    bool allowNegative = false,
    bool write = false,
  }) {
    final v = j[key];
    if (v == null) _fail(key, 'missing', write);
    return _moneyValue(v, key, allowNegative, write);
  }

  static int? optionalMoney(
    Map<String, dynamic> j,
    String key, {
    bool allowNegative = false,
    bool write = false,
  }) {
    final v = j[key];
    if (v == null) return null;
    return _moneyValue(v, key, allowNegative, write);
  }

  static int _moneyValue(Object v, String key, bool allowNegative, bool write) {
    if (v is! int) _fail(key, 'not an exact integer amount', write);
    final min = allowNegative ? -VndAmount.maxSafe : 0;
    if (v < min || v > VndAmount.maxSafe) {
      _fail(key, 'amount outside the exact integer range', write);
    }
    return v;
  }

  static final RegExp _iso = RegExp(
    r'^(\d{4})-(\d{2})-(\d{2})(?:[T ](\d{2}):(\d{2})(?::(\d{2})(?:\.\d{1,9})?)?)?'
    r'(Z|[+-]\d{2}(?::?\d{2})?)?$',
  );

  /// Strict ISO-8601 check: every component must be a real calendar/clock value
  /// (2026-02-30 and 24:00 are rejected, never normalized into another date).
  /// [hasOffset] reports whether the text carries Z or an offset.
  static bool isValidIso(
    String text, {
    void Function(bool hasOffset)? onOffset,
    bool allowOffset = true,
    bool allowTime = true,
  }) {
    final m = _iso.firstMatch(text);
    if (m == null) return false;
    if (!allowOffset && m.group(7) != null) return false;
    if (!allowTime && m.group(4) != null) return false;
    final y = int.parse(m.group(1)!);
    final mo = int.parse(m.group(2)!);
    final d = int.parse(m.group(3)!);
    if (mo < 1 || mo > 12 || d < 1 || d > DateTime.utc(y, mo + 1, 0).day) {
      return false;
    }
    if (m.group(4) != null) {
      if (int.parse(m.group(4)!) > 23 || int.parse(m.group(5)!) > 59) {
        return false;
      }
      if (m.group(6) != null && int.parse(m.group(6)!) > 59) return false;
    }
    onOffset?.call(m.group(7) != null);
    return true;
  }

  /// Required business date / date-time (client-local semantics, as stored).
  static DateTime date(
    Map<String, dynamic> j,
    String key, {
    bool write = false,
  }) {
    final v = j[key];
    if (v == null) _fail(key, 'missing', write);
    final parsed = (v is String && isValidIso(v)) ? DateTime.tryParse(v) : null;
    if (parsed == null) _fail(key, 'not a valid calendar date', write);
    return parsed;
  }

  /// Optional business date: absent stays null, a present malformed value is an error.
  static DateTime? optionalDate(
    Map<String, dynamic> j,
    String key, {
    bool write = false,
  }) {
    if (j[key] == null) return null;
    return date(j, key, write: write);
  }

  /// Transaction business date: a valid OFFSET-FREE LocalDateTime (or plain
  /// date). An offset is forbidden: it would silently convert the stored local
  /// date-time into another instant/day.
  static DateTime localDateTime(
    Map<String, dynamic> j,
    String key, {
    bool write = false,
  }) {
    final v = j[key];
    if (v == null) _fail(key, 'missing', write);
    final ok = v is String && isValidIso(v, allowOffset: false);
    final parsed = ok ? DateTime.tryParse(v) : null;
    if (parsed == null) {
      _fail(key, 'not a valid offset-free local date-time', write);
    }
    return parsed;
  }

  /// Event start/end date: exactly YYYY-MM-DD and a real calendar date.
  static DateTime eventDate(Object? v, String key, {bool write = false}) {
    if (v is! String || !isValidIso(v, allowOffset: false, allowTime: false)) {
      _fail(key, 'not a valid YYYY-MM-DD date', write);
    }
    final parsed = DateTime.tryParse(v);
    if (parsed == null) _fail(key, 'not a valid YYYY-MM-DD date', write);
    return parsed;
  }

  /// Decodes a SUCCESSFUL write response. Any decoding problem (including an
  /// ordinary type/format error from a malformed field) is an unknown write
  /// outcome, never an unclassified failure the caller could treat as
  /// "definitely not applied".
  static T decodeWrite<T>(T Function() parse) {
    try {
      return parse();
    } on ApiDataException catch (e) {
      throw e.asUnknownWrite();
    } catch (e) {
      throw ApiDataException(
        'malformed response field ($e)',
        writeOutcomeUnknown: true,
      );
    }
  }

  /// Optional AUDIT timestamp (createdAt/updatedAt). Absent or null stays null
  /// (the backend does not guarantee it on write responses); a present value
  /// must be valid, and an offset-free value is UTC (documented backend
  /// behavior), so it is parsed as UTC. Never fabricated.
  static DateTime? optionalUtc(
    Map<String, dynamic> j,
    String key, {
    bool write = false,
  }) {
    final v = j[key];
    if (v == null) return null;
    var hasOffset = true;
    if (v is! String || !isValidIso(v, onOffset: (o) => hasOffset = o)) {
      _fail(key, 'not a valid timestamp', write);
    }
    final parsed = DateTime.tryParse(hasOffset ? v : '${v}Z');
    if (parsed == null) _fail(key, 'not a valid timestamp', write);
    return parsed.toUtc();
  }

  /// A JSON object response body.
  static Map<String, dynamic> map(
    Object? data,
    String what, {
    bool write = false,
  }) {
    if (data is Map<String, dynamic>) return data;
    _fail(what, 'expected an object', write);
  }

  /// A JSON array response body whose every element is an object; a malformed
  /// element fails the whole read instead of being skipped.
  static List<Map<String, dynamic>> mapList(Object? data, String what) {
    if (data is! List) _fail(what, 'expected a list', false);
    final out = <Map<String, dynamic>>[];
    for (var i = 0; i < data.length; i++) {
      final e = data[i];
      if (e is! Map<String, dynamic>) {
        _fail('$what[$i]', 'expected an object', false);
      }
      out.add(e);
    }
    return out;
  }
}
