import '../../core/constants/api_constants.dart';
import '../../core/services/api_client.dart';
import '../../core/utils/api_fields.dart';
import '../../core/utils/vnd_amount.dart';
import '../../domain/entities/budget.dart';
import '../../domain/entities/expense_allocation.dart';
import '../../domain/entities/transaction.dart';
import '../../domain/entities/trip.dart';
import '../../domain/repos/trip_repo.dart';

/// Production-ready API-backed implementation of TripRepo.
/// Connects to the Spring Boot Java Backend with real data (no silent mock fallback).
class ApiTripRepo implements TripRepo {
  final ApiClient _client;

  ApiTripRepo({ApiClient? client}) : _client = client ?? ApiClient();

  static String _formatDate(DateTime dt) =>
      '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  static int _parseStrictPositiveInt(dynamic val, String fieldName) {
    if (val is int && val > 0 && val <= VndAmount.maxSafe) {
      return val;
    }
    throw FormatException('$fieldName must be a positive integer, got ${val.runtimeType} ($val)');
  }

  static int _parseStrictNonNegativeInt(dynamic val, String fieldName) {
    if (val is int && val >= 0 && val <= VndAmount.maxSafe) {
      return val;
    }
    throw FormatException('$fieldName must be a non-negative integer, got ${val.runtimeType} ($val)');
  }

  static int? _parseStrictNullablePositiveInt(dynamic val, String fieldName) {
    if (val == null) return null;
    return _parseStrictPositiveInt(val, fieldName);
  }

  @override
  Future<List<Trip>> getTrips(int userId) async {
    final data = await _client.get(ApiConstants.trips, financial: true);
    {
      final futures = ApiFields.mapList(data, 'events').map((tripJson) async {
        final tripId = _parseStrictPositiveInt(tripJson['id'], 'Trip id');

        int? budgetLimit;
        // Use embedded totalLimit if provided by backend (eliminates N+1 waterfall)
        if (tripJson.containsKey('totalLimit') && tripJson['totalLimit'] != null) {
          budgetLimit = _parseStrictPositiveInt(tripJson['totalLimit'], 'totalLimit');
        } else {
          final budgetData = await _client.get('${ApiConstants.trips}/$tripId/budget', financial: true);
          if (budgetData != null) {
            final lim = ApiFields.map(budgetData, 'event budget')['totalLimit'];
            if (lim != null) {
              budgetLimit = _parseStrictPositiveInt(lim, 'totalLimit');
            }
          }
        }

        List<TripMember> members = const [];
        // Use embedded members if provided by backend (eliminates N+1 waterfall)
        if (tripJson.containsKey('members') && tripJson['members'] is List) {
          members = ApiFields.mapList(tripJson['members'], 'members')
              .map((m) => TripMember.fromJson(m))
              .toList();
        } else {
          final membersData = await _client.get('${ApiConstants.trips}/$tripId/members', financial: true);
          members = ApiFields.mapList(membersData, 'members')
              .map((m) => TripMember.fromJson(m))
              .toList();
        }

        return Trip.fromJson(
          tripJson,
          budgetLimit: budgetLimit,
          budgetLimitOverride: true,
          members: members,
        );
      });

      final trips = await Future.wait(futures);
      return trips..sort((a, b) => b.startDate.compareTo(a.startDate));
    }
  }

  @override
  Future<Trip?> getTripById(int id) async {
    if (id <= 0) {
      throw ArgumentError('id must be a positive integer');
    }
    try {
      final raw = await _client.get('${ApiConstants.trips}/$id', financial: true);
      // 204 is the only documented absence; a malformed 2xx is a data error.
      if (raw == null) return null;
      final data = ApiFields.map(raw, 'event');
      if (ApiFields.id(data, 'id') != id) {
        throw const ApiDataException(
          'event id in the response does not match the requested event',
        );
      }

      // A budget answer, when present, must be an object; a null totalLimit
      // is the documented tracking-only state, a malformed shape is an error.
      int? budgetLimit;
      final budgetData = await _client.get('${ApiConstants.trips}/$id/budget', financial: true);
      if (budgetData != null) {
        final lim = ApiFields.map(budgetData, 'event budget')['totalLimit'];
        if (lim != null) {
          budgetLimit = _parseStrictPositiveInt(lim, 'totalLimit');
        }
      }

      final membersData = await _client.get('${ApiConstants.trips}/$id/members', financial: true);
      final members = ApiFields.mapList(membersData, 'members')
          .map((m) => TripMember.fromJson(m))
          .toList();

      return Trip.fromJson(
        data,
        budgetLimit: budgetLimit,
        budgetLimitOverride: true,
        members: members,
      );
    } catch (e) {
      if (e is! ApiDataException && e.toString().contains('404')) {
        return null;
      }
      rethrow;
    }
  }

  @override
  Future<Trip> addTrip(Trip trip) async {
    if (trip.endDate == null) {
      throw ArgumentError('Ngày kết thúc (endDate) là bắt buộc.');
    }
    if (trip.endDate!.isBefore(trip.startDate)) {
      throw ArgumentError('Ngày kết thúc không thể trước ngày bắt đầu.');
    }

    // Exact whole-VND bound before any request (documented null = no limit).
    final limit = trip.budgetLimit;
    if (limit != null) VndAmount.requireValid(limit, name: 'budgetLimit');

    final body = <String, dynamic>{
      'name': trip.name,
      'startDate': _formatDate(trip.startDate),
      'endDate': _formatDate(trip.endDate!),
      if (trip.budgetLimit != null) 'totalLimit': trip.budgetLimit,
    };

    final data = await _client.post(ApiConstants.trips, body: body, financial: true);
    // The event is created once the 2xx arrives: from here on a malformed body
    // is an UNKNOWN write outcome, never a definite failure.
    final created = ApiFields.decodeWrite(() {
      final json = ApiFields.map(data, 'event', write: true);
      _parseStrictPositiveInt(json['id'], 'Trip id');
      return json;
    });
    final tripId = created['id'] as int;

    // Members are the server's, never the submitted ones. A failed follow-up
    // read does not undo the confirmed creation: the list is then unknown
    // (empty), not substituted from the request.
    var members = const <TripMember>[];
    try {
      final membersData = await _client.get('${ApiConstants.trips}/$tripId/members', financial: true);
      members = ApiFields.mapList(membersData, 'members')
          .map((m) => TripMember.fromJson(m))
          .toList();
    } catch (_) {
      members = const [];
    }

    return ApiFields.decodeWrite(
      () => Trip.fromJson(
        created,
        // The submitted limit is used ONLY when the response omits the field
        // entirely; any present response value is validated and authoritative.
        budgetLimit:
            (created.containsKey('totalLimit') || created.containsKey('budgetLimit'))
            ? null
            : trip.budgetLimit,
        members: members,
      ),
    );
  }

  @override
  Future<Trip> updateTrip(Trip trip) async {
    if (trip.id == null || trip.id! <= 0) {
      throw ArgumentError('Trip ID hợp lệ (> 0) là bắt buộc khi cập nhật.');
    }
    if (trip.endDate == null) {
      throw ArgumentError('Ngày kết thúc (endDate) là bắt buộc.');
    }
    if (trip.endDate!.isBefore(trip.startDate)) {
      throw ArgumentError('Ngày kết thúc không thể trước ngày bắt đầu.');
    }
    // Validate before the first request: the budget-limit step runs AFTER the
    // trip PUT commits, so a late rejection would leave a partial update.
    final newLimit = trip.budgetLimit;
    if (newLimit != null) VndAmount.requireValid(newLimit, name: 'budgetLimit');

    final body = <String, dynamic>{
      'name': trip.name,
      'startDate': _formatDate(trip.startDate),
      'endDate': _formatDate(trip.endDate!),
    };

    final data = await _client.put('${ApiConstants.trips}/${trip.id}', body: body, financial: true);
    {
      final tripJson = ApiFields.decodeWrite(() => ApiFields.map(data, 'event', write: true));
      // Validate the whole PUT response BEFORE any subsequent mutation.
      // Identity first: a missing/invalid ID or one belonging to another event
      // is an unknown write outcome; the budget PUT below is then not sent.
      ApiFields.decodeWrite(() {
        final returnedId = ApiFields.id(tripJson, 'id', write: true);
        if (returnedId != trip.id) {
          throw const ApiDataException(
            'event id in the response does not match the updated event',
            writeOutcomeUnknown: true,
          );
        }
        Trip.fromJson(tripJson, members: trip.members);
      });
      // Explicitly support updating budget limit, including switching to tracking-only (totalLimit: null)
      try {
        await updateBudgetLimit(trip.id!, trip.budgetLimit);
      } catch (e) {
        // Fetch actual persisted budget from backend to avoid presenting stale/falsified authoritative data
        int? persistedLimit;
        try {
          final budgetData = await _client.get('${ApiConstants.trips}/${trip.id}/budget', financial: true);
          if (budgetData is Map<String, dynamic>) {
            final lim = budgetData['totalLimit'];
            if (lim != null) {
              persistedLimit = _parseStrictPositiveInt(lim, 'totalLimit');
            }
          }
        } catch (_) {}

        throw Exception(
          'Cập nhật thông tin chuyến đi thành công nhưng cập nhật ngân sách thất bại: $e. '
          'Hạn mức hiện tại trên hệ thống: ${persistedLimit ?? "không giới hạn"}.',
        );
      }

      return ApiFields.decodeWrite(
        () => Trip.fromJson(
          tripJson,
          budgetLimit: trip.budgetLimit, // confirmed by the budget PUT above
          budgetLimitOverride: true,
          members: trip.members,
        ),
      );
    }
  }

  @override
  Future<void> deleteTrip(int id) async {
    if (id <= 0) throw ArgumentError('id must be a positive integer');
    await _client.delete('${ApiConstants.trips}/$id');
  }

  @override
  Future<void> addMember(int tripId, TripMember member) async {
    if (tripId <= 0) throw ArgumentError('tripId must be a positive integer');
    if (member.userId <= 0) throw ArgumentError('member.userId must be a positive integer');
    await _client.post(
      '${ApiConstants.trips}/$tripId/members',
      body: {'userId': member.userId},
    );
  }

  @override
  Future<void> addMemberByEmail(int tripId, String email) async {
    if (tripId <= 0) throw ArgumentError('tripId must be a positive integer');
    final clean = email.trim();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(clean)) {
      throw ArgumentError.value(email, 'email', 'must be a valid email address');
    }
    // The server resolves the account; the response is not used as membership
    // evidence (authoritative members are reloaded by the caller).
    await _client.post(
      '${ApiConstants.trips}/$tripId/members',
      body: {'email': clean},
    );
  }

  @override
  Future<void> removeMember(int tripId, int userId) async {
    if (tripId <= 0) throw ArgumentError('tripId must be a positive integer');
    if (userId <= 0) throw ArgumentError('userId must be a positive integer');
    await _client.delete('${ApiConstants.trips}/$tripId/members/$userId');
  }

  @override
  Future<void> updateBudgetLimit(int tripId, int? totalLimit) async {
    if (tripId <= 0) throw ArgumentError('tripId must be a positive integer');
    if (totalLimit != null) {
      VndAmount.requireValid(totalLimit, name: 'totalLimit');
    }
    await _client.put(
      '${ApiConstants.trips}/$tripId/budget',
      body: {'totalLimit': totalLimit},
    );
  }

  @override
  Future<List<CategoryBudgetLimit>> getGroupCategoryLimits(int tripId) async {
    if (tripId <= 0) throw ArgumentError('tripId must be a positive integer');
    final data = await _client.get('${ApiConstants.trips}/$tripId/budget/categories', financial: true);
    return ApiFields.mapList(data, 'category limits').map((m) {
      final budgetId = _parseStrictNullablePositiveInt(m['groupBudgetId'], 'groupBudgetId');
      final categoryId = _parseStrictPositiveInt(m['categoryId'], 'categoryId');
      final limit = _parseStrictNonNegativeInt(m['limit'], 'limit');
      return CategoryBudgetLimit(
        budgetId: budgetId,
        categoryId: categoryId,
        limit: limit,
      );
    }).toList();
  }

  @override
  Future<void> setGroupCategoryLimit(int tripId, int categoryId, int limit) async {
    if (tripId <= 0) throw ArgumentError('tripId must be a positive integer');
    if (categoryId <= 0) throw ArgumentError('categoryId must be a positive integer');
    // Submitted limits are positive: the backend rejects zero. (A historical
    // zero in a RESPONSE is still readable; it is just never submitted.)
    VndAmount.requireValid(limit, name: 'limit');
    await _client.put(
      '${ApiConstants.trips}/$tripId/budget/categories/$categoryId',
      body: {'limit': limit},
    );
  }

  @override
  Future<void> deleteGroupCategoryLimit(int tripId, int categoryId) async {
    if (tripId <= 0) throw ArgumentError('tripId must be a positive integer');
    if (categoryId <= 0) throw ArgumentError('categoryId must be a positive integer');
    await _client.delete('${ApiConstants.trips}/$tripId/budget/categories/$categoryId');
  }

  @override
  Future<List<TripMember>> getMembers(int tripId) async {
    if (tripId <= 0) throw ArgumentError('tripId must be a positive integer');
    final data = await _client.get('${ApiConstants.trips}/$tripId/members', financial: true);
    return ApiFields.mapList(data, 'members').map((m) => TripMember.fromJson(m)).toList();
  }

  @override
  Future<void> attachTransaction(int tripId, int transactionId) async {
    if (tripId <= 0) throw ArgumentError('tripId must be a positive integer');
    if (transactionId <= 0) throw ArgumentError('transactionId must be a positive integer');
    await _client.post('${ApiConstants.trips}/$tripId/transactions/$transactionId');
  }

  @override
  Future<void> detachTransaction(int tripId, int transactionId) async {
    if (tripId <= 0) throw ArgumentError('tripId must be a positive integer');
    if (transactionId <= 0) throw ArgumentError('transactionId must be a positive integer');
    await _client.delete('${ApiConstants.trips}/$tripId/transactions/$transactionId');
  }

  @override
  Future<void> leaveTrip(int tripId) async {
    if (tripId <= 0) throw ArgumentError('tripId must be a positive integer');
    await _client.post('${ApiConstants.trips}/$tripId/leave');
  }

  @override
  Future<List<Transaction>?> getEventTransactions(int tripId) async {
    if (tripId <= 0) throw ArgumentError('tripId must be a positive integer');
    final data = await _client.get(ApiConstants.eventTransactions(tripId), financial: true);
    return ApiFields.mapList(data, 'event transactions')
        .map(Transaction.fromJson)
        .toList();
  }

  @override
  Future<List<ExpenseSplitShare>?> getTransactionSplits(
    int groupBudgetId,
    int transactionId,
  ) async {
    if (groupBudgetId <= 0 || transactionId <= 0) {
      throw ArgumentError('ids must be positive integers');
    }
    final data = await _client.get(
      ApiConstants.groupTransactionSplits(groupBudgetId, transactionId),
      financial: true,
    );
    return [
      for (final j in ApiFields.mapList(data, 'splits'))
        ExpenseSplitShare(
          userId: ApiFields.id(j, 'userId'),
          shareAmount: ApiFields.money(j, 'shareAmount'),
          settled: j['settled'] == true,
        ),
    ];
  }

  @override
  Future<EventSummary?> getEventSummary(int groupBudgetId) async {
    if (groupBudgetId <= 0) {
      throw ArgumentError('groupBudgetId must be a positive integer');
    }
    final data = await _client.get(
      ApiConstants.groupBudgetSummary(groupBudgetId),
      financial: true,
    );
    return EventSummary.fromJson(ApiFields.map(data, 'event summary'));
  }

  @override
  Future<List<EventMemberSummary>?> getMemberSummaries(int tripId) async {
    if (tripId <= 0) throw ArgumentError('tripId must be a positive integer');
    final data = await _client.get(ApiConstants.eventMemberSummary(tripId), financial: true);
    return ApiFields.mapList(data, 'member summaries')
        .map(EventMemberSummary.fromJson)
        .toList();
  }
}
