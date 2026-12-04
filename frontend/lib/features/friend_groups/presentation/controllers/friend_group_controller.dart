import 'package:flutter/foundation.dart';

import '../../../../domain/entities/trip.dart';
import '../../../../domain/entities/friend_group.dart';
import '../../../../domain/repos/friend_group_repo.dart';

class FriendGroupController extends ChangeNotifier {
  final FriendGroupRepo _repo;

  FriendGroupController(this._repo);

  List<FriendGroup> _groups = [];
  FriendGroup? _current;
  bool _isLoading = false;
  bool _isLoaded = false;
  bool _isBusy = false;
  String? _errorMessage;
  int _requestId = 0;

  List<FriendGroup> get groups => List.unmodifiable(_groups);
  FriendGroup? get current => _current;
  bool get isLoading => _isLoading;
  bool get isLoaded => _isLoaded;
  bool get isBusy => _isBusy;
  String? get errorMessage => _errorMessage;

  /// Turns "API Error [403]: {"message":"..."}" into a readable sentence.
  static String friendlyError(Object e, {String fallback = 'Đã xảy ra lỗi. Vui lòng thử lại.'}) {
    final text = e.toString();
    final m = RegExp(r'"message"\s*:\s*"([^"]+)"').firstMatch(text);
    if (m != null) {
      final msg = m.group(1)!;
      if (msg.startsWith('User not found with email')) {
        return 'Không tìm thấy tài khoản với email này.';
      }
      if (msg.contains('already an active member')) {
        return 'Người này đã ở trong nhóm.';
      }
      if (msg.contains('not the OWNER') || msg.contains('Only the group OWNER')) {
        return 'Chỉ trưởng nhóm mới được thực hiện thao tác này.';
      }
      return msg;
    }
    if (e is ArgumentError && e.message != null) return e.message.toString();
    return fallback;
  }

  Future<void> load({bool force = false}) async {
    if (_isLoading) return;
    if (!force && _isLoaded) return;
    _isLoading = true;
    _errorMessage = null;
    final id = ++_requestId;
    notifyListeners();
    try {
      final fetched = await _repo.getGroups();
      if (id != _requestId) return;
      _groups = fetched;
      _isLoaded = true;
    } catch (e) {
      if (id != _requestId) return;
      _errorMessage = friendlyError(e, fallback: 'Không thể tải danh sách nhóm.');
    } finally {
      if (id == _requestId) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadGroup(int groupId) async {
    _isLoading = true;
    _errorMessage = null;
    if (_current?.id != groupId) _current = null;
    notifyListeners();
    try {
      _current = await _repo.getGroup(groupId);
    } catch (e) {
      _errorMessage = friendlyError(e, fallback: 'Không thể tải nhóm.');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Runs a mutation; returns null on success or a readable error message.
  Future<String?> _run(Future<void> Function() action, {int? reloadGroupId, bool reloadList = true}) async {
    if (_isBusy) return 'Đang xử lý, vui lòng đợi.';
    _isBusy = true;
    notifyListeners();
    try {
      await action();
      if (reloadGroupId != null) _current = await _repo.getGroup(reloadGroupId);
      if (reloadList) _groups = await _repo.getGroups();
      return null;
    } catch (e) {
      return friendlyError(e);
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<String?> createGroup(String name) =>
      _run(() async {
        if (name.trim().isEmpty) throw ArgumentError('Tên nhóm không được để trống.');
        await _repo.createGroup(name);
      });

  Future<String?> renameGroup(int groupId, String name) =>
      _run(() async {
        if (name.trim().isEmpty) throw ArgumentError('Tên nhóm không được để trống.');
        await _repo.renameGroup(groupId, name);
      }, reloadGroupId: groupId);

  Future<String?> deleteGroup(int groupId) => _run(() async {
        await _repo.deleteGroup(groupId);
        _current = null;
      });

  Future<String?> addMember(int groupId, String email) =>
      _run(() => _repo.addMember(groupId, email), reloadGroupId: groupId);

  Future<String?> removeMember(int groupId, int userId) =>
      _run(() => _repo.removeMember(groupId, userId), reloadGroupId: groupId);

  /// Leaves the group (removes the current user). Caller passes its own id.
  Future<String?> leaveGroup(int groupId, int myUserId) => _run(() async {
        await _repo.removeMember(groupId, myUserId);
        _current = null;
      });

  Future<String?> createEvent(int groupId, Trip trip) =>
      _run(() async {
        await _repo.createEvent(groupId, trip);
      }, reloadGroupId: groupId);

  void clear() {
    ++_requestId;
    _groups = [];
    _current = null;
    _isLoaded = false;
    _isLoading = false;
    _isBusy = false;
    _errorMessage = null;
    notifyListeners();
  }
}
