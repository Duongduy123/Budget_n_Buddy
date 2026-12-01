import '../../core/constants/api_constants.dart';
import '../../core/services/api_client.dart';
import '../../core/services/financial_api.dart';
import '../../core/utils/api_fields.dart';
import '../../domain/entities/finance_statistics.dart';
import '../../domain/repos/finance_statistics_repo.dart';

/// API-backed [FinanceStatisticsRepo] through the strict financial boundary.
class ApiFinanceStatisticsRepo implements FinanceStatisticsRepo {
  final FinancialApi _client;

  ApiFinanceStatisticsRepo({ApiClient? client})
    : _client = FinancialApi(client ?? ApiClient());

  @override
  Future<FinanceStatistics> load({
    required int year,
    required int month,
  }) async {
    if (year < 2000 || year > 9999 || month < 1 || month > 12) {
      throw ArgumentError('invalid statistics period $year-$month');
    }
    final data = await _client.get(
      ApiConstants.financeStatistics,
      queryParams: {'year': '$year', 'month': '$month'},
    );
    final stats = FinanceStatistics.fromJson(
      ApiFields.map(data, 'statistics'),
    );
    // A different period than the one requested is never shown as this one.
    if (stats.year != year || stats.month != month) {
      throw const ApiDataException('period does not match the request');
    }
    return stats;
  }
}
