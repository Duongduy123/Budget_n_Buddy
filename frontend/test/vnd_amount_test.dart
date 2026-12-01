// FDI-BATCH-02 / T02: exact whole-VND validation of the ORIGINAL input text.
import 'package:budget_buddy/core/utils/vnd_amount.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const max = '9007199254740991';

  group('accepted input', () {
    test('plain digits, with surrounding whitespace and leading zeros', () {
      expect(VndAmount.parse('40000').value, 40000);
      expect(VndAmount.parse('  40000  ').value, 40000);
      expect(VndAmount.parse('\t40000\n').value, 40000);
      expect(VndAmount.parse('0000123').value, 123);
      expect(VndAmount.parse('1').value, 1);
    });

    test('the safe maximum is accepted exactly', () {
      final r = VndAmount.parse(max);
      expect(r.isValid, isTrue);
      expect(r.value, 9007199254740991);
      expect(VndAmount.parse('0$max').value, 9007199254740991);
      expect(VndAmount.parse(' $max ').value, 9007199254740991);
    });
  });

  group('rejected input is never turned into another amount', () {
    const bad = <String>[
      '-1',
      '+1',
      '1.5',
      '40000.9',
      '40000.0',
      '1e3',
      '1E3',
      '40k',
      '40K',
      '2tr',
      '1,000', '1.000', '1 000', '1_000', 'abc', '12abc', 'abc12', '0x10',
      '٣٤', '１２', // non-ASCII digits
      '--5', '5-', '٫5',
    ];
    for (final input in bad) {
      test('"$input"', () {
        final r = VndAmount.parse(input, allowZero: true);
        expect(r.isValid, isFalse);
        expect(r.value, isNull);
        expect(r.error, VndAmountError.notPlainDigits);
        expect(r.message, isNotNull);
      });
    }

    test('empty / whitespace-only / null are missing, not zero', () {
      for (final input in ['', '   ', null]) {
        final r = VndAmount.parse(input, allowZero: true);
        expect(r.isValid, isFalse, reason: 'input=$input');
        expect(r.value, isNull);
        expect(r.error, VndAmountError.empty);
      }
    });
  });

  group('safe-integer boundary is checked before any numeric conversion', () {
    test('max + 1 and max + 2 are rejected', () {
      for (final input in ['9007199254740992', '9007199254740993']) {
        final r = VndAmount.parse(input);
        expect(r.error, VndAmountError.tooLarge, reason: input);
        expect(r.value, isNull);
      }
    });

    test(
      'far larger values, including 64-bit and huge strings, are rejected',
      () {
        for (final input in [
          '9223372036854775807', // Java Long.MAX
          '9223372036854775808',
          '99999999999999999999999999999999999999',
          '10000000000000000',
          '0009007199254740992',
        ]) {
          expect(
            VndAmount.parse(input).error,
            VndAmountError.tooLarge,
            reason: input,
          );
        }
      },
    );

    test('a 16-digit value just below the maximum is exact', () {
      expect(VndAmount.parse('9007199254740990').value, 9007199254740990);
    });
  });

  group('endpoint-specific zero and nullable rules', () {
    test('zero only where the endpoint documents it', () {
      expect(VndAmount.parse('0').error, VndAmountError.zeroNotAllowed);
      expect(VndAmount.parse('000').error, VndAmountError.zeroNotAllowed);
      expect(VndAmount.parse('0', allowZero: true).value, 0);
      expect(VndAmount.parse('00', allowZero: true).value, 0);
    });

    test(
      'optional fields: empty is omitted, but bad text is still an error',
      () {
        final omitted = VndAmount.parse('  ', required: false);
        expect(omitted.isValid, isTrue);
        expect(omitted.isOmitted, isTrue);
        expect(omitted.value, isNull);
        expect(VndAmount.parse('4x', required: false).isValid, isFalse);
        expect(
          VndAmount.parse('0', required: false).error,
          VndAmountError.zeroNotAllowed,
        );
        expect(VndAmount.parse('50000', required: false).value, 50000);
      },
    );

    test('form validator returns null only for valid input', () {
      expect(VndAmount.validate('100'), isNull);
      expect(VndAmount.validate('0'), isNotNull);
      expect(VndAmount.validate('0', allowZero: true), isNull);
      expect(VndAmount.validate('1.5'), isNotNull);
      expect(VndAmount.validate('', required: false), isNull);
    });
  });

  group('int submission-boundary guard', () {
    test('rejects out of range and disallowed zero', () {
      expect(() => VndAmount.requireValid(0, name: 'a'), throwsArgumentError);
      expect(
        () => VndAmount.requireValid(-1, name: 'a', allowZero: true),
        throwsArgumentError,
      );
      expect(
        () => VndAmount.requireValid(VndAmount.maxSafe + 1, name: 'a'),
        throwsArgumentError,
      );
      expect(
        VndAmount.requireValid(VndAmount.maxSafe, name: 'a'),
        VndAmount.maxSafe,
      );
      expect(VndAmount.requireValid(0, name: 'a', allowZero: true), 0);
      expect(VndAmount.requireValid(1, name: 'a'), 1);
    });
  });
}
