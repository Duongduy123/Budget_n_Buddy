import '../entities/category.dart';

abstract class CategoryRepo {
  /// Fetches all categories visible to the authenticated user from the backend.
  /// Throws an exception if the request fails or is unauthorized.
  Future<List<Category>> getCategories();
}

