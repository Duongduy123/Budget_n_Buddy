import '../utils/vnd_amount.dart';
import '../constants/api_constants.dart';
import 'ai_parser_service.dart';
import 'api_client.dart';

class ExpenseImageParseException implements Exception {
  final String code;
  final String message;
  final bool retryable;
  ExpenseImageParseException(this.code, this.message, this.retryable);
  @override
  String toString() => message;
}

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
          amount: (m['amount'] == null ? null : readVnd(m['amount'])) ?? 0,
          date: m['date'] != null
              ? DateTime.parse(m['date'].toString())
              : DateTime.now(),
          note: m['rawSnippet']?.toString(),
          isUncertain: catId == null,
          uncertaintyReason: catId == null
              ? 'Chưa xác định danh mục. Vui lòng chọn danh mục.'
              : null,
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

    dynamic data;
    try {
      data = await _client.post(
        ApiConstants.parseExpenseImage,
        body: body,
        timeout: const Duration(seconds: 100),
      );
    } on ApiException catch (e) {
      final message = switch (e.code) {
        'AI_BLOCKED' =>
          'AI không thể xử lý ảnh này. Hãy chọn ảnh khác hoặc nhập tay.',
        'NO_EXPENSE' => 'Không tìm thấy khoản chi có thể đọc được trong ảnh. Hãy chọn ảnh khác hoặc nhập tay.',
        'AI_TIMEOUT' =>
          'AI xử lý quá thời gian chờ. Vui lòng thử lại hoặc nhập tay.',
        'AI_UNAVAILABLE' =>
          'Dịch vụ AI tạm thời không khả dụng. Vui lòng thử lại hoặc nhập tay.',
        'INVALID_MODEL_OUTPUT' =>
          'AI trả kết quả không hợp lệ. Vui lòng thử lại hoặc nhập tay.',
        'IMAGE_TOO_LARGE' => 'Ảnh vượt giới hạn xử lý. Hãy tối ưu dung lượng, cắt ảnh hoặc chọn ảnh khác.',
        'INVALID_IMAGE' =>
          'Ảnh không hợp lệ. Vui lòng chọn ảnh JPEG hoặc PNG khác.',
        _ => 'Không thể phân tích ảnh. Vui lòng thử lại hoặc nhập tay.',
      };
      throw ExpenseImageParseException(
        e.code ?? 'IMAGE_PARSE_FAILED',
        message,
        e.retryable ?? false,
      );
    }

    if (data is List) {
      return data.map((item) {
        final m = item as Map<String, dynamic>;
        final catId = (m['categoryId'] as num?)?.toInt();
        return ParsedExpenseCandidate(
          title: m['title']?.toString() ?? 'Khoản chi hóa đơn',
          categoryId: catId,
          amount: (m['amount'] == null ? null : readVnd(m['amount'])) ?? 0,
          date: m['date'] != null
              ? DateTime.parse(m['date'].toString())
              : DateTime.now(),
          note: m['rawSnippet']?.toString(),
          isUncertain: catId == null,
          uncertaintyReason: catId == null
              ? 'Chưa xác định danh mục. Vui lòng chọn danh mục.'
              : null,
        );
      }).toList();
    }

    return [];
  }
}
