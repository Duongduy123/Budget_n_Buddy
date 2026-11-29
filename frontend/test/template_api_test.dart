import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:budget_buddy/core/services/api_client.dart';
import 'package:budget_buddy/data/repos/api_template_repo.dart';
import 'package:budget_buddy/domain/entities/activity_template.dart';

void main() {
  group('ApiTemplateRepo HTTP Contract Tests', () {
    test('getTemplates parses templates from backend correctly', () async {
      final mockClient = MockHttpClient((req) async {
        expect(req.url.path, '/api/templates');
        expect(req.method, 'GET');
        return http.Response(
          jsonEncode([
            {
              'id': 1,
              'name': 'Ăn trưa',
              'categoryId': 1,
              'suggestedAmount': 45000,
              'description': 'Bữa trưa hàng ngày',
              'emoji': '🍜',
              'isCustom': false,
            },
            {
              'id': 2,
              'name': 'Gym',
              'categoryId': 5,
              'suggestedAmount': 500000,
              'description': 'Tập gym hàng tháng',
              'emoji': '💪',
              'isCustom': true,
            }
          ]),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final repo = ApiTemplateRepo(client: ApiClient(client: mockClient));
      final templates = await repo.getTemplates();

      expect(templates.length, 2);
      expect(templates[0].name, 'Ăn trưa');
      expect(templates[0].suggestedAmount, 45000);
      expect(templates[0].isCustom, isFalse);

      expect(templates[1].name, 'Gym');
      expect(templates[1].isCustom, isTrue);
    });

    test('addTemplate sends POST /api/templates', () async {
      final mockClient = MockHttpClient((req) async {
        expect(req.url.path, '/api/templates');
        expect(req.method, 'POST');
        final body = jsonDecode(req.body);
        expect(body['name'], 'Cà phê sáng');
        expect(body['suggestedAmount'], 35000);

        return http.Response(
          jsonEncode({
            'id': 10,
            'name': 'Cà phê sáng',
            'categoryId': 1,
            'suggestedAmount': 35000,
            'emoji': '☕',
            'isCustom': true,
          }),
          201,
          headers: {'content-type': 'application/json'},
        );
      });

      final repo = ApiTemplateRepo(client: ApiClient(client: mockClient));
      final added = await repo.addTemplate(
        const ActivityTemplate(
          name: 'Cà phê sáng',
          categoryId: 1,
          suggestedAmount: 35000,
          emoji: '☕',
        ),
      );

      expect(added.id, 10);
      expect(added.name, 'Cà phê sáng');
      expect(added.isCustom, isTrue);
    });

    test('updateTemplate sends PUT /api/templates/{id}', () async {
      final mockClient = MockHttpClient((req) async {
        expect(req.url.path, '/api/templates/10');
        expect(req.method, 'PUT');
        return http.Response(
          jsonEncode({
            'id': 10,
            'name': 'Cà phê sữa đá',
            'categoryId': 1,
            'suggestedAmount': 40000,
            'emoji': '☕',
            'isCustom': true,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final repo = ApiTemplateRepo(client: ApiClient(client: mockClient));
      final updated = await repo.updateTemplate(
        const ActivityTemplate(
          id: 10,
          name: 'Cà phê sữa đá',
          categoryId: 1,
          suggestedAmount: 40000,
          emoji: '☕',
        ),
      );

      expect(updated.name, 'Cà phê sữa đá');
      expect(updated.suggestedAmount, 40000);
    });

    test('deleteTemplate sends DELETE /api/templates/{id}', () async {
      bool deleted = false;
      final mockClient = MockHttpClient((req) async {
        expect(req.url.path, '/api/templates/10');
        expect(req.method, 'DELETE');
        deleted = true;
        return http.Response('', 204);
      });

      final repo = ApiTemplateRepo(client: ApiClient(client: mockClient));
      await repo.deleteTemplate(10);
      expect(deleted, isTrue);
    });
  });
}

class MockHttpClient extends http.BaseClient {
  final Future<http.Response> Function(http.Request request) _handler;
  MockHttpClient(this._handler);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request.url.path == '/api/auth/csrf') {
      return http.StreamedResponse(Stream.value(
        '{"token":"test-csrf","headerName":"X-XSRF-TOKEN"}'.codeUnits), 200,
        headers: {'content-type': 'application/json'});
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
