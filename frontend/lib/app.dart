import 'features/notifications/presentation/notification_target.dart';
import 'data/local/transfer_operation_store.dart';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'core/constants/app_colors.dart';
import 'core/constants/app_routes.dart';
import 'core/design/theme_controller.dart';
import 'core/widgets/material_system_preview_page.dart';
import 'core/services/ai_parser_service.dart';
import 'core/services/api_ai_parser_service.dart';
import 'core/services/api_client.dart';
import 'core/services/push_notification_service.dart';
import 'core/theme/app_theme.dart';
import 'data/repos/api_auth_repo.dart';
import 'data/repos/api_budget_repo.dart';
import 'data/repos/api_group_budget_repo.dart';
import 'data/repos/api_category_repo.dart';
import 'data/repos/api_finance_statistics_repo.dart';
import 'domain/repos/finance_statistics_repo.dart';
import 'features/finance/presentation/controllers/finance_statistics_controller.dart';
import 'data/local/member_payment_store.dart';
import 'data/repos/api_notification_repo.dart';
import 'data/repos/api_payment_repo.dart';
import 'data/repos/api_template_repo.dart';
import 'data/repos/api_transaction_repo.dart';
import 'data/repos/api_trip_repo.dart';
import 'data/repos/api_wallet_repo.dart';
import 'domain/repos/auth_repo.dart';
import 'domain/repos/budget_repo.dart';
import 'domain/repos/category_repo.dart';
import 'domain/repos/group_budget_repo.dart';
import 'domain/repos/notification_repo.dart';
import 'domain/repos/payment_repo.dart';
import 'domain/repos/template_repo.dart';
import 'domain/repos/transaction_repo.dart';
import 'data/repos/api_friend_group_repo.dart';
import 'domain/repos/friend_group_repo.dart';
import 'domain/repos/trip_repo.dart';
import 'domain/repos/wallet_repo.dart';
import 'domain/usecases/budget_usecases.dart';
import 'domain/usecases/dashboard_usecases.dart';
import 'domain/usecases/transaction_usecases.dart';
import 'features/ai_buddy/data/repos/api_buddy_repo.dart';
import 'features/ai_buddy/domain/repos/buddy_repo.dart';
import 'features/ai_buddy/presentation/controllers/buddy_controller.dart';
import 'features/auth/presentation/controllers/auth_controller.dart';
import 'features/auth/presentation/pages/login_page.dart';
import 'features/auth/presentation/pages/register_page.dart';
import 'features/budgets/presentation/controllers/budget_controller.dart';
import 'features/categories/presentation/controllers/category_controller.dart';
import 'features/dashboard/presentation/controllers/dashboard_controller.dart';
import 'features/dashboard/presentation/pages/home_shell.dart';
import 'features/finance/presentation/pages/personal_finance_page.dart';
import 'features/groups/presentation/controllers/group_budget_controller.dart';
import 'features/groups/presentation/pages/group_detail_route.dart';
import 'features/groups/presentation/pages/groups_page.dart';
import 'features/notifications/presentation/controllers/notification_controller.dart';
import 'features/notifications/presentation/pages/notifications_sheet.dart';
import 'features/payments/presentation/controllers/payment_controller.dart';
import 'features/payments/presentation/pages/debts_page.dart';
import 'features/templates/presentation/controllers/template_controller.dart';
import 'features/transactions/presentation/controllers/transaction_controller.dart';
import 'features/transactions/presentation/pages/record_expense_page.dart';
import 'features/friend_groups/presentation/controllers/friend_group_controller.dart';
import 'features/friend_groups/presentation/pages/friend_groups_page.dart';
import 'features/trips/presentation/controllers/trip_controller.dart';
import 'features/trips/presentation/pages/trips_page.dart';
import 'features/wallets/presentation/controllers/wallet_controller.dart';
import 'features/wallets/presentation/pages/wallets_page.dart';

class BudgetBuddyApp extends StatefulWidget {
  final AuthRepo? authRepo;
  final CategoryRepo? categoryRepo;
  final TransactionRepo? transactionRepo;
  final BudgetRepo? budgetRepo;
  final NotificationRepo? notificationRepo;
  final TripRepo? tripRepo;
  final GroupBudgetRepo? groupBudgetRepo;
  final TemplateRepo? templateRepo;
  final WalletRepo? walletRepo;
  final AiParserService? aiParser;
  final AuthController? authController;
  final CategoryController? categoryController;
  final TripController? tripController;
  final NotificationController? notificationController;
  final PushNotificationService? pushService;
  final ApiClient? apiClient;
  final FinanceStatisticsRepo? financeStatisticsRepo;

  const BudgetBuddyApp({
    super.key,
    this.authRepo,
    this.categoryRepo,
    this.transactionRepo,
    this.budgetRepo,
    this.notificationRepo,
    this.tripRepo,
    this.groupBudgetRepo,
    this.templateRepo,
    this.walletRepo,
    this.aiParser,
    this.authController,
    this.categoryController,
    this.tripController,
    this.notificationController,
    this.pushService,
    this.apiClient,
    this.financeStatisticsRepo,
  });

  @override
  State<BudgetBuddyApp> createState() => _BudgetBuddyAppState();
}

class _BudgetBuddyAppState extends State<BudgetBuddyApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  bool _isNavigatedToHome = false;

  late final AuthRepo _authRepo;
  late final CategoryRepo _categoryRepo;
  late final TransactionRepo _transactionRepo;
  late final BudgetRepo _budgetRepo;
  late final NotificationRepo _notificationRepo;
  late final TripRepo _tripRepo;
  late final FriendGroupRepo _friendGroupRepo;
  late final GroupBudgetRepo _groupBudgetRepo;
  late final TemplateRepo _templateRepo;
  late final WalletRepo _walletRepo;
  late final AiParserService _aiParser;
  late final BuddyRepo _buddyRepo;

  late final AuthController _authController;
  late final CategoryController _categoryController;
  late final TripController _tripController;
  late final FriendGroupController _friendGroupController;
  late final GroupBudgetController _groupController;
  late final TemplateController _templateController;
  late final WalletController _walletController;
  late final PaymentRepo _paymentRepo;
  late final PaymentController _paymentController;
  late final NotificationController _notificationController;
  late final PushNotificationService _pushService;
  late final BuddyController _buddyController;
  late final ThemeController _themeController;
  late final DashboardController _dashboardController;
  late final TransactionController _transactionController;
  late final BudgetController _budgetController;
  late final FinanceStatisticsController _financeStatsController;

  /// Account whose state the account-scoped controllers currently hold.
  int? _activeAccountId;

  late final GetDashboardSummary _getDashboardSummary;
  late final GetMonthlyTrend _getMonthlyTrend;
  late final GetBudgetProgress _getBudgetProgress;

  late final GetTransactions _getTransactions;
  late final AddTransaction _addTransaction;
  late final UpdateTransaction _updateTransaction;
  late final DeleteTransaction _deleteTransaction;
  late final GetTransactionById _getTransactionById;
  late final SearchAndFilterTransactions _searchFilter;

  @override
  void initState() {
    super.initState();
    final client = widget.apiClient ?? ApiClient();

    client.onUnauthorized = _onSessionExpired;

    _authRepo = widget.authRepo ?? ApiAuthRepo(client: client);
    _categoryRepo = widget.categoryRepo ?? ApiCategoryRepo(client: client);
    _transactionRepo =
        widget.transactionRepo ?? ApiTransactionRepo(client: client);
    _budgetRepo = widget.budgetRepo ?? ApiBudgetRepo(client: client);
    _aiParser = widget.aiParser ?? ApiAiParserService(client: client);
    _notificationRepo =
        widget.notificationRepo ?? ApiNotificationRepo(client: client);
    _tripRepo = widget.tripRepo ?? ApiTripRepo(client: client);
    _friendGroupRepo = ApiFriendGroupRepo(client: client);
    _groupBudgetRepo =
        widget.groupBudgetRepo ?? ApiGroupBudgetRepo(client: client);
    _groupController = GroupBudgetController(_groupBudgetRepo);
    _templateRepo = widget.templateRepo ?? ApiTemplateRepo(client: client);
    _templateController = TemplateController(_templateRepo);
    _walletRepo = widget.walletRepo ?? ApiWalletRepo(client: client);
    _walletController = WalletController(
      _walletRepo,
      store: SharedPrefsTransferOperationStore(),
    );
    _paymentRepo = ApiPaymentRepo(client: client);
    _financeStatsController = FinanceStatisticsController(
      widget.financeStatisticsRepo ?? ApiFinanceStatisticsRepo(client: client),
    );
    _paymentController =
        PaymentController(_paymentRepo, store: SharedPrefsMemberPaymentStore())
          ..onConfirmed = (userId) {
            // A confirmed payment changes receivables/payables and repayment
            // totals: re-read the authoritative statistics (GET only).
            if (_financeStatsController.currentUserId == userId) {
              _financeStatsController.refresh();
            }
            if (_walletController.currentUserId == userId) {
              _walletController.loadWallets(userId);
            }
            if (_notificationController.currentUserId == userId) {
              _notificationController.load(userId);
            }
          };
    _buddyRepo = ApiBuddyRepo(client: client);
    _buddyController = BuddyController(
      repo: _buddyRepo,
      getUserId: () =>
          _authController.isAuthenticated ? _authController.user?.id : null,
    );
    _buddyController.onActionConfirmed = (owner, action, result) {
      // A confirmed Event creation: re-read the authoritative Event list (the
      // Event is only shown once the server returns it); never POST again.
      if (action.actionType == 'CREATE_EVENT_BUDGET' &&
          _tripController.currentUserId == owner) {
        _tripController.refresh();
      }
    };
    _themeController = ThemeController()..load();

    _pushService =
        widget.pushService ?? PushNotificationService(apiClient: client);
    _notificationController =
        widget.notificationController ??
        NotificationController(_notificationRepo, _pushService);

    _pushService.onNavigate = (route, args) {
      if (route == AppRoutes.home) {
        final ctx = _navigatorKey.currentContext;
        final bid = args['budgetId'] is int
            ? args['budgetId'] as int
            : int.tryParse('${args['budgetId'] ?? ''}');
        if (ctx != null && bid != null) {
          openNotificationTarget(ctx, budgetId: bid);
        } else {
          _navigatorKey.currentState?.pushNamed(AppRoutes.home, arguments: args);
        }
      } else if (route == AppRoutes.trips) {
        // A push click is only a prompt to open the real target for the
        // CURRENT account (ids arrive as text); it never replays a mutation.
        final ctx = _navigatorKey.currentContext;
        if (ctx != null) {
          int? id(Object? v) => v is int ? v : int.tryParse('${v ?? ''}');
          openNotificationTarget(
            ctx,
            tripId: id(args['tripId']),
            groupBudgetId: id(args['groupBudgetId']),
            paymentId: id(args['paymentId']),
          );
        }
      } else if (route == AppRoutes.notifications) {
        _navigatorKey.currentState?.pushNamed(
          AppRoutes.notifications,
          arguments: args,
        );
      }
    };

    _authController =
        widget.authController ??
        AuthController(
          _authRepo,
          deviceTokenProvider: () =>
              _pushService.currentToken ?? _pushService.lastResolvedToken,
          onPreLogout: () async {
            return await _pushService.unregisterCurrentDevice().timeout(
              const Duration(seconds: 3),
              onTimeout: () {
                debugPrint(
                  '[Auth] Device unregister timed out. Proceeding with logout.',
                );
                return UnregisterDeviceResult(
                  token: _pushService.lastResolvedToken,
                  status: UnregisterTokenStatus.deleteUnknown,
                );
              },
            );
          },
        );
    _categoryController =
        widget.categoryController ?? CategoryController(_categoryRepo);
    _tripController = widget.tripController ?? TripController(_tripRepo);
    _friendGroupController = FriendGroupController(_friendGroupRepo);

    _authController.addListener(_onAuthChanged);

    _getDashboardSummary = GetDashboardSummary(_transactionRepo, _budgetRepo);
    _getMonthlyTrend = GetMonthlyTrend(_transactionRepo);
    _getBudgetProgress = GetBudgetProgress(_budgetRepo, _transactionRepo);

    _getTransactions = GetTransactions(_transactionRepo);
    _addTransaction = AddTransaction(_transactionRepo);
    _updateTransaction = UpdateTransaction(_transactionRepo);
    _deleteTransaction = DeleteTransaction(_transactionRepo);
    _getTransactionById = GetTransactionById(_transactionRepo);
    _searchFilter = SearchAndFilterTransactions();

    _dashboardController = DashboardController(
      _getDashboardSummary,
      _getMonthlyTrend,
    );
    _transactionController = TransactionController(
      _getTransactions,
      _addTransaction,
      _updateTransaction,
      _deleteTransaction,
      _searchFilter,
      getById: _getTransactionById,
    );
    _budgetController = BudgetController(_budgetRepo, _getBudgetProgress);

    _onAuthChanged();

    if (!_authController.isAuthenticated) {
      _authController.checkAuth();
    }
  }

  void _onSessionExpired() {
    if (!_authController.isAuthenticated) return;
    _authController.logout();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = _navigatorKey.currentContext;
      if (context != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Phiên làm việc đã hết hạn. Vui lòng đăng nhập lại.'),
            backgroundColor: AppColors.error,
            duration: Duration(seconds: 4),
          ),
        );
      }
      _navigatorKey.currentState?.pushNamedAndRemoveUntil(
        AppRoutes.login,
        (route) => false,
      );
    });
  }

  /// Single place that wipes every account-scoped controller and invalidates
  /// their pending work. Notification data and the push session are cleared
  /// later (end of logout), because the remote logout needs the device token.
  void _clearAccountState() {
    _walletController.clear();
    _paymentController.clear();
    _financeStatsController.clear();
    _templateController.clear();
    _dashboardController.clear();
    _budgetController.clear();
    _transactionController.clear();
    _buddyController.onAccountChanged(null);
    if (_categoryController.currentUserId != null ||
        _categoryController.isLoaded) {
      _categoryController.clearCategories();
    }
    if (_tripController.currentUserId != null || _tripController.isLoaded) {
      _tripController.clear();
      // Never keep one user's friend groups in memory for the next login.
      _friendGroupController.clear();
    }
    _groupController.clear();
    _activeAccountId = null;
  }

  void _onAuthChanged() {
    final user = _authController.user;
    if (_authController.isAuthenticated && user != null) {
      // Account switch without an intervening logout: wipe the old account first.
      if (_activeAccountId != null && _activeAccountId != user.id) {
        _clearAccountState();
      }
      _activeAccountId = user.id;
      // Re-open the account-scoped controllers (closed by the logout barrier).
      _walletController.activate();
      _paymentController.activate();
      _financeStatsController.activate();
      _templateController.activate();
      _dashboardController.activate();
      _budgetController.activate();
      _transactionController.activate();
      _buddyController.onAccountChanged(user.id);
      if (_categoryController.currentUserId != user.id) {
        _categoryController.loadCategories(user.id);
      }
      if (_tripController.currentUserId != user.id) {
        _tripController.load(user.id);
      }
      if (_groupController.currentUserId != user.id) {
        _groupController.load(user.id);
      }
      if (_notificationController.currentUserId != user.id) {
        _notificationController.load(user.id);
      }
      // Repeated auth notifications for the same account do not reload.
      if (_walletController.currentUserId != user.id) {
        _walletController.loadWallets(user.id);
      }
      if (_templateController.currentUserId != user.id) {
        _templateController.loadTemplates(userId: user.id);
      }
      if (!_isNavigatedToHome) {
        _isNavigatedToHome = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _navigatorKey.currentState?.pushNamedAndRemoveUntil(
            AppRoutes.home,
            (route) => false,
          );
        });
      }
    } else {
      // Not authenticated, or logout in progress: account state goes away at
      // once (the Bearer stays usable for the remote logout step).
      if (_activeAccountId != null) _clearAccountState();
      if (_authController.isLoggingOut) return;
      _isNavigatedToHome = false;
      if (_notificationController.currentUserId != null) {
        _notificationController.clear();
        _pushService.clearSession();
      }
    }
  }

  @override
  void dispose() {
    _authController.removeListener(_onAuthChanged);
    if (widget.authController == null) _authController.dispose();
    if (widget.categoryController == null) _categoryController.dispose();
    if (widget.tripController == null) _tripController.dispose();
    _friendGroupController.dispose();
    if (widget.notificationController == null) {
      _notificationController.dispose();
    }
    if (widget.pushService == null) _pushService.dispose();
    _groupController.dispose();
    _templateController.dispose();
    _walletController.dispose();
    _paymentController.dispose();
    _financeStatsController.dispose();
    _dashboardController.dispose();
    _transactionController.dispose();
    _budgetController.dispose();
    _buddyController.dispose();
    _themeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<TransactionRepo>.value(value: _transactionRepo),
        Provider<BudgetRepo>.value(value: _budgetRepo),
        Provider<CategoryRepo>.value(value: _categoryRepo),
        Provider<TripRepo>.value(value: _tripRepo),
        Provider<FriendGroupRepo>.value(value: _friendGroupRepo),
        Provider<GroupBudgetRepo>.value(value: _groupBudgetRepo),
        Provider<NotificationRepo>.value(value: _notificationRepo),
        Provider<PushNotificationService>.value(value: _pushService),
        Provider<AiParserService>.value(value: _aiParser),
        Provider<BuddyRepo>.value(value: _buddyRepo),
        Provider<TemplateRepo>.value(value: _templateRepo),
        Provider<WalletRepo>.value(value: _walletRepo),
        ChangeNotifierProvider<ThemeController>.value(value: _themeController),
        ChangeNotifierProvider<AuthController>.value(value: _authController),
        ChangeNotifierProvider<TemplateController>.value(
          value: _templateController,
        ),
        ChangeNotifierProvider<WalletController>.value(
          value: _walletController,
        ),
        ChangeNotifierProvider<PaymentController>.value(
          value: _paymentController,
        ),
        ChangeNotifierProvider<FinanceStatisticsController>.value(
          value: _financeStatsController,
        ),
        ChangeNotifierProvider<BuddyController>.value(value: _buddyController),
        ChangeNotifierProvider<CategoryController>.value(
          value: _categoryController,
        ),
        ChangeNotifierProvider<TripController>.value(value: _tripController),
        ChangeNotifierProvider<FriendGroupController>.value(
          value: _friendGroupController,
        ),
        ChangeNotifierProvider<GroupBudgetController>.value(
          value: _groupController,
        ),
        ChangeNotifierProvider<NotificationController>.value(
          value: _notificationController,
        ),
        ChangeNotifierProvider<DashboardController>.value(
          value: _dashboardController,
        ),
        ChangeNotifierProvider<TransactionController>.value(
          value: _transactionController,
        ),
        ChangeNotifierProvider<BudgetController>.value(
          value: _budgetController,
        ),
      ],
      child: ListenableBuilder(
        listenable: _themeController,
        builder: (context, _) => MaterialApp(
          navigatorKey: _navigatorKey,
          title: 'Budget&Buddy',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: _themeController.themeMode,
          // The UI is Vietnamese: framework strings (date pickers, tooltips,
          // "Back", dialogs) must be Vietnamese too.
          locale: const Locale('vi'),
          supportedLocales: const [Locale('vi'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          initialRoute: AppRoutes.login,
          onGenerateRoute: _onGenerateRoute,
        ),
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
        {
          int initialTab = 0;
          if (settings.arguments is Map) {
            final args = settings.arguments as Map;
            if (args['tab'] == 'transactions') {
              initialTab = 1;
            } else if (args['tab'] == 'profile') {
              initialTab = 2;
            } else if (args['tab'] == 'buddy') {
              initialTab = 3;
            }
          }
          return MaterialPageRoute(
            builder: (_) => HomeShell(initialTab: initialTab),
          );
        }
      case AppRoutes.personalFinance:
        return MaterialPageRoute(builder: (_) => const PersonalFinancePage());
      case AppRoutes.recordExpense:
        return MaterialPageRoute(builder: (_) => const RecordExpensePage());
      case AppRoutes.trips:
        return MaterialPageRoute(builder: (_) => const FriendGroupsPage());
      case AppRoutes.events:
        return MaterialPageRoute(builder: (_) => const TripsPage());
      case AppRoutes.groups:
        return MaterialPageRoute(builder: (_) => const GroupsPage());
      case AppRoutes.groupDetail:
        return groupDetailRoute(settings);
      case AppRoutes.wallets:
        return MaterialPageRoute(builder: (_) => const WalletsPage());
      case AppRoutes.debts:
        {
          final args = settings.arguments;
          final eventId = args is Map && args['eventId'] is int
              ? args['eventId'] as int
              : null;
          final groupBudgetId = args is Map && args['groupBudgetId'] is int
              ? args['groupBudgetId'] as int
              : null;
          return MaterialPageRoute(
            builder: (_) =>
                DebtsPage(eventId: eventId, groupBudgetId: groupBudgetId),
          );
        }
      case AppRoutes.materialPreview:
        return MaterialPageRoute(
          builder: (_) => const MaterialSystemPreviewPage(),
        );
      case AppRoutes.notifications:
        return MaterialPageRoute(
          builder: (_) => Scaffold(
            appBar: AppBar(title: const Text('Thông báo')),
            body: const NotificationsSheet(),
          ),
        );
      default:
        return MaterialPageRoute(
          builder: (_) => Scaffold(
            body: Center(child: Text('Không tìm thấy trang: ${settings.name}')),
          ),
        );
    }
  }
}
