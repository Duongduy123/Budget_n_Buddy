/// Exact whole-VND validation for manual financial input (FDI-002, FDI-028).
///
/// The ORIGINAL text is validated before any numeric conversion: plain ASCII
/// digits with optional surrounding whitespace only. Signs, decimals, exponent
/// notation, shorthand ("40k"), grouping punctuation and any other character are
/// rejected, never stripped. The value must not exceed [VndAmount.maxSafe] (the
/// largest integer a JavaScript Number represents exactly); the bound is checked
/// on the digit string, so no lossy conversion is used to establish validity.
enum VndAmountError { empty, notPlainDigits, tooLarge, zeroNotAllowed }

class VndAmountResult {
  /// The exact validated amount; null when invalid, or when an optional field
  /// was left empty ([isOmitted]).
  final int? value;
  final VndAmountError? error;

  const VndAmountResult._(this.value, this.error);
  const VndAmountResult.ok(int value) : this._(value, null);
  const VndAmountResult.omitted() : this._(null, null);
  const VndAmountResult.invalid(VndAmountError error) : this._(null, error);

  bool get isValid => error == null;

  /// Valid, but the optional field was empty (nothing to send).
  bool get isOmitted => isValid && value == null;

  /// Localized message for a form field; null when valid.
  String? get message {
    switch (error) {
      case null:
        return null;
      case VndAmountError.empty:
        return 'Vui lòng nhập số tiền.';
      case VndAmountError.notPlainDigits:
        return 'Chỉ nhập chữ số (không dấu, không dấu phẩy/chấm, không chữ).';
      case VndAmountError.tooLarge:
        return 'Số tiền vượt quá giới hạn cho phép (9007199254740991).';
      case VndAmountError.zeroNotAllowed:
        return 'Số tiền phải lớn hơn 0.';
    }
  }
}

class VndAmount {
  VndAmount._();

  /// Largest exactly representable client integer (2^53 - 1).
  static const int maxSafe = 9007199254740991;
  static const String _maxSafeDigits = '9007199254740991';
  static final RegExp _plainDigits = RegExp(r'^[0-9]+$');

  /// Validates [input]. [allowZero] is endpoint-specific (for example an
  /// opening balance); [required] false makes an empty field "omitted" instead
  /// of an error (nullable fields). Never converts an invalid input to a value.
  static VndAmountResult parse(
    String? input, {
    bool allowZero = false,
    bool required = true,
  }) {
    final text = (input ?? '').trim();
    if (text.isEmpty) {
      return required
          ? const VndAmountResult.invalid(VndAmountError.empty)
          : const VndAmountResult.omitted();
    }
    if (!_plainDigits.hasMatch(text)) {
      return const VndAmountResult.invalid(VndAmountError.notPlainDigits);
    }
    // Leading zeros are allowed; compare magnitude on the digit string.
    final digits = text.replaceFirst(RegExp(r'^0+(?=[0-9])'), '');
    if (digits.length > _maxSafeDigits.length ||
        (digits.length == _maxSafeDigits.length &&
            digits.compareTo(_maxSafeDigits) > 0)) {
      return const VndAmountResult.invalid(VndAmountError.tooLarge);
    }
    final value = int.parse(digits); // exact: at most 2^53 - 1
    if (value == 0 && !allowZero) {
      return const VndAmountResult.invalid(VndAmountError.zeroNotAllowed);
    }
    return VndAmountResult.ok(value);
  }

  /// Form-field validator: null when valid, otherwise the localized message.
  static String? validate(
    String? input, {
    bool allowZero = false,
    bool required = true,
  }) => parse(input, allowZero: allowZero, required: required).message;

  /// True when an already-typed integer is a permissible request amount.
  static bool isValidAmount(int value, {bool allowZero = false}) =>
      value >= (allowZero ? 0 : 1) && value <= maxSafe;

  /// Submission-boundary guard for code paths that receive an `int`: throws an
  /// [ArgumentError] (before any request) for an unsafe or disallowed amount.
  static int requireValid(
    int value, {
    required String name,
    bool allowZero = false,
  }) {
    if (!isValidAmount(value, allowZero: allowZero)) {
      throw ArgumentError.value(
        value,
        name,
        allowZero
            ? 'must be a whole VND amount in 0..$maxSafe'
            : 'must be a whole VND amount in 1..$maxSafe',
      );
    }
    return value;
  }
}
