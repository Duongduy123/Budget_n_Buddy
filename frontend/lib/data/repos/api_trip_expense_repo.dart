import '../../core/constants/api_constants.dart';
import '../../core/services/api_client.dart';
import '../../domain/entities/trip_split.dart';
import '../../domain/repos/trip_expense_repo.dart';

/// Talks to `/api/trips/{tripId}/expenses` and `/api/trips/{tripId}/split-summary`.
class ApiTripExpenseRepo implements TripExpenseRepo {
  final ApiClient _client;

  ApiTripExpenseRepo({ApiClient? client}) : _client = client ?? ApiClient();

  static String _base(int tripId) => '${ApiConstants.baseUrl}/trips/$tripId';

  @override
  Future<List<TripExpense>> getExpenses(int tripId) async {
    final list = await _client.get('${_base(tripId)}/expenses') as List<dynamic>;
    return list.map((json) => TripExpense.fromJson(json as Map<String, dynamic>)).toList();
  }

  @override
  Future<TripExpense> addExpense(int tripId, TripExpense expense) async {
    final json = await _client.post('${_base(tripId)}/expenses', body: expense.toJson()) as Map<String, dynamic>;
    return TripExpense.fromJson(json);
  }

  @override
  Future<TripExpense> updateExpense(int tripId, TripExpense expense) async {
    final json = await _client.put('${_base(tripId)}/expenses/${expense.id}', body: expense.toJson()) as Map<String, dynamic>;
    return TripExpense.fromJson(json);
  }

  @override
  Future<void> deleteExpense(int tripId, int expenseId) async {
    await _client.delete('${_base(tripId)}/expenses/$expenseId');
  }

  @override
  Future<SplitSummary> getSplitSummary(int tripId) async {
    final json = await _client.get('${_base(tripId)}/split-summary') as Map<String, dynamic>;
    return SplitSummary.fromJson(json);
  }
}
