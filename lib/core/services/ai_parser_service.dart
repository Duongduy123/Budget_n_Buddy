class ParsedExpenseCandidate {
  final String title;
  final int? categoryId;
  final int amount;
  final DateTime date;
  final String? note;
  final bool isUncertain;
  final String? uncertaintyReason;

  const ParsedExpenseCandidate({
    required this.title,
    this.categoryId,
    required this.amount,
    required this.date,
    this.note,
    this.isUncertain = false,
    this.uncertaintyReason,
  });

  ParsedExpenseCandidate copyWith({
    String? title,
    int? categoryId,
    int? amount,
    DateTime? date,
    String? note,
    bool? isUncertain,
    String? uncertaintyReason,
  }) {
    return ParsedExpenseCandidate(
      title: title ?? this.title,
      categoryId: categoryId ?? this.categoryId,
      amount: amount ?? this.amount,
      date: date ?? this.date,
      note: note ?? this.note,
      isUncertain: isUncertain ?? this.isUncertain,
      uncertaintyReason: uncertaintyReason ?? this.uncertaintyReason,
    );
  }
}

abstract class AiParserService {
  /// Returns a list of parsed expense candidates from a natural-language description.
  /// Returns empty list on failure, in which case the caller should fall back to manual entry.
  Future<List<ParsedExpenseCandidate>> parseExpenses(String description);

  /// Returns a list of parsed expense candidates from a receipt or transaction image.
  Future<List<ParsedExpenseCandidate>> parseExpenseImage({
    required String imageBase64,
    String? imageMimeType,
    String? hint,
  });
}
