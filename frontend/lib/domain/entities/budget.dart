class Budget {
  final String id;
  final String userId;
  final int year;
  final int month;
  final int totalLimit; // VND integer
  final List<CategoryBudgetLimit> categoryLimits;
  final DateTime createdAt;
  final DateTime? updatedAt;

  const Budget({
    required this.id,
    required this.userId,
    required this.year,
    required this.month,
    required this.totalLimit,
    this.categoryLimits = const [],
    required this.createdAt,
    this.updatedAt,
  });

  Budget copyWith({
    String? id,
    String? userId,
    int? year,
    int? month,
    int? totalLimit,
    List<CategoryBudgetLimit>? categoryLimits,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Budget(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      year: year ?? this.year,
      month: month ?? this.month,
      totalLimit: totalLimit ?? this.totalLimit,
      categoryLimits: categoryLimits ?? this.categoryLimits,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  DateTime get monthDate => DateTime(year, month);
}

class CategoryBudgetLimit {
  final String budgetId;
  final String categoryId;
  final int limit; // VND integer

  const CategoryBudgetLimit({
    required this.budgetId,
    required this.categoryId,
    required this.limit,
  });

  CategoryBudgetLimit copyWith({
    String? budgetId,
    String? categoryId,
    int? limit,
  }) {
    return CategoryBudgetLimit(
      budgetId: budgetId ?? this.budgetId,
      categoryId: categoryId ?? this.categoryId,
      limit: limit ?? this.limit,
    );
  }
}
