import 'package:flutter/material.dart';

import '../../../trips/presentation/pages/trip_detail_page.dart';

/// `/group-detail` with `{'groupBudgetId': int}`. The id is the canonical
/// GroupBudget id (never an Event id).
Route<dynamic> groupDetailRoute(RouteSettings settings) {
  final args = settings.arguments;
  final id = args is Map && args['groupBudgetId'] is int
      ? args['groupBudgetId'] as int
      : null;
  return MaterialPageRoute(
    settings: settings,
    builder: (_) => id == null || id <= 0
        ? const Scaffold(
            body: Center(child: Text('Không xác định được nhóm cần mở.')),
          )
        : GroupDetailPage(groupBudgetId: id),
  );
}
