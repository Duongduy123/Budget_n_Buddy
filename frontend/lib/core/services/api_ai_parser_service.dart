import '../constants/api_constants.dart';
import '../utils/api_fields.dart';
import 'ai_parser_service.dart';
import 'api_client.dart';

/// Natural-language / receipt expense parser connected to the backend.
///
/// Responses are decoded with exact numeric tokens and every candidate is
/// validated: a malformed element makes the WHOLE reply an explicit
/// [ApiDataException] (nothing is skipped, zero-defaulted or dated "now"), so a
/// malformed row can never become a savable expense. A legitimately missing
/// category stays null (the user chooses one).
class ApiAiParserService implements AiParserService {
  final ApiClient _client;

  ApiAiParserService({ApiClient? client}) : _client = client ?? ApiClient();

  @override
  Future<List<ParsedExpenseCandidate>> parseExpenses(String description) async {
    final data = await _client.post(
      ApiConstants.parseExpenses,
      body: {'text': description},
      timeout: const Duration(seconds: 60),
      financial: true,
    );
    return candidatesFrom(data, fallbackTitle: 'Chi tiêu');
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
      financial: true,
    );
    return candidatesFrom(data, fallbackTitle: 'Khoản chi hóa đơn');
  }

  /// Strict candidate list (exposed for tests).
  static List<ParsedExpenseCandidate> candidatesFrom(
    Object? data, {
    required String fallbackTitle,
  }) {
    if (data is! List) {
      throw const ApiDataException('parser response: expected a list');
    }
    final out = <ParsedExpenseCandidate>[];
    for (var i = 0; i < data.length; i++) {
      final m = data[i];
      if (m is! Map<String, dynamic>) {
        throw ApiDataException('candidate[$i]: expected an object');
      }
      final amount = ApiFields.money(m, 'amount');
      if (amount <= 0) {
        throw ApiDataException('candidate[$i].amount: must be positive');
      }
      final categoryId = ApiFields.optionalId(m, 'categoryId');
      final title = m['title'];
      out.add(
        ParsedExpenseCandidate(
          title: title is String && title.trim().isNotEmpty
              ? title
              : fallbackTitle,
          categoryId: categoryId,
          amount: amount,
          date: ApiFields.localDateTime(m, 'date'),
          note: m['rawSnippet']?.toString(),
          isUncertain: categoryId == null,
          uncertaintyReason: categoryId == null
              ? 'Chưa xác định danh mục. Vui lòng chọn danh mục.'
              : null,
        ),
      );
    }
    return out;
  }
}
