class ActivityTemplate {
  final String id;
  final String name;
  final String categoryId;
  final int? suggestedAmount; // VND integer, optional
  final String? description;
  final String emoji;
  final bool isCustom;

  const ActivityTemplate({
    required this.id,
    required this.name,
    required this.categoryId,
    this.suggestedAmount,
    this.description,
    required this.emoji,
    this.isCustom = false,
  });

  ActivityTemplate copyWith({
    String? id,
    String? name,
    String? categoryId,
    int? suggestedAmount,
    String? description,
    String? emoji,
    bool? isCustom,
  }) {
    return ActivityTemplate(
      id: id ?? this.id,
      name: name ?? this.name,
      categoryId: categoryId ?? this.categoryId,
      suggestedAmount: suggestedAmount ?? this.suggestedAmount,
      description: description ?? this.description,
      emoji: emoji ?? this.emoji,
      isCustom: isCustom ?? this.isCustom,
    );
  }
}
