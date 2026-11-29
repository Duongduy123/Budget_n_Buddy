import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:budget_buddy/core/services/ai_parser_service.dart';
import 'package:budget_buddy/core/services/api_ai_parser_service.dart';
import 'package:budget_buddy/core/services/api_client.dart';

void main() {
  group('MockAiParserService Image Parsing Tests', () {
    test('parseExpenseImage returns simulated receipt candidate', () async {
      final mockService = MockAiParserService();
      final results = await mockService.parseExpenseImage(
        imageBase64: 'fakeBase64==',
        hint: 'Hóa đơn Highlands Coffee',
      );

      expect(results, isNotEmpty);
      expect(results.first.title, 'Hóa đơn Highlands Coffee');
      expect(results.first.amount, 150000);
      expect(results.first.categoryId, 1);
    });
  });

  group('ApiAiParserService Image Parsing HTTP Contract Tests', () {
    for (final code in [
      'NO_EXPENSE',
      'AI_UNAVAILABLE',
      'INVALID_MODEL_OUTPUT',
      'IMAGE_TOO_LARGE',
    ]) {
      test('image failure $code stays explicit to the caller', () async {
        final service = ApiAiParserService(
          client: ApiClient(
            client: MockHttpClient(
              (req) async => http.Response(
                jsonEncode({
                  'code': code,
                  'message': 'safe message',
                  'retryable': code == 'AI_UNAVAILABLE',
                }),
                code == 'NO_EXPENSE'
                    ? 422
                    : code == 'IMAGE_TOO_LARGE'
                    ? 413
                    : 503,
              ),
            ),
          ),
        );
        await expectLater(
          service.parseExpenseImage(imageBase64: 'sample'),
          throwsA(
            isA<ExpenseImageParseException>()
                .having((e) => e.code, 'code', code)
                .having((e) => e.message.isNotEmpty, 'explicit message', true),
          ),
        );
      });
    }
    test('parseExpenseImage sends correct payload to /api/expenses/parse-image and parses candidates', () async {
      bool called = false;
      final mockClient = MockHttpClient((req) async {
        if (req.url.path == '/api/expenses/parse-image') {
          called = true;
          expect(req.method, 'POST');
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          expect(body['imageBase64'], 'fakeBase64String');
          expect(body['imageMimeType'], 'image/png');
          expect(body['hint'], 'Ăn tối nhà hàng');

          return http.Response(
            jsonEncode([
              {
                'title': 'Lẩu hải sản',
                'amount': 350000,
                'categoryId': 1,
                'date': '2026-11-23T19:30:00',
                'rawSnippet': 'Lẩu hải sản 350k',
              },
              {
                'title': 'Trà đào',
                'amount': 45000,
                'categoryId': 1,
                'date': '2026-11-23T19:30:00',
                'rawSnippet': 'Trà đào 45k',
              },
            ]),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not Found', 404);
      });

      final service = ApiAiParserService(client: ApiClient(client: mockClient));
      final candidates = await service.parseExpenseImage(
        imageBase64: 'fakeBase64String',
        imageMimeType: 'image/png',
        hint: 'Ăn tối nhà hàng',
      );

      expect(called, isTrue);
      expect(candidates.length, 2);
      expect(candidates[0].title, 'Lẩu hải sản');
      expect(candidates[0].amount, 350000);
      expect(candidates[0].categoryId, 1);
      expect(candidates[0].isUncertain, isFalse);

      expect(candidates[1].title, 'Trà đào');
      expect(candidates[1].amount, 45000);
      expect(candidates[1].categoryId, 1);
    });

    test(
      'parseExpenseImage handles uncategorized items with isUncertain true',
      () async {
        final mockClient = MockHttpClient((req) async {
          return http.Response(
            jsonEncode([
              {
                'title': 'Mặt hàng đặc biệt',
                'amount': 80000,
                'categoryId': null,
                'date': '2026-11-23T12:00:00',
                'rawSnippet': 'Mặt hàng đặc biệt 80k',
              },
            ]),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final service = ApiAiParserService(
          client: ApiClient(client: mockClient),
        );
        final candidates = await service.parseExpenseImage(
          imageBase64: 'someBase64',
        );

        expect(candidates.length, 1);
        expect(candidates[0].title, 'Mặt hàng đặc biệt');
        expect(candidates[0].categoryId, isNull);
        expect(candidates[0].isUncertain, isTrue);
        expect(
          candidates[0].uncertaintyReason,
          contains('Chưa xác định danh mục'),
        );
      },
    );
  });
}

class MockHttpClient extends http.BaseClient {
  final Future<http.Response> Function(http.Request request) _handler;
  MockHttpClient(this._handler);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request.url.path == '/api/auth/csrf') {
      return http.StreamedResponse(
        Stream.value(
          '{"token":"test-csrf","headerName":"X-XSRF-TOKEN"}'.codeUnits,
        ),
        200,
        headers: {'content-type': 'application/json'},
      );
    }
    final httpRequest = request as http.Request;
    final response = await _handler(httpRequest);
    return http.StreamedResponse(
      Stream.value(response.bodyBytes),
      response.statusCode,
      headers: response.headers,
    );
  }
}
