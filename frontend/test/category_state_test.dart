import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:budget_buddy/core/services/api_client.dart';
import 'package:budget_buddy/domain/entities/category.dart';
import 'package:budget_buddy/domain/repos/category_repo.dart';
import 'package:budget_buddy/data/repos/mock_category_repo.dart';
import 'package:budget_buddy/features/categories/presentation/controllers/category_controller.dart';

class SwitchableMockRepo implements CategoryRepo {
  int delayMs = 0;
  List<Category> currentResult = [];

  @override
  Future<List<Category>> getCategories() async {
    final result = List<Category>.from(currentResult);
    if (delayMs > 0) {
      await Future.delayed(Duration(milliseconds: delayMs));
    }
    return result;
  }
}

void main() {
  group('Category Strict JSON Deserialization Tests', () {
    test('parses valid system category with null userId', () {
      final json = {
        'id': 1,
        'userId': null,
        'name': 'Ăn uống',
        'isActive': true,
      };

      final cat = Category.fromJson(json);
      expect(cat, isNotNull);
      expect(cat!.id, 1);
      expect(cat.userId, isNull);
      expect(cat.isSystem, isTrue);
      expect(cat.name, 'Ăn uống');
      expect(cat.isActive, isTrue);
    });

    test('parses valid user-owned custom category', () {
      final json = {
        'id': 105,
        'userId': 42,
        'name': 'Cà phê & Bánh',
        'isActive': true,
      };

      final cat = Category.fromJson(json);
      expect(cat, isNotNull);
      expect(cat!.id, 105);
      expect(cat.userId, 42);
      expect(cat.isSystem, isFalse);
      expect(cat.name, 'Cà phê & Bánh');
      expect(cat.isActive, isTrue);
    });

    test('strictly rejects String IDs', () {
      final json = {
        'id': '1',
        'userId': null,
        'name': 'Ăn uống',
        'isActive': true,
      };

      final cat = Category.fromJson(json);
      expect(cat, isNull, reason: 'String IDs must be rejected without fallback');
    });

    test('strictly rejects non-positive integer IDs (0 and negative)', () {
      expect(Category.fromJson({'id': 0, 'name': 'Test', 'isActive': true}), isNull);
      expect(Category.fromJson({'id': -1, 'name': 'Test', 'isActive': true}), isNull);
      expect(Category.fromJson({'id': -99, 'name': 'Test', 'isActive': true}), isNull);
    });

    test('strictly rejects empty or whitespace-only name', () {
      expect(Category.fromJson({'id': 1, 'name': '', 'isActive': true}), isNull);
      expect(Category.fromJson({'id': 1, 'name': '   ', 'isActive': true}), isNull);
    });

    test('strictly rejects invalid userId type', () {
      final json = {
        'id': 1,
        'userId': 'invalid_user_id',
        'name': 'Test',
        'isActive': true,
      };

      expect(Category.fromJson(json), isNull);
    });

    test('strictly rejects non-map inputs', () {
      expect(Category.fromJson(null), isNull);
      expect(Category.fromJson('not a map'), isNull);
      expect(Category.fromJson([1, 2, 3]), isNull);
    });

    test('Malformed isActive must be rejected', () {
      expect(
        Category.fromJson({
          'id': 21,
          'userId': null,
          'name': 'Ăn uống',
          'isActive': 'true',
        }),
        isNull,
      );
    });

    test('Missing isActive must be rejected', () {
      expect(
        Category.fromJson({
          'id': 21,
          'userId': null,
          'name': 'Ăn uống',
        }),
        isNull,
      );
    });
  });

  group('CategoryController Resolution & Fallback Elimination Tests', () {
    test('Null and invalid category IDs never resolve', () {
      final controller = CategoryController(
        MockCategoryRepo(),
      );

      expect(controller.resolve(null), isNull);
      expect(controller.resolve(-1), isNull);
      expect(controller.resolve(0), isNull);
    });

    test('Unloaded controller has no mock fallback', () {
      final controller = CategoryController(
        MockCategoryRepo(),
      );

      expect(controller.visibleCategories, isEmpty);
      expect(controller.findById(1), isNull);
    });

    test('resolves category from shared state when loaded', () async {
      final testCategories = [
        const Category(id: 1, name: 'Ăn uống', icon: Icons.restaurant, color: Colors.blue),
        const Category(id: 2, name: 'Di chuyển', icon: Icons.directions_car, color: Colors.green),
      ];
      final repo = MockCategoryRepo(seed: testCategories);
      final controller = CategoryController(repo);

      await controller.loadCategories(1);

      expect(controller.resolve(1)?.name, 'Ăn uống');
      expect(controller.resolve(2)?.name, 'Di chuyển');
      expect(controller.resolve(999), isNull);
    });
  });

  group('CategoryController Shared State & Lifecycle Tests', () {
    test('initial state is uninitialized', () {
      final repo = MockCategoryRepo();
      final controller = CategoryController(repo);

      expect(controller.categories, isEmpty);
      expect(controller.isLoading, isFalse);
      expect(controller.isLoaded, isFalse);
      expect(controller.currentUserId, isNull);
      expect(controller.visibleCategories, isEmpty);
    });

    test('loadCategories populates shared state for active user', () async {
      final testCategories = [
        const Category(id: 1, name: 'Ăn uống', icon: Icons.restaurant, color: Colors.blue),
        const Category(id: 2, name: 'Di chuyển', icon: Icons.directions_car, color: Colors.green),
        const Category(id: 50, userId: 10, name: 'Sưu tầm', icon: Icons.category, color: Colors.purple),
      ];
      final repo = MockCategoryRepo(seed: testCategories);
      final controller = CategoryController(repo);

      await controller.loadCategories(10);

      expect(controller.isLoading, isFalse);
      expect(controller.isLoaded, isTrue);
      expect(controller.currentUserId, 10);
      expect(controller.categories.length, 3);
      expect(controller.visibleCategories.length, 3);
      expect(controller.findById(50)?.name, 'Sưu tầm');
    });

    test('clearCategories immediately wipes state on logout', () async {
      final repo = MockCategoryRepo();
      final controller = CategoryController(repo);
      await controller.loadCategories(1);
      expect(controller.isLoaded, isTrue);

      controller.clearCategories();

      expect(controller.categories, isEmpty);
      expect(controller.currentUserId, isNull);
      expect(controller.isLoaded, isFalse);
      expect(controller.isLoading, isFalse);
    });

    test('account switch wipes previous user categories immediately', () async {
      final user1Cats = [
        const Category(id: 1, name: 'User 1 Cat', icon: Icons.star, color: Colors.amber),
      ];
      final user2Cats = [
        const Category(id: 2, name: 'User 2 Cat', icon: Icons.home, color: Colors.blue),
      ];

      final repo = MockCategoryRepo(seed: user1Cats);
      final controller = CategoryController(repo);

      await controller.loadCategories(1);
      expect(controller.currentUserId, 1);
      expect(controller.categories.first.name, 'User 1 Cat');

      // Switch repo seed for user 2
      repo.reset();
      for (final c in user2Cats) {
        repo.addCategory(c);
      }

      await controller.loadCategories(2);
      expect(controller.currentUserId, 2);
      expect(controller.categories.any((c) => c.name == 'User 1 Cat'), isFalse);
      expect(controller.categories.any((c) => c.name == 'User 2 Cat'), isTrue);
    });

    test('stale async responses are discarded when switching accounts rapidly', () async {
      final repo = SwitchableMockRepo();
      final controller = CategoryController(repo);

      // Start slow load for user 1 (100ms)
      repo.delayMs = 100;
      repo.currentResult = [
        const Category(id: 1, name: 'Stale User 1 Category', icon: Icons.timer, color: Colors.red),
      ];
      final future1 = controller.loadCategories(1);

      // Rapidly switch to user 2 with immediate response
      repo.delayMs = 0;
      repo.currentResult = [
        const Category(id: 2, name: 'Fresh User 2 Category', icon: Icons.flash_on, color: Colors.green),
      ];
      await controller.loadCategories(2);

      // Await initial slow request for user 1
      await future1;

      // Stale response must be discarded; user 2 state preserved
      expect(controller.currentUserId, 2);
      expect(controller.categories.length, 1);
      expect(controller.categories.first.name, 'Fresh User 2 Category');
    });
  });

  group('ApiClient Auth Token & Header Tests', () {
    test('ApiClient correctly stores and clears auth token', () {
      final client = ApiClient();
      expect(client.authToken, isNull);

      client.setAuthToken('jwt_test_token_123');
      expect(client.authToken, 'jwt_test_token_123');

      client.setAuthToken(null);
      expect(client.authToken, isNull);
    });
  });
}
