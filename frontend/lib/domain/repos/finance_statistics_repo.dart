import '../entities/finance_statistics.dart';

/// Authoritative personal finance statistics of the authenticated actor
/// (backend `GET /finance/statistics`). No endpoint takes a user id.
abstract class FinanceStatisticsRepo {
  Future<FinanceStatistics> load({required int year, required int month});
}
