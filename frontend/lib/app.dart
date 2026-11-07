import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/theme/app_theme.dart';
import 'core/constants/app_routes.dart';
import 'core/services/ai_parser_service.dart';
import 'data/repos/mock_auth_repo.dart';
import 'data/repos/mock_transaction_repo.dart';
import 'data/repos/mock_budget_repo.dart';
import 'core/services/api_ai_parser_service.dart';
import 'data/repos/api_auth_repo.dart';
import 'data/repos/api_budget_repo.dart';
import 'data/repos/api_transaction_repo.dart';
import 'data/repos/mock_notification_repo.dart';
import 'data/repos/mock_trip_repo.dart';
import 'domain/repos/auth_repo.dart';
import 'domain/repos/transaction_repo.dart';
import 'domain/repos/budget_repo.dart';
import 'domain/repos/notification_repo.dart';
import 'domain/repos/trip_repo.dart';
import 'domain/usecases/dashboard_usecases.dart';
import 'domain/usecases/budget_usecases.dart';
import 'domain/usecases/transaction_usecases.dart';
import 'features/auth/presentation/controllers/auth_controller.dart';
import 'features/dashboard/presentation/controllers/dashboard_controller.dart';
import 'features/transactions/presentation/controllers/transaction_controller.dart';
import 'features/budgets/presentation/controllers/budget_controller.dart';
import 'features/notifications/presentation/controllers/notification_controller.dart';
import 'features/trips/presentation/controllers/trip_controller.dart';
import 'features/auth/presentation/pages/login_page.dart';
import 'features/auth/presentation/pages/register_page.dart';
import 'features/dashboard/presentation/pages/home_shell.dart';
import 'features/trips/presentation/pages/trips_page.dart';

class BudgetBuddyApp extends StatefulWidget {
  const BudgetBuddyApp({super.key});

  @override
  State<BudgetBuddyApp> createState() => _BudgetBuddyAppState();
}

class _BudgetBuddyAppState extends State<BudgetBuddyApp> {
  late final AuthRepo _authRepo;
  late final TransactionRepo _transactionRepo;
  late final BudgetRepo _budgetRepo;
  late final NotificationRepo _notificationRepo;
  late final TripRepo _tripRepo;
  late final AiParserService _aiParser;

  late final GetDashboardSummary _getDashboardSummary;
  late final GetMonthlyTrend _getMonthlyTrend;
  late final GetBudgetProgress _getBudgetProgress;

  late final GetTransactions _getTransactions;
  late final AddTransaction _addTransaction;
  late final UpdateTransaction _updateTransaction;
  late final DeleteTransaction _deleteTransaction;
  late final SearchAndFilterTransactions _searchFilter;

  @override
  void initState() {
    super.initState();
    _authRepo = MockAuthRepo();
    _transactionRepo = MockTransactionRepo();
    _budgetRepo = MockBudgetRepo();
    // Connect to the Java Spring Boot backend (with graceful fallback to in-memory data)
    _authRepo = ApiAuthRepo();
    _transactionRepo = ApiTransactionRepo();
    _budgetRepo = ApiBudgetRepo();
    _notificationRepo = MockNotificationRepo();
    _tripRepo = MockTripRepo();
    _aiParser = MockAiParserService();
    _aiParser = ApiAiParserService();

    _getDashboardSummary = GetDashboardSummary(_transactionRepo, _budgetRepo);
    _getMonthlyTrend = GetMonthlyTrend(_transactionRepo);
    _getBudgetProgress = GetBudgetProgress(_budgetRepo, _transactionRepo);

    _getTransactions = GetTransactions(_transactionRepo);
    _addTransaction = AddTransaction(_transactionRepo);
    _updateTransaction = UpdateTransaction(_transactionRepo);
    _deleteTransaction = DeleteTransaction(_transactionRepo);
    _searchFilter = SearchAndFilterTransactions();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // Expose repos for direct use where needed
        Provider<TransactionRepo>.value(value: _transactionRepo),
        Provider<BudgetRepo>.value(value: _budgetRepo),
        Provider<AiParserService>.value(value: _aiParser),

        ChangeNotifierProvider(
          create: (_) => AuthController(_authRepo),
        ),
        ChangeNotifierProvider(
          create: (_) => DashboardController(_getDashboardSummary, _getMonthlyTrend),
        ),
        ChangeNotifierProvider(
          create: (_) => TransactionController(
            _getTransactions,
            _addTransaction,
            _updateTransaction,
            _deleteTransaction,
            _searchFilter,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => BudgetController(_budgetRepo, _getBudgetProgress),
        ),
        ChangeNotifierProvider(
          create: (_) => NotificationController(_notificationRepo),
        ),
        ChangeNotifierProvider(
          create: (_) => TripController(_tripRepo),
        ),
      ],
      child: MaterialApp(
        title: 'Budget&Buddy',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        initialRoute: AppRoutes.login,
        onGenerateRoute: _onGenerateRoute,
      ),
    );
  }

  Route<dynamic>? _onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case AppRoutes.login:
        return MaterialPageRoute(builder: (_) => const LoginPage());
      case AppRoutes.register:
        return MaterialPageRoute(builder: (_) => const RegisterPage());
      case AppRoutes.home:
        return MaterialPageRoute(builder: (_) => const HomeShell());
      case AppRoutes.trips:
        return MaterialPageRoute(builder: (_) => const TripsPage());
      default:
        return MaterialPageRoute(
          builder: (_) => Scaffold(
            body: Center(child: Text('Page not found: ${settings.name}')),
          ),
        );
    }
  }
}

