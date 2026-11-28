import '../../core/constants/api_constants.dart';
import '../../core/services/api_client.dart';
import '../../domain/entities/category.dart';
import '../../domain/repos/category_repo.dart';

class ApiCategoryRepo implements CategoryRepo {
  final ApiClient _client;

  ApiCategoryRepo({ApiClient? client}) : _client = client ?? ApiClient();

  @override
  Future<List<Category>> getCategories() async {
    final response = await _client.get(ApiConstants.categories);
    if (response is List) {
      final List<Category> categories = [];
      for (final item in response) {
        final cat = Category.fromJson(item);
        if (cat != null) {
          categories.add(cat);
        }
      }
      return categories;
    }
    return [];
  }
}

