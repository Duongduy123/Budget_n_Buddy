import 'dart:convert';

import 'package:budget_buddy/core/services/api_client.dart';
import 'package:budget_buddy/data/repos/api_category_repo.dart';
import 'package:budget_buddy/data/repos/mock_auth_repo.dart';
import 'package:budget_buddy/domain/entities/user.dart';
import 'package:budget_buddy/features/auth/presentation/controllers/auth_controller.dart';
import 'package:budget_buddy/features/categories/presentation/controllers/category_controller.dart';
import 'package:budget_buddy/features/categories/presentation/pages/categories_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

class _SignedInUser extends AuthController {
  _SignedInUser() : super(MockAuthRepo());
  User? _identity = User(id: 42, name: 'Account A', email: 'a@test.invalid', createdAt: DateTime(2026));
  @override
  User? get user => _identity;

  void signOut() { _identity = null; notifyListeners(); }
}

void main() {
  testWidgets('creates real ID category, protects system defaults and preserves referenced deletion failure', (tester) async {
    final rows = <Map<String, dynamic>>[
      {'id': 77, 'name': 'System food', 'userId': null, 'isActive': true},
      {'id': 105, 'name': 'Personal travel', 'userId': 42, 'isActive': true},
    ];
    Map<String, dynamic>? submitted;
    final client = ApiClient(client: MockClient((request) async {
      if (request.method == 'GET') return http.Response(jsonEncode(rows), 200);
      if (request.method == 'POST') {
        submitted = jsonDecode(request.body) as Map<String, dynamic>;
        rows.add({...submitted!, 'id': 809, 'userId': 42});
        return http.Response(jsonEncode(rows.last), 201);
      }
      return http.Response('{"message":"Category is referenced"}', 409);
    }))..setAuthToken('widget-test-session');
    final categories = CategoryController(ApiCategoryRepo(client: client));
    final auth = _SignedInUser();
    await categories.loadCategories(42);
    await tester.pumpWidget(MultiProvider(providers: [
      Provider<ApiClient>.value(value: client),
      ChangeNotifierProvider<AuthController>.value(value: auth),
      ChangeNotifierProvider<CategoryController>.value(value: categories),
    ], child: const MaterialApp(home: CategoriesPage())));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Sửa danh mục'), findsOneWidget);
    expect(find.byTooltip('Xóa danh mục'), findsOneWidget);
    await tester.tap(find.text('Thêm danh mục'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lưu'));
    await tester.pump();
    expect(find.text('Nhập tên danh mục'), findsOneWidget);
    expect(submitted, isNull);
    await tester.enterText(find.byType(TextField), 'New category');
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(submitted, {'name': 'New category', 'isActive': true});
    expect(find.byKey(const ValueKey('category-809')), findsOneWidget);
    final oldRow = find.byKey(const ValueKey('category-105'));
    await tester.tap(find.descendant(of: oldRow, matching: find.byTooltip('Xóa danh mục')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xóa'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Chưa xóa được danh mục'), findsOneWidget);
    expect(find.text('Personal travel'), findsOneWidget);
    auth.signOut();
    await tester.pumpAndSettle();
    expect(find.text('Personal travel'), findsNothing);
    expect(find.text('New category'), findsNothing);
  });
}
