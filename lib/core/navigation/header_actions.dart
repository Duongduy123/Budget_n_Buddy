import 'package:flutter/material.dart';

import '../../features/notifications/presentation/pages/notifications_sheet.dart';
import '../constants/app_routes.dart';

/// What a mounted `HomeShell` exposes to page headers (P3-FINAL-06C).
abstract class HomeShellHandle {
  /// The route that hosts the shell (null until first dependency pass).
  Route<dynamic>? get route;
  int get currentIndex;
  void selectTab(int index);
}

/// Single registry for the live `HomeShell`. Lets headers on pushed pages reach
/// the existing Profile tab without recreating the shell.
class HomeShellRegistry {
  HomeShellRegistry._();
  static HomeShellHandle? _current;
  static HomeShellHandle? get current => _current;

  static void register(HomeShellHandle handle) => _current = handle;

  static void unregister(HomeShellHandle handle) {
    if (identical(_current, handle)) _current = null;
  }
}

/// Shared destinations for the Notification and Profile header buttons.
///
/// * Notification → the existing inbox bottom sheet that Home already opens
///   ([NotificationsSheet.show]); the `AppRoutes.notifications` route (push
///   deep link) hosts the same widget.
/// * Profile → the existing Profile tab (index 2) of `HomeShell`
///   (`AppRoutes.home`, argument `{'tab': 'profile'}`).
class HeaderActions {
  HeaderActions._();

  static const int profileTab = 2;

  static Future<void> openNotifications(BuildContext context) =>
      NotificationsSheet.show(context);

  /// Opens the Profile tab. Never pushes a second Profile route:
  /// * already on the Profile tab → no-op;
  /// * on another shell tab → switches tab;
  /// * on a pushed page → pops back to the live shell, then switches tab;
  /// * no live shell (cold deep link) → same route the dock uses.
  static void openProfile(BuildContext context) {
    final shell = HomeShellRegistry.current;
    final shellRoute = shell?.route;
    if (shell != null && shellRoute != null && shellRoute.isActive) {
      final here = ModalRoute.of(context);
      if (here != null && here != shellRoute) {
        Navigator.of(context).popUntil((r) => r == shellRoute || r.isFirst);
      }
      if (shell.currentIndex != profileTab) shell.selectTab(profileTab);
      return;
    }
    Navigator.of(context).pushNamedAndRemoveUntil(
      AppRoutes.home,
      (route) => false,
      arguments: const {'tab': 'profile'},
    );
  }
}
