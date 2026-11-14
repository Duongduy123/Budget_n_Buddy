import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';

class Category {
  final int id;
  final int? userId;
  final String name;
  final IconData icon;
  final Color color;
  final bool isActive;

  const Category({
    required this.id,
    this.userId,
    required this.name,
    required this.icon,
    required this.color,
    this.isActive = true,
  });

  /// Check if this is a system-default category (shared across all users)
  bool get isSystem => userId == null;

  static const List<Category> defaultCategories = [
    Category(
      id: 1,
      name: 'Ăn uống',
      icon: Icons.restaurant,
      color: AppColors.catFood,
    ),
    Category(
      id: 2,
      name: 'Di chuyển',
      icon: Icons.directions_car,
      color: AppColors.catTransport,
    ),
    Category(
      id: 3,
      name: 'Mua sắm',
      icon: Icons.shopping_bag,
      color: AppColors.catShopping,
    ),
    Category(
      id: 4,
      name: 'Thực phẩm',
      icon: Icons.local_grocery_store,
      color: AppColors.catGroceries,
    ),
    Category(
      id: 5,
      name: 'Giải trí',
      icon: Icons.movie,
      color: AppColors.catEntertainment,
    ),
    Category(
      id: 6,
      name: 'Tiện ích',
      icon: Icons.bolt,
      color: AppColors.catUtilities,
    ),
    Category(
      id: 7,
      name: 'Giáo dục',
      icon: Icons.school,
      color: AppColors.catEducation,
    ),
    Category(
      id: 8,
      name: 'Sức khỏe',
      icon: Icons.local_hospital,
      color: AppColors.catHealthcare,
    ),
    Category(
      id: 9,
      name: 'Nhà ở',
      icon: Icons.home,
      color: AppColors.catHousing,
    ),
    Category(
      id: 10,
      name: 'Khác',
      icon: Icons.more_horiz,
      color: AppColors.catOther,
    ),
  ];

  /// Strict JSON deserializer enforcing numeric IDs and required types.
  /// Rejects string IDs, non-positive integer IDs, and invalid fields.
  static Category? fromJson(dynamic raw) {
    if (raw is! Map<String, dynamic>) {
      return null;
    }

    final rawId = raw['id'];
    if (rawId is! int || rawId <= 0) {
      return null;
    }

    final rawUserId = raw['userId'] ?? raw['user_id'];
    int? userId;
    if (rawUserId != null) {
      if (rawUserId is int && rawUserId > 0) {
        userId = rawUserId;
      } else {
        return null;
      }
    }

    final rawName = raw['name'];
    if (rawName is! String || rawName.trim().isEmpty) {
      return null;
    }
    final name = rawName.trim();

    final rawIsActive =
        raw.containsKey('isActive')
            ? raw['isActive']
            : raw['is_active'];

    if (rawIsActive is! bool) {
      return null;
    }

    final bool isActive = rawIsActive;

    return Category(
      id: rawId,
      userId: userId,
      name: name,
      icon: getIconForName(name),
      color: getColorForName(name),
      isActive: isActive,
    );
  }

  static IconData getIconForName(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('ăn') || lower.contains('uống') || lower.contains('food') || lower.contains('cà phê') || lower.contains('coffee')) {
      return Icons.restaurant;
    }
    if (lower.contains('di chuyển') || lower.contains('xe') || lower.contains('xăng') || lower.contains('transport')) {
      return Icons.directions_car;
    }
    if (lower.contains('mua sắm') || lower.contains('shopping') || lower.contains('quần áo')) {
      return Icons.shopping_bag;
    }
    if (lower.contains('thực phẩm') || lower.contains('chợ') || lower.contains('siêu thị') || lower.contains('grocer')) {
      return Icons.local_grocery_store;
    }
    if (lower.contains('giải trí') || lower.contains('phim') || lower.contains('game')) {
      return Icons.movie;
    }
    if (lower.contains('tiện ích') || lower.contains('điện') || lower.contains('nước') || lower.contains('internet')) {
      return Icons.bolt;
    }
    if (lower.contains('giáo dục') || lower.contains('học') || lower.contains('sách')) {
      return Icons.school;
    }
    if (lower.contains('sức khỏe') || lower.contains('thuốc') || lower.contains('khám') || lower.contains('bệnh')) {
      return Icons.local_hospital;
    }
    if (lower.contains('nhà ở') || lower.contains('nhà') || lower.contains('thuê')) {
      return Icons.home;
    }
    return Icons.category_outlined;
  }

  static Color getColorForName(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('ăn') || lower.contains('uống') || lower.contains('food') || lower.contains('cà phê')) {
      return AppColors.catFood;
    }
    if (lower.contains('di chuyển') || lower.contains('xe') || lower.contains('xăng')) {
      return AppColors.catTransport;
    }
    if (lower.contains('mua sắm') || lower.contains('shopping')) {
      return AppColors.catShopping;
    }
    if (lower.contains('thực phẩm') || lower.contains('chợ') || lower.contains('siêu thị')) {
      return AppColors.catGroceries;
    }
    if (lower.contains('giải trí') || lower.contains('phim')) {
      return AppColors.catEntertainment;
    }
    if (lower.contains('tiện ích') || lower.contains('điện') || lower.contains('nước')) {
      return AppColors.catUtilities;
    }
    if (lower.contains('giáo dục') || lower.contains('học')) {
      return AppColors.catEducation;
    }
    if (lower.contains('sức khỏe') || lower.contains('thuốc')) {
      return AppColors.catHealthcare;
    }
    if (lower.contains('nhà ở') || lower.contains('nhà')) {
      return AppColors.catHousing;
    }
    return AppColors.catOther;
  }

  static Category? findById(int id) {
    try {
      return defaultCategories.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }

  /// Resolves a category by ID without forging false identity values.
  /// If [id] is null or <= 0, returns null.
  /// If [id] is a valid custom DB category not in defaults, preserves the genuine [id].
  static Category? resolve(int? id, [String? name]) {
    if (id == null || id <= 0) {
      return null;
    }
    final found = findById(id);
    if (found != null) return found;
    return Category(
      id: id,
      name: name ?? 'Danh mục #$id',
      icon: getIconForName(name ?? ''),
      color: getColorForName(name ?? ''),
    );
  }
}
