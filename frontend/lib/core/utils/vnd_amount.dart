/// VND values must stay exact on both Dart VM and JavaScript runtimes.
int readVnd(dynamic value) {
  if (value is! int || value < 0 || value > 9007199254740991) {
    throw const FormatException('Invalid VND integer');
  }
  return value;
}

int? tryParseVnd(String text) {
  final value = text.trim();
  if (!RegExp(r'^[0-9]+$').hasMatch(value)) return null;
  final amount = int.tryParse(value);
  if (amount == null || amount < 0 || amount > 9007199254740991) return null;
  return amount;
}

/// Budget shorthand is accepted only when it resolves to a whole VND amount.
int? tryParseBudget(String text) {
  final match = RegExp(r'^([0-9]+)(?:\.([0-9]+))?\s*(k|m|tr)?$')
      .firstMatch(text.trim().toLowerCase());
  if (match == null) return null;
  final fraction = match[2] ?? '';
  final scale = BigInt.from(10).pow(fraction.length);
  final units = match[3] == 'k' ? 1000 : (match[3] == null ? 1 : 1000000);
  final numerator = BigInt.parse('${match[1]}$fraction') * BigInt.from(units);
  if (numerator % scale != BigInt.zero) return null;
  final result = numerator ~/ scale;
  if (result > BigInt.from(9007199254740991)) return null;
  return result.toInt();
}
