/// A JSON number whose token cannot be represented exactly as a Dart/JavaScript
/// integer without changing it: a decimal or exponent token whose value is
/// integral or non-finite (`40000.0`, `1e3`, `9007199254740990.5`), or an
/// integer token beyond the exact range (|n| > 9007199254740991).
///
/// A normal JSON decoder normalizes these into valid-looking integers (always on
/// Flutter Web, where every number is a JavaScript double). [ExactJson] keeps
/// them as this marker, so exact-integer readers (`ApiFields.id/money`) reject
/// them instead of accepting a rewritten value.
class InexactJsonNumber {
  final String raw;
  const InexactJsonNumber(this.raw);

  @override
  String toString() => raw;
}

/// Minimal strict JSON decoder used only at opted-in financial response
/// boundaries. It parses real JSON tokens (no regex substitution over the
/// body), returns the same shapes as `jsonDecode` (`Map<String, dynamic>`,
/// `List<dynamic>`, `String`, `int`, `double`, `bool`, `null`), and differs in
/// exactly one way: numbers that a decoder would normalize become
/// [InexactJsonNumber].
class ExactJson {
  ExactJson._();

  static const int _maxDepth = 256;

  /// Decodes [source]. Throws [FormatException] for anything that is not valid
  /// JSON (trailing data, bad escapes, control characters, bad numbers...).
  static Object? decode(String source) {
    final p = _Parser(source);
    p.skipWs();
    final value = p.value(0);
    p.skipWs();
    if (!p.atEnd) p.fail('unexpected trailing data');
    return value;
  }
}

class _Parser {
  final String s;
  int i = 0;
  _Parser(this.s);

  bool get atEnd => i >= s.length;

  Never fail(String why) => throw FormatException('Invalid JSON: $why', s, i);

  void skipWs() {
    while (i < s.length) {
      final c = s.codeUnitAt(i);
      if (c == 0x20 || c == 0x09 || c == 0x0A || c == 0x0D) {
        i++;
      } else {
        break;
      }
    }
  }

  Object? value(int depth) {
    if (depth > ExactJson._maxDepth) fail('nesting too deep');
    if (atEnd) fail('unexpected end');
    final c = s.codeUnitAt(i);
    switch (c) {
      case 0x7B: // {
        return object(depth);
      case 0x5B: // [
        return array(depth);
      case 0x22: // "
        return string();
      case 0x74:
        return literal('true', true);
      case 0x66:
        return literal('false', false);
      case 0x6E:
        return literal('null', null);
      default:
        if (c == 0x2D || (c >= 0x30 && c <= 0x39)) return number();
        fail('unexpected character');
    }
  }

  Object? literal(String word, Object? result) {
    if (!s.startsWith(word, i)) fail('bad literal');
    i += word.length;
    return result;
  }

  Map<String, dynamic> object(int depth) {
    final map = <String, dynamic>{};
    i++; // {
    skipWs();
    if (!atEnd && s.codeUnitAt(i) == 0x7D) {
      i++;
      return map;
    }
    while (true) {
      skipWs();
      if (atEnd || s.codeUnitAt(i) != 0x22) fail('object key must be a string');
      final key = string();
      skipWs();
      if (atEnd || s.codeUnitAt(i) != 0x3A) fail('expected ":"');
      i++;
      skipWs();
      map[key] = value(depth + 1);
      skipWs();
      if (atEnd) fail('unterminated object');
      final c = s.codeUnitAt(i++);
      if (c == 0x7D) return map;
      if (c != 0x2C) fail('expected "," or "}"');
    }
  }

  List<dynamic> array(int depth) {
    final list = <dynamic>[];
    i++; // [
    skipWs();
    if (!atEnd && s.codeUnitAt(i) == 0x5D) {
      i++;
      return list;
    }
    while (true) {
      skipWs();
      list.add(value(depth + 1));
      skipWs();
      if (atEnd) fail('unterminated array');
      final c = s.codeUnitAt(i++);
      if (c == 0x5D) return list;
      if (c != 0x2C) fail('expected "," or "]"');
    }
  }

  String string() {
    i++; // opening quote
    final buf = StringBuffer();
    while (true) {
      if (atEnd) fail('unterminated string');
      final c = s.codeUnitAt(i++);
      if (c == 0x22) return buf.toString();
      if (c < 0x20) fail('control character in string');
      if (c != 0x5C) {
        buf.writeCharCode(c);
        continue;
      }
      if (atEnd) fail('unterminated escape');
      final e = s.codeUnitAt(i++);
      switch (e) {
        case 0x22:
          buf.write('"');
        case 0x5C:
          buf.write('\\');
        case 0x2F:
          buf.write('/');
        case 0x62:
          buf.write('\b');
        case 0x66:
          buf.write('\f');
        case 0x6E:
          buf.write('\n');
        case 0x72:
          buf.write('\r');
        case 0x74:
          buf.write('\t');
        case 0x75:
          if (i + 4 > s.length) fail('bad unicode escape');
          final hex = s.substring(i, i + 4);
          final code = int.tryParse(hex, radix: 16);
          if (code == null || !RegExp(r'^[0-9a-fA-F]{4}$').hasMatch(hex)) {
            fail('bad unicode escape');
          }
          buf.writeCharCode(code);
          i += 4;
        default:
          fail('bad escape');
      }
    }
  }

  bool _digit(int c) => c >= 0x30 && c <= 0x39;

  Object number() {
    final start = i;
    if (s.codeUnitAt(i) == 0x2D) i++;
    if (atEnd) fail('bad number');
    if (s.codeUnitAt(i) == 0x30) {
      i++;
    } else if (_digit(s.codeUnitAt(i))) {
      while (!atEnd && _digit(s.codeUnitAt(i))) {
        i++;
      }
    } else {
      fail('bad number');
    }
    var decimalSyntax = false;
    if (!atEnd && s.codeUnitAt(i) == 0x2E) {
      decimalSyntax = true;
      i++;
      if (atEnd || !_digit(s.codeUnitAt(i))) fail('bad fraction');
      while (!atEnd && _digit(s.codeUnitAt(i))) {
        i++;
      }
    }
    if (!atEnd && (s.codeUnitAt(i) == 0x65 || s.codeUnitAt(i) == 0x45)) {
      decimalSyntax = true;
      i++;
      if (!atEnd && (s.codeUnitAt(i) == 0x2B || s.codeUnitAt(i) == 0x2D)) i++;
      if (atEnd || !_digit(s.codeUnitAt(i))) fail('bad exponent');
      while (!atEnd && _digit(s.codeUnitAt(i))) {
        i++;
      }
    }
    final raw = s.substring(start, i);
    if (decimalSyntax) {
      final d = double.parse(raw);
      // A genuinely fractional value stays an ordinary double (non-money
      // fields); anything a decoder would turn into an integer is kept inexact.
      if (d.isFinite && d != d.truncateToDouble()) return d;
      return InexactJsonNumber(raw);
    }
    // Integer syntax: exact only up to 2^53 - 1 in magnitude.
    final digits = raw.startsWith('-') ? raw.substring(1) : raw;
    const max = '9007199254740991';
    if (digits.length > max.length ||
        (digits.length == max.length && digits.compareTo(max) > 0)) {
      return InexactJsonNumber(raw);
    }
    return int.parse(raw);
  }
}
