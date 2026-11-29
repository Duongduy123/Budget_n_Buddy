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

/// Mock implementation - does NOT call any real AI provider.
/// Demonstrates the parsing flow with simple pattern matching.
class MockAiParserService implements AiParserService {
  @override
  Future<List<ParsedExpenseCandidate>> parseExpenseImage({
    required String imageBase64,
    String? imageMimeType,
    String? hint,
  }) async {
    await Future.delayed(const Duration(milliseconds: 600));
    final now = DateTime.now();
    return [
      ParsedExpenseCandidate(
        title: (hint != null && hint.trim().isNotEmpty)
            ? hint.trim()
            : 'Hóa đơn thanh toán',
        categoryId: 1, // Food & Dining default
        amount: 150000,
        date: DateTime(now.year, now.month, now.day),
        note: 'Trích xuất từ ảnh hóa đơn (Mô phỏng)',
        isUncertain: false,
      ),
    ];
  }

  @override
  Future<List<ParsedExpenseCandidate>> parseExpenses(String description) async {
    // Simulate processing delay
    await Future.delayed(const Duration(seconds: 1));

    final results = <ParsedExpenseCandidate>[];
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    // Normalize input
    final normalized = description.toLowerCase();

    // Simple pattern-matching for Vietnamese expense descriptions
    // Pattern: look for amounts in đồng/k/nghìn patterns

    // Grab / taxi / xe ôm (Category 2: Transportation)
    final grabMatch = RegExp(r'grab[^\d]*(\d[\d.,]*)').firstMatch(normalized);
    if (grabMatch != null) {
      final amount = _parseAmount(grabMatch.group(1) ?? '0');
      if (amount > 0) {
        results.add(
          ParsedExpenseCandidate(
            title: 'Grab',
            categoryId: 2,
            amount: amount,
            date: today,
            note: 'Di chuyển bằng Grab',
          ),
        );
      }
    }

    // Ăn trưa / ăn sáng / ăn tối / ăn uống (Category 1: Food & Beverage)
    final mealPatterns = [
      RegExp(r'ăn trưa[^\d]*(\d[\d.,]*)'),
      RegExp(r'ăn sáng[^\d]*(\d[\d.,]*)'),
      RegExp(r'ăn tối[^\d]*(\d[\d.,]*)'),
      RegExp(r'ăn uống[^\d]*(\d[\d.,]*)'),
      RegExp(r'cơm[^\d]*(\d[\d.,]*)'),
      RegExp(r'phở[^\d]*(\d[\d.,]*)'),
      RegExp(r'bún[^\d]*(\d[\d.,]*)'),
    ];

    for (final pattern in mealPatterns) {
      final match = pattern.firstMatch(normalized);
      if (match != null) {
        final amount = _parseAmount(match.group(1) ?? '0');
        final matchStr = match.group(0) ?? '';
        String title = 'Ăn uống';
        if (matchStr.contains('trưa')) {
          title = 'Ăn trưa';
        } else if (matchStr.contains('sáng')) {
          title = 'Ăn sáng';
        } else if (matchStr.contains('tối')) {
          title = 'Ăn tối';
        } else if (matchStr.contains('phở')) {
          title = 'Phở';
        } else if (matchStr.contains('bún')) {
          title = 'Bún';
        } else if (matchStr.contains('cơm')) {
          title = 'Cơm';
        }

        if (amount > 0) {
          results.add(
            ParsedExpenseCandidate(
              title: title,
              categoryId: 1,
              amount: amount,
              date: today,
            ),
          );
        }
      }
    }

    // Cà phê / cafe / coffee (Category 1: Food & Beverage)
    final coffeeMatch = RegExp(r'(?:cà phê|cafe|coffee)[^\d]*(\d[\d.,]*)')
        .firstMatch(normalized);
    if (coffeeMatch != null) {
      final amount = _parseAmount(coffeeMatch.group(1) ?? '0');
      if (amount > 0) {
        results.add(
          ParsedExpenseCandidate(
            title: 'Cà phê',
            categoryId: 1,
            amount: amount,
            date: today,
          ),
        );
      }
    }

    // Siêu thị / mua sắm / shopping (Category 3: Shopping)
    final shoppingMatch = RegExp(
      r'(?:siêu thị|mua sắm|shopping)[^\d]*(\d[\d.,]*)',
    ).firstMatch(normalized);
    if (shoppingMatch != null) {
      final amount = _parseAmount(shoppingMatch.group(1) ?? '0');
      if (amount > 0) {
        results.add(
          ParsedExpenseCandidate(
            title: 'Mua sắm',
            categoryId: 3,
            amount: amount,
            date: today,
          ),
        );
      }
    }

    // Điện / nước / internet / utilities (Category 5: Bills & Utilities)
    final utilityMatch = RegExp(
      r'(?:tiền điện|tiền nước|internet|điện thoại)[^\d]*(\d[\d.,]*)',
    ).firstMatch(normalized);
    if (utilityMatch != null) {
      final amount = _parseAmount(utilityMatch.group(1) ?? '0');
      final matchStr = utilityMatch.group(0) ?? '';
      String title = 'Tiện ích';
      if (matchStr.contains('điện')) {
        title = 'Tiền điện';
      } else if (matchStr.contains('nước')) {
        title = 'Tiền nước';
      } else if (matchStr.contains('internet')) {
        title = 'Internet';
      } else if (matchStr.contains('điện thoại')) {
        title = 'Điện thoại';
      }

      if (amount > 0) {
        results.add(
          ParsedExpenseCandidate(
            title: title,
            categoryId: 5,
            amount: amount,
            date: today,
          ),
        );
      }
    }

    // Generic fallback: find any amount with context (Category 8: Other)
    if (results.isEmpty) {
      // Try to find a single amount and create uncertain candidate
      final amountMatch = RegExp(r'(\d[\d.,]*)\s*(?:đồng|nghìn|k|triệu)')
          .firstMatch(normalized);
      if (amountMatch != null) {
        final amount = _parseAmount(amountMatch.group(1) ?? '0');
        if (amount > 0) {
          results.add(
            ParsedExpenseCandidate(
              title: 'Chi tiêu',
              categoryId: null,
              amount: amount,
              date: today,
              isUncertain: true,
              uncertaintyReason: 'Không thể xác định danh mục và tên giao dịch',
            ),
          );
        }
      }
    }

    return results;
  }

  int _parseAmount(String raw) {
    // Remove dots used as thousands separators
    var cleaned = raw.trim();
    if (RegExp(r'^[0-9]{1,3}([.,][0-9]{3})+$').hasMatch(cleaned)) {
      cleaned = cleaned.replaceAll('.', '').replaceAll(',', '');
    } else if (!RegExp(r'^[0-9]+$').hasMatch(cleaned)) {
      return 0;
    }
    final value = int.tryParse(cleaned) ?? 0;
    // If the value looks like "45" (for 45k), handle context multipliers elsewhere
    // Basic: if <= 999, assume "nghìn" (thousands)
    // We look at the surrounding context more carefully in production
    return value;
  }
}
