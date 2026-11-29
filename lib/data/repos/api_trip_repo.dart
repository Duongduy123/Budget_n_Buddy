import '../../core/constants/api_constants.dart';
import '../../core/services/api_client.dart';
import '../../domain/entities/budget.dart';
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
    if (val is int && val > 0) {
      return val;
    }
    throw FormatException('$fieldName must be a positive integer, got ${val.runtimeType} ($val)');
  }

  static int _parseStrictNonNegativeInt(dynamic val, String fieldName) {
    if (val is int && val >= 0) {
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
    final data = await _client.get(ApiConstants.trips);
    if (data is List) {
      final futures = data.map((item) async {
        final tripJson = item as Map<String, dynamic>;
        final tripId = _parseStrictPositiveInt(tripJson['id'], 'Trip id');

        int? budgetLimit;
        // Use embedded totalLimit if provided by backend (eliminates N+1 waterfall)
        if (tripJson.containsKey('totalLimit') && tripJson['totalLimit'] != null) {
          budgetLimit = _parseStrictPositiveInt(tripJson['totalLimit'], 'totalLimit');
        } else {
          final budgetData = await _client.get('${ApiConstants.trips}/$tripId/budget');
          if (budgetData != null && budgetData is Map<String, dynamic>) {
            final lim = budgetData['totalLimit'];
            if (lim != null) {
              budgetLimit = _parseStrictPositiveInt(lim, 'totalLimit');
            }
          }
        }

        List<TripMember> members = const [];
        // Use embedded members if provided by backend (eliminates N+1 waterfall)
        if (tripJson.containsKey('members') && tripJson['members'] is List) {
          members = (tripJson['members'] as List)
              .whereType<Map<String, dynamic>>()
              .map((m) => TripMember.fromJson(m))
              .toList();
        } else {
          final membersData = await _client.get('${ApiConstants.trips}/$tripId/members');
          if (membersData is List) {
            members = membersData
                .whereType<Map<String, dynamic>>()
                .map((m) => TripMember.fromJson(m))
                .toList();
          }
        }

        return Trip.fromJson(
          tripJson,
          budgetLimit: budgetLimit,
          members: members,
        );
      });

      final trips = await Future.wait(futures);
      return trips..sort((a, b) => b.startDate.compareTo(a.startDate));
    }
    return [];
  }

  @override
  Future<Trip?> getTripById(int id) async {
    if (id <= 0) {
      throw ArgumentError('id must be a positive integer');
    }
    try {
      final data = await _client.get('${ApiConstants.trips}/$id');
      if (data == null || data is! Map<String, dynamic>) {
        return null;
      }

      int? budgetLimit;
      final budgetData = await _client.get('${ApiConstants.trips}/$id/budget');
      if (budgetData != null && budgetData is Map<String, dynamic>) {
        final lim = budgetData['totalLimit'];
        if (lim != null) {
          budgetLimit = _parseStrictPositiveInt(lim, 'totalLimit');
        }
      }

      List<TripMember> members = const [];
      final membersData = await _client.get('${ApiConstants.trips}/$id/members');
      if (membersData is List) {
        members = membersData
            .whereType<Map<String, dynamic>>()
            .map((m) => TripMember.fromJson(m))
            .toList();
      }

      return Trip.fromJson(
        data,
        budgetLimit: budgetLimit,
        members: members,
      );
    } catch (e) {
      if (e.toString().contains('404')) {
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

    final body = <String, dynamic>{
      'name': trip.name,
      'startDate': _formatDate(trip.startDate),
      'endDate': _formatDate(trip.endDate!),
      if (trip.budgetLimit != null) 'totalLimit': trip.budgetLimit,
    };

    final data = await _client.post(ApiConstants.trips, body: body);
    if (data != null && data is Map<String, dynamic>) {
      final tripId = _parseStrictPositiveInt(data['id'], 'Trip id');

      List<TripMember> members = const [];
      try {
        final membersData = await _client.get('${ApiConstants.trips}/$tripId/members');
        if (membersData is List) {
          members = membersData
              .whereType<Map<String, dynamic>>()
              .map((m) => TripMember.fromJson(m))
              .toList();
        }
      } catch (_) {
        members = trip.members;
      }

      return Trip.fromJson(
        data,
        budgetLimit: trip.budgetLimit,
        members: members,
      );
    }
    throw Exception('Không nhận được phản hồi tạo chuyến đi từ server.');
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

    final body = <String, dynamic>{
      'name': trip.name,
      'startDate': _formatDate(trip.startDate),
      'endDate': _formatDate(trip.endDate!),
    };

    final data = await _client.put('${ApiConstants.trips}/${trip.id}', body: body);
    if (data != null && data is Map<String, dynamic>) {
      // Explicitly support updating budget limit, including switching to tracking-only (totalLimit: null)
      try {
        await updateBudgetLimit(trip.id!, trip.budgetLimit);
      } catch (e) {
        // Fetch actual persisted budget from backend to avoid presenting stale/falsified authoritative data
        int? persistedLimit;
        try {
          final budgetData = await _client.get('${ApiConstants.trips}/${trip.id}/budget');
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

      return Trip.fromJson(
        data,
        budgetLimit: trip.budgetLimit,
        members: trip.members,
      );
    }
    throw Exception('Không thể cập nhật chuyến đi trên server.');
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
  Future<void> removeMember(int tripId, int userId) async {
    if (tripId <= 0) throw ArgumentError('tripId must be a positive integer');
    if (userId <= 0) throw ArgumentError('userId must be a positive integer');
    await _client.delete('${ApiConstants.trips}/$tripId/members/$userId');
  }

  @override
  Future<void> updateBudgetLimit(int tripId, int? totalLimit) async {
    if (tripId <= 0) throw ArgumentError('tripId must be a positive integer');
    if (totalLimit != null && totalLimit <= 0) {
      throw ArgumentError('totalLimit must be positive if specified');
    }
    await _client.put(
      '${ApiConstants.trips}/$tripId/budget',
      body: {'totalLimit': totalLimit},
    );
  }

  @override
  Future<List<CategoryBudgetLimit>> getGroupCategoryLimits(int tripId) async {
    if (tripId <= 0) throw ArgumentError('tripId must be a positive integer');
    final data = await _client.get('${ApiConstants.trips}/$tripId/budget/categories');
    if (data is List) {
      return data.map((item) {
        final m = item as Map<String, dynamic>;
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
    return [];
  }

  @override
  Future<void> setGroupCategoryLimit(int tripId, int categoryId, int limit) async {
    if (tripId <= 0) throw ArgumentError('tripId must be a positive integer');
    if (categoryId <= 0) throw ArgumentError('categoryId must be a positive integer');
    if (limit < 0) throw ArgumentError('limit must be non-negative');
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
    final data = await _client.get('${ApiConstants.trips}/$tripId/members');
    if (data is List) {
      return data
          .whereType<Map<String, dynamic>>()
          .map((m) => TripMember.fromJson(m))
          .toList();
    }
    return [];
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
    final data = await _client.get(ApiConstants.eventTransactions(tripId));
    if (data is List) {
      return data
          .whereType<Map<String, dynamic>>()
          .map(Transaction.fromJson)
          .toList();
    }
    return const [];
  }

  @override
  Future<List<EventMemberSummary>?> getMemberSummaries(int tripId) async {
    if (tripId <= 0) throw ArgumentError('tripId must be a positive integer');
    final data = await _client.get(ApiConstants.eventMemberSummary(tripId));
    if (data is List) {
      return data
          .whereType<Map<String, dynamic>>()
          .map(EventMemberSummary.fromJson)
          .toList();
    }
    return const [];
  }
}
