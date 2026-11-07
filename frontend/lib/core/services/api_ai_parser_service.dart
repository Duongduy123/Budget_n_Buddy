import 'dart:developer' as dev;
import '../constants/api_constants.dart';
import 'ai_parser_service.dart';
import 'api_client.dart';

/// Natural-language expense parser connected to Spring Boot Backend API.
/// Falls back to local rule-based parsing if backend is unreachable.
class ApiAiParserService implements AiParserService {
  final ApiClient _client;
  final MockAiParserService _fallback;

  ApiAiParserService({ApiClient? client, MockAiParserService? fallback})
      : _client = client ?? ApiClient(),
        _fallback = fallback ?? MockAiParserService();

  @override
  Future<List<ParsedExpenseCandidate>> parseExpenses(String description) async {
    try {
      final data = await _client.post(
        ApiConstants.parseExpenses,
        body: {'text': description},
      );

      if (data is List && data.isNotEmpty) {
        return data.map((item) {
          final m = item as Map<String, dynamic>;
          return ParsedExpenseCandidate(
            title: m['title']?.toString() ?? 'Chi tiêu',
            categoryId: m['categoryId']?.toString() ?? 'cat_other',
            amount: (m['amount'] as num?)?.toInt() ?? 0,
            date: m['date'] != null
                ? DateTime.parse(m['date'].toString())
                : DateTime.now(),
            note: m['rawSnippet']?.toString(),
            isUncertain: m['categoryId'] == 'cat_other',
          );
        }).toList();
      }
    } catch (e) {
      dev.log('API parseExpenses failed, falling back to local parser: $e');
    }

    return _fallback.parseExpenses(description);
  }
}
