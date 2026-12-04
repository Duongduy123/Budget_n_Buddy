import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/design/design_tokens.dart';
import '../../../../core/navigation/header_actions.dart';
import '../../../../core/widgets/floating_dock.dart';
import '../../../../core/widgets/luminous_surfaces.dart';
import '../../../ai_buddy/presentation/pages/buddy_chat_page.dart';
import '../../../auth/presentation/pages/profile_page.dart';
import '../../../transactions/presentation/pages/record_expense_page.dart';
import '../../../transactions/presentation/pages/transactions_page.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../onboarding/onboarding_guide.dart';
import 'dashboard_page.dart';

class HomeShell extends StatefulWidget {
  final int initialTab;
  const HomeShell({super.key, this.initialTab = 0});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> implements HomeShellHandle {
  late int _currentIndex;
  Route<dynamic>? _route;

  /// Tabs built so far. A tab is built the first time it is selected and then
  /// kept alive by the [IndexedStack] (state/scroll preserved). Unvisited tabs
  /// are not built, so they do no layout, no `initState` loads and no requests
  /// at app start (Activity used to re-request the transactions Home loads).
  final Set<int> _built = <int>{};

  @override
  Route<dynamic>? get route => _route;

  @override
  int get currentIndex => _currentIndex;

  @override
  void selectTab(int index) => _onTabSelected(index);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
  }

  @override
  void dispose() {
    HomeShellRegistry.unregister(this);
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialTab.clamp(0, 3);
    _built.add(_currentIndex);
    HomeShellRegistry.register(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShowOnboarding());
  }

  /// New accounts see the welcome guide once, on their first arrival here.
  Future<void> _maybeShowOnboarding() async {
    final user = context.read<AuthController>().user;
    if (user == null || !await OnboardingStore.isPending(user.id)) return;
    if (!mounted || context.read<AuthController>().user?.id != user.id) return;
    await OnboardingStore.markDone(user.id); // shown once, even if closed by reload
    if (!mounted) return;
    await OnboardingGuide.show(context);
  }

  void _onTabSelected(int index) {
    setState(() {
      _currentIndex = index;
      _built.add(index);
    });
  }

  @override
  Widget build(BuildContext context) {
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 20;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BbCanvasShell(
        recipe: switch (_currentIndex) {
          0 => BbPageRecipe.home,
          1 => BbPageRecipe.activity,
          2 => BbPageRecipe.profile,
          _ => null,
        },
        child: Stack(
          children: [
            IndexedStack(
              index: _currentIndex,
              children: [
                _built.contains(0)
                    ? TickerMode(
                        enabled: _currentIndex == 0,
                        child: DashboardPage(
                          onNavigateToTransactions: () => _onTabSelected(1),
                          onNavigateToBudgets: () => _onTabSelected(0),
                          onNavigateToProfile: () => _onTabSelected(2),
                          onOpenRecordExpense: () =>
                              AddExpenseModeSheet.show(context),
                        ),
                      )
                    : const SizedBox.shrink(),
                _built.contains(1)
                    ? TickerMode(
                        enabled: _currentIndex == 1,
                        child: TransactionsPage(
                          onNavigateToProfile: () => _onTabSelected(2),
                        ),
                      )
                    : const SizedBox.shrink(),
                _built.contains(2)
                    ? TickerMode(
                        enabled: _currentIndex == 2,
                        child: const ProfilePage(),
                      )
                    : const SizedBox.shrink(),
                _built.contains(3)
                    ? TickerMode(
                        enabled: _currentIndex == 3,
                        child: const BuddyChatPage(),
                      )
                    : const SizedBox.shrink(),
              ],
            ),
            if (!keyboardOpen)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: FloatingNavigationDock(
                  activeIndex: _currentIndex,
                  onSelectTab: _onTabSelected,
                  onAddPressed: () => AddExpenseModeSheet.show(context),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
