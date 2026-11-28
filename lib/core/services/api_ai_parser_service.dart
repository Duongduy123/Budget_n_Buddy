import '../constants/api_constants.dart';
import 'ai_parser_service.dart';
import 'api_client.dart';

/// Natural-language expense parser connected directly to Spring Boot Backend API.
/// Communicates with real backend endpoints.
class ApiAiParserService implements AiParserService {
  final ApiClient _client;

  ApiAiParserService({ApiClient? client}) : _client = client ?? ApiClient();

  @override
  Future<List<ParsedExpenseCandidate>> parseExpenses(String description) async {
    final data = await _client.post(
      ApiConstants.parseExpenses,
      body: {'text': description},
      timeout: const Duration(seconds: 60),
    );

    if (data is List) {
      return data.map((item) {
        final m = item as Map<String, dynamic>;
        final catId = (m['categoryId'] as num?)?.toInt();
        return ParsedExpenseCandidate(
          title: m['title']?.toString() ?? 'Chi tiêu',
          categoryId: catId,
          amount: (m['amount'] as num?)?.toInt() ?? 0,
          date: m['date'] != null
              ? DateTime.parse(m['date'].toString())
              : DateTime.now(),
          note: m['rawSnippet']?.toString(),
          isUncertain: catId == null,
          uncertaintyReason: catId == null ? 'Chưa xác định danh mục. Vui lòng chọn danh mục.' : null,
        );
      }).toList();
    }

    return [];
  }

  @override
  Future<List<ParsedExpenseCandidate>> parseExpenseImage({
    required String imageBase64,
    String? imageMimeType,
    String? hint,
  }) async {
    final body = <String, dynamic>{
      'imageBase64': imageBase64,
      'imageMimeType': imageMimeType ?? 'image/jpeg',
    };
    if (hint != null && hint.trim().isNotEmpty) {
      body['hint'] = hint.trim();
    }

    final data = await _client.post(
      ApiConstants.parseExpenseImage,
      body: body,
      timeout: const Duration(seconds: 60),
    );

    if (data is List) {
      return data.map((item) {
        final m = item as Map<String, dynamic>;
        final catId = (m['categoryId'] as num?)?.toInt();
        return ParsedExpenseCandidate(
          title: m['title']?.toString() ?? 'Khoản chi hóa đơn',
          categoryId: catId,
          amount: (m['amount'] as num?)?.toInt() ?? 0,
          date: m['date'] != null
              ? DateTime.parse(m['date'].toString())
              : DateTime.now(),
          note: m['rawSnippet']?.toString(),
          isUncertain: catId == null,
          uncertaintyReason: catId == null ? 'Chưa xác định danh mục. Vui lòng chọn danh mục.' : null,
        );
      }).toList();
    }

    return [];
  }
}
