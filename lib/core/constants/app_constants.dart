class AppConstants {
  AppConstants._();

  static const String appName = 'Budget&Buddy';
  static const String defaultCurrency = 'VND';
  static const String currencySymbol = '₫';

  static const int nearLimitThresholdPercent = 80; // warn at 80%

  static const List<String> categoryIds = [
    'cat_food',
    'cat_transport',
    'cat_shopping',
    'cat_groceries',
    'cat_entertainment',
    'cat_utilities',
    'cat_education',
    'cat_healthcare',
    'cat_housing',
    'cat_other',
  ];
}
