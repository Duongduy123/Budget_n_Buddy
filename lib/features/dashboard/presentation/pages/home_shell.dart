import 'package:flutter/material.dart';

import '../../../../core/design/design_tokens.dart';
import '../../../../core/navigation/header_actions.dart';
import '../../../../core/widgets/floating_dock.dart';
import '../../../../core/widgets/luminous_surfaces.dart';
import '../../../ai_buddy/presentation/pages/buddy_chat_page.dart';
import '../../../auth/presentation/pages/profile_page.dart';
import '../../../transactions/presentation/pages/record_expense_page.dart';
import '../../../transactions/presentation/pages/transactions_page.dart';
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
    HomeShellRegistry.register(this);
  }

  void _onTabSelected(int index) {
    setState(() => _currentIndex = index);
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
                TickerMode(
                  enabled: _currentIndex == 0,
                  child: DashboardPage(
                    onNavigateToTransactions: () => _onTabSelected(1),
                    onNavigateToBudgets: () => _onTabSelected(0),
                    onNavigateToProfile: () => _onTabSelected(2),
                    onOpenRecordExpense: () =>
                        AddExpenseModeSheet.show(context),
                  ),
                ),
                TickerMode(
                  enabled: _currentIndex == 1,
                  child: TransactionsPage(
                    onNavigateToProfile: () => _onTabSelected(2),
                  ),
                ),
                TickerMode(
                  enabled: _currentIndex == 2,
                  child: const ProfilePage(),
                ),
                TickerMode(
                  enabled: _currentIndex == 3,
                  child: const BuddyChatPage(),
                ),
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
