import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'data/repos/mock_auth_repo.dart';
import 'data/repos/mock_budget_repo.dart';
import 'data/repos/mock_category_repo.dart';
import 'data/repos/mock_notification_repo.dart';
import 'data/repos/mock_template_repo.dart';
import 'data/repos/mock_transaction_repo.dart';
import 'data/repos/mock_trip_repo.dart';

const bool _useMockData = bool.fromEnvironment('USE_MOCK');

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(
    _useMockData
        ? BudgetBuddyApp(
            authRepo: MockAuthRepo(),
            categoryRepo: MockCategoryRepo(),
            transactionRepo: MockTransactionRepo(),
            budgetRepo: MockBudgetRepo(),
            notificationRepo: MockNotificationRepo(),
            tripRepo: MockTripRepo(),
            templateRepo: MockTemplateRepo(),
            isDemo: true,
          )
        : const BudgetBuddyApp(),
  );
}
