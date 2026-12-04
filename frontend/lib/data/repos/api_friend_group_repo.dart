import '../../core/constants/api_constants.dart';
import '../../core/services/api_client.dart';
import '../../domain/entities/trip.dart';
import '../../domain/entities/friend_group.dart';
import '../../domain/repos/friend_group_repo.dart';

/// Talks to the Spring Boot `/api/groups` endpoints.
class ApiFriendGroupRepo implements FriendGroupRepo {
  final ApiClient _client;

  ApiFriendGroupRepo({required this._client});

  static String _formatDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static Map<String, dynamic> _asMap(dynamic data, String what) {
    if (data is Map<String, dynamic>) return data;
    throw Exception('Phản hồi $what không hợp lệ từ server.');
  }

  @override
  Future<List<FriendGroup>> getGroups() async {
    final data = await _client.get(ApiConstants.friendGroups);
    if (data is! List) return const [];
    return data.whereType<Map<String, dynamic>>().map(FriendGroup.fromJson).toList();
  }

  @override
  Future<FriendGroup> getGroup(int id) async {
    if (id <= 0) throw ArgumentError('group id must be a positive integer');
    final data = await _client.get('${ApiConstants.friendGroups}/$id');
    return FriendGroup.fromJson(_asMap(data, 'nhóm'));
  }

  @override
  Future<FriendGroup> createGroup(String name) async {
    final data = await _client.post(ApiConstants.friendGroups, body: {'name': name.trim()});
    return FriendGroup.fromJson(_asMap(data, 'tạo nhóm'));
  }

  @override
  Future<FriendGroup> renameGroup(int id, String name) async {
    final data = await _client.put('${ApiConstants.friendGroups}/$id', body: {'name': name.trim()});
    return FriendGroup.fromJson(_asMap(data, 'đổi tên nhóm'));
  }

  @override
  Future<void> deleteGroup(int id) async {
    await _client.delete('${ApiConstants.friendGroups}/$id');
  }

  @override
  Future<void> addMember(int groupId, String email) async {
    final clean = email.trim();
    if (clean.isEmpty) throw ArgumentError('Email là bắt buộc.');
    await _client.post('${ApiConstants.friendGroups}/$groupId/members', body: {'email': clean});
  }

  @override
  Future<void> removeMember(int groupId, int userId) async {
    await _client.delete('${ApiConstants.friendGroups}/$groupId/members/$userId');
  }

  @override
  Future<Trip> createEvent(int groupId, Trip trip) async {
    final end = trip.endDate;
    if (end == null) throw ArgumentError('Ngày kết thúc (endDate) là bắt buộc.');
    if (end.isBefore(trip.startDate)) {
      throw ArgumentError('Ngày kết thúc không thể trước ngày bắt đầu.');
    }
    final data = await _client.post(
      '${ApiConstants.friendGroups}/$groupId/events',
      body: {
        'name': trip.name,
        'startDate': _formatDate(trip.startDate),
        'endDate': _formatDate(end),
        if (trip.budgetLimit != null) 'totalLimit': trip.budgetLimit,
      },
    );
    return Trip.fromJson(_asMap(data, 'tạo sự kiện'));
  }
}
