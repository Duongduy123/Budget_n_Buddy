import '../entities/trip.dart';
import '../entities/friend_group.dart';

abstract class FriendGroupRepo {
  /// Groups the current user belongs to (counts only, no members/events).
  Future<List<FriendGroup>> getGroups();

  /// Full group: members and the events the user can see.
  Future<FriendGroup> getGroup(int id);

  Future<FriendGroup> createGroup(String name);

  Future<FriendGroup> renameGroup(int id, String name);

  Future<void> deleteGroup(int id);

  /// Adds an existing account to the group by email.
  Future<void> addMember(int groupId, String email);

  Future<void> removeMember(int groupId, int userId);

  /// Creates an event inside the group; the backend copies the group's members into it.
  Future<Trip> createEvent(int groupId, Trip trip);
}
