import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';

class Category {
  final String id;
  final String name;
  final IconData icon;
  final Color color;
  final bool isActive;

  const Category({
    required this.id,
    required this.name,
    required this.icon,
    required this.color,
    this.isActive = true,
  });

  static const List<Category> defaultCategories = [
    Category(
      id: 'cat_food',
      name: 'Ăn uống',
      icon: Icons.restaurant,
      color: AppColors.catFood,
    ),
    Category(
      id: 'cat_transport',
      name: 'Di chuyển',
      icon: Icons.directions_car,
      color: AppColors.catTransport,
    ),
    Category(
      id: 'cat_shopping',
      name: 'Mua sắm',
      icon: Icons.shopping_bag,
      color: AppColors.catShopping,
    ),
    Category(
      id: 'cat_groceries',
      name: 'Thực phẩm',
      icon: Icons.local_grocery_store,
      color: AppColors.catGroceries,
    ),
    Category(
      id: 'cat_entertainment',
      name: 'Giải trí',
      icon: Icons.movie,
      color: AppColors.catEntertainment,
    ),
    Category(
      id: 'cat_utilities',
      name: 'Tiện ích',
      icon: Icons.bolt,
      color: AppColors.catUtilities,
    ),
    Category(
      id: 'cat_education',
      name: 'Giáo dục',
      icon: Icons.school,
      color: AppColors.catEducation,
    ),
    Category(
      id: 'cat_healthcare',
      name: 'Sức khỏe',
      icon: Icons.local_hospital,
      color: AppColors.catHealthcare,
    ),
    Category(
      id: 'cat_housing',
      name: 'Nhà ở',
      icon: Icons.home,
      color: AppColors.catHousing,
    ),
    Category(
      id: 'cat_other',
      name: 'Khác',
      icon: Icons.more_horiz,
      color: AppColors.catOther,
    ),
  ];

  static Category? findById(String id) {
    try {
      return defaultCategories.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }
}
