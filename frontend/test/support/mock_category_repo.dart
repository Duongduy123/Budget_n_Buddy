import 'package:budget_buddy/domain/entities/category.dart';
import 'package:budget_buddy/domain/repos/category_repo.dart';

class MockCategoryRepo implements CategoryRepo {
  List<Category> _categories = List.from(Category.defaultCategories);

  MockCategoryRepo({List<Category>? seed}) {
    if (seed != null) {
      _categories = List.from(seed);
    }
  }

  @override
  Future<List<Category>> getCategories() async {
    await Future.delayed(const Duration(milliseconds: 10));
    return List.from(_categories);
  }

  void addCategory(Category category) {
    _categories.add(category);
  }

  void reset() {
    _categories = List.from(Category.defaultCategories);
  }
}

