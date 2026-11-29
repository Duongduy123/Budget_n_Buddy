import 'package:flutter_test/flutter_test.dart';
import 'package:budget_buddy/core/utils/vnd_amount.dart';

void main() {
  test('VND parsing never truncates or strips punctuation and signs', () {
    for (final value in [
      40000.9,
      40000.0,
      '40000',
      -1,
      9007199254740992,
      null,
    ]) {
      expect(() => readVnd(value), throwsFormatException);
    }
    for (final text in [
      '40000.9',
      '-40000',
      '40,000',
      '40.000',
      'abc40000',
      '9007199254740992',
    ]) {
      expect(tryParseVnd(text), isNull);
    }
    expect(readVnd(40000), 40000);
    expect(tryParseVnd(' 40000 '), 40000);
    expect(tryParseBudget('40.5k'), 40500);
    expect(tryParseBudget('40.0009k'), isNull);
    expect(tryParseBudget('40000.9'), isNull);
  });
}
