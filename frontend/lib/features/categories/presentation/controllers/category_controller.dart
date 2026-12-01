import 'package:flutter/material.dart';
import '../../../../domain/entities/category.dart';
import '../../../../domain/repos/category_repo.dart';

class CategoryController extends ChangeNotifier {
  final CategoryRepo _categoryRepo;

  List<Category> _categories = [];
  bool _isLoading = false;
  String? _errorMessage;
  int? _currentUserId;
  bool _isLoaded = false;

  /// Race-condition guard: increments on every new fetch or clear request.
  /// Asynchronous responses with an outdated requestId are discarded.
  int _activeRequestId = 0;

  CategoryController(this._categoryRepo);

  List<Category> get categories => List.unmodifiable(_categories);

  List<Category> get visibleCategories =>
      List.unmodifiable(
        _categories.where((category) => category.isActive),
      );

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  int? get currentUserId => _currentUserId;
  bool get isLoaded => _isLoaded;

  /// Loads categories for the specified [userId].
  /// On account switch, immediately wipes the previous user's categories.
  Future<void> loadCategories(int userId) async {
    if (_currentUserId == userId && _isLoaded && !_isLoading) {
      return;
    }

    // Account switch or initial load: wipe immediately
    if (_currentUserId != userId) {
      _categories = [];
      _isLoaded = false;
    }

    _currentUserId = userId;
    _isLoading = true;
    _errorMessage = null;
    final int requestId = ++_activeRequestId;
    notifyListeners();

    try {
      final fetched = await _categoryRepo.getCategories();
      if (_activeRequestId != requestId) {
        // Discard stale response
        return;
      }
      _categories = fetched;
      _isLoaded = true;
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      if (_activeRequestId != requestId) {
        return;
      }
      _errorMessage = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Forces a fresh reload of categories for the currently active user session.
  Future<void> refreshCategories() async {
    if (_currentUserId == null) return;

    _isLoading = true;
    _errorMessage = null;
    final int requestId = ++_activeRequestId;
    notifyListeners();

    try {
      final fetched = await _categoryRepo.getCategories();
      if (_activeRequestId != requestId) return;
      _categories = fetched;
      _isLoaded = true;
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      if (_activeRequestId != requestId) return;
      _errorMessage = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Wipes all category state immediately on logout.
  void clearCategories() {
    ++_activeRequestId;
    _categories = [];
    _currentUserId = null;
    _isLoaded = false;
    _isLoading = false;
    _errorMessage = null;
    notifyListeners();
  }

  Category? findById(int id) {
    if (id <= 0) return null;

    for (final category in _categories) {
      if (category.id == id) {
        return category;
      }
    }

    return null;
  }

  Category? resolve(int? id) {
    if (id == null || id <= 0) {
      return null;
    }

    return findById(id);
  }
}
