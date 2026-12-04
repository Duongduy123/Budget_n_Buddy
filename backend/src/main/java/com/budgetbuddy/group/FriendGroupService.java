package com.budgetbuddy.group;

import com.budgetbuddy.auth.UserEntity;
import com.budgetbuddy.auth.UserRepository;
import com.budgetbuddy.event.TripEntity;
import com.budgetbuddy.event.TripRepository;
import com.budgetbuddy.event.TripService;
import com.budgetbuddy.event.dto.TripDto;
import com.budgetbuddy.group.dto.GroupDetailDto;
import com.budgetbuddy.group.dto.GroupMemberDto;
import com.budgetbuddy.group.dto.GroupSummaryDto;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Map;
import java.util.NoSuchElementException;
import java.util.stream.Collectors;

/**
 * Group layer above events. A group holds people; each event (trip) keeps its own
 * budget, members and splits. Creating an event inside a group copies the group's
 * active members into the event. Later group changes do NOT rewrite existing events,
 * because event membership drives money splits.
 */
@Service
public class FriendGroupService {
    private final FriendGroupRepository groupRepository;
    private final FriendGroupMemberRepository memberRepository;
    private final UserRepository userRepository;
    private final TripRepository tripRepository;
    private final TripService tripService;
    /** Optional: "group created" / "added to group" notifications, written in the same transaction. */
    private com.budgetbuddy.notification.ActivityNotifier activity;

    @org.springframework.beans.factory.annotation.Autowired(required = false)
    public void setActivityNotifier(com.budgetbuddy.notification.ActivityNotifier notifier) {
        this.activity = notifier;
    }

    public FriendGroupService(FriendGroupRepository groupRepository,
                              FriendGroupMemberRepository memberRepository,
                              UserRepository userRepository,
                              TripRepository tripRepository,
                              TripService tripService) {
        this.groupRepository = groupRepository;
        this.memberRepository = memberRepository;
        this.userRepository = userRepository;
        this.tripRepository = tripRepository;
        this.tripService = tripService;
    }

    @Transactional(readOnly = true)
    public List<GroupSummaryDto> listGroups(Integer userId) {
        requireUser(userId);
        Map<Integer, Long> eventCounts = tripRepository.findVisibleTripsByUserId(userId).stream()
                .filter(t -> t.getFriendGroupId() != null)
                .collect(Collectors.groupingBy(TripEntity::getFriendGroupId, Collectors.counting()));
        return groupRepository.findVisibleByUserId(userId).stream().map(g -> {
            List<FriendGroupMemberEntity> active = memberRepository.findByFriendGroupIdAndLeftAtIsNull(g.getId());
            String myRole = active.stream().filter(m -> m.getUserId().equals(userId))
                    .map(FriendGroupMemberEntity::getRole).findFirst().orElse("MEMBER");
            return new GroupSummaryDto(g.getId(), g.getName(), g.getCreatedBy(), myRole,
                    active.size(), eventCounts.getOrDefault(g.getId(), 0L).intValue());
        }).toList();
    }

    @Transactional
    public FriendGroupEntity createGroup(Integer userId, String name) {
        requireUser(userId);
        String clean = requireName(name);
        FriendGroupEntity group = groupRepository.save(new FriendGroupEntity(clean, userId));
        memberRepository.save(new FriendGroupMemberEntity(group.getId(), userId, "OWNER", now()));
        if (activity != null) activity.friendGroupCreated(userId, clean);
        return group;
    }

    @Transactional(readOnly = true)
    public GroupDetailDto getGroup(Integer groupId, Integer userId) {
        FriendGroupEntity group = findGroup(groupId);
        FriendGroupMemberEntity me = requireActiveMember(groupId, userId);
        List<GroupMemberDto> members = memberRepository.findByFriendGroupIdAndLeftAtIsNull(groupId).stream()
                .map(this::toMemberDto).toList();
        List<TripDto> events = tripRepository.findVisibleTripsByUserId(userId).stream()
                .filter(t -> groupId.equals(t.getFriendGroupId()))
                .map(tripService::toTripDto).toList();
        return new GroupDetailDto(group.getId(), group.getName(), group.getCreatedBy(), me.getRole(), members, events);
    }

    @Transactional
    public FriendGroupEntity renameGroup(Integer groupId, Integer userId, String name) {
        FriendGroupEntity group = findGroup(groupId);
        requireOwner(groupId, userId);
        group.setName(requireName(name));
        return groupRepository.save(group);
    }

    /** Deleting a group detaches its events (FK ON DELETE SET NULL); no financial data is removed. */
    @Transactional
    public void deleteGroup(Integer groupId, Integer userId) {
        FriendGroupEntity group = findGroup(groupId);
        requireOwner(groupId, userId);
        groupRepository.delete(group);
    }

    @Transactional
    public GroupMemberDto addMember(Integer groupId, Integer actorId, Integer userId, String email) {
        findGroup(groupId);
        requireOwner(groupId, actorId);
        Integer target = userId;
        if (email != null && !email.isBlank()) {
            UserEntity user = userRepository.findByEmailIgnoreCase(email.trim())
                    .orElseThrow(() -> new NoSuchElementException("User not found with email: " + email.trim()));
            if (userId != null && !userId.equals(user.getId())) {
                throw new IllegalArgumentException("Member ID and email refer to different accounts");
            }
            target = user.getId();
        }
        if (target == null) {
            throw new IllegalArgumentException("Either userId or email must be provided");
        }
        if (userRepository.findById(target).filter(u -> u.getDeletedAt() == null).isEmpty()) {
            throw new NoSuchElementException("User not found: " + target);
        }
        var existing = memberRepository.findByFriendGroupIdAndUserId(groupId, target);
        if (existing.isPresent()) {
            FriendGroupMemberEntity m = existing.get();
            if (m.getLeftAt() == null) {
                throw new IllegalStateException("User is already an active member of this group");
            }
            m.setLeftAt(null);
            m.setJoinedAt(now());
            m.setRole("MEMBER");
            FriendGroupMemberEntity saved = memberRepository.save(m);
            syncIntoEvents(groupId, actorId, target);
            return toMemberDto(saved);
        }
        FriendGroupMemberEntity saved = memberRepository.save(new FriendGroupMemberEntity(groupId, target, "MEMBER", now()));
        syncIntoEvents(groupId, actorId, target);
        return toMemberDto(saved);
    }

    /** A person who joins the group joins every open event of the group (all in one transaction). */
    private void syncIntoEvents(Integer groupId, Integer actorId, Integer userId) {
        List<TripEntity> events = tripRepository.findByFriendGroupId(groupId);
        for (TripEntity event : events) {
            tripService.addMemberFromGroup(event.getId(), actorId, userId);
        }
        // One notification for the group (it names how many events came with it), not one per event.
        if (activity != null) {
            String name = groupRepository.findById(groupId).map(FriendGroupEntity::getName).orElse("");
            activity.addedToFriendGroup(userId, actorId, name, events.size());
        }
    }

    /** The owner can remove anyone else; a member can remove themselves (leave). The owner cannot leave. */
    @Transactional
    public void removeMember(Integer groupId, Integer actorId, Integer targetUserId) {
        findGroup(groupId);
        FriendGroupMemberEntity actor = requireActiveMember(groupId, actorId);
        boolean self = actorId.equals(targetUserId);
        if (!self && !"OWNER".equals(actor.getRole())) {
            throw new SecurityException("Only the group OWNER can remove other members");
        }
        FriendGroupMemberEntity target = memberRepository
                .findByFriendGroupIdAndUserIdAndLeftAtIsNull(groupId, targetUserId)
                .orElseThrow(() -> new NoSuchElementException("Member not found in group: " + targetUserId));
        if ("OWNER".equals(target.getRole())) {
            throw new IllegalStateException("The group OWNER cannot be removed or leave the group");
        }
        target.setLeftAt(now());
        memberRepository.save(target);
    }

    /**
     * Creates an event inside the group. The caller becomes the event OWNER and every other
     * active group member is added to the event.
     */
    @Transactional
    public TripDto createEvent(Integer groupId, Integer actorId, String name, LocalDate start, LocalDate end, Long totalLimit) {
        findGroup(groupId);
        requireActiveMember(groupId, actorId);
        TripEntity trip = tripService.createTrip(actorId, name, start, end, totalLimit);
        trip.setFriendGroupId(groupId);
        tripRepository.save(trip);
        for (FriendGroupMemberEntity m : memberRepository.findByFriendGroupIdAndLeftAtIsNull(groupId)) {
            if (!m.getUserId().equals(actorId)) {
                tripService.addMember(trip.getId(), actorId, m.getUserId());
            }
        }
        return tripService.toTripDto(trip);
    }

    // ── helpers ────────────────────────────────────────────────────────────────

    private GroupMemberDto toMemberDto(FriendGroupMemberEntity m) {
        UserEntity u = userRepository.findById(m.getUserId()).orElse(null);
        return new GroupMemberDto(m.getUserId(), u != null ? u.getName() : null, u != null ? u.getEmail() : null,
                m.getRole(), "OWNER".equals(m.getRole()), m.getJoinedAt());
    }

    private FriendGroupEntity findGroup(Integer id) {
        return groupRepository.findById(id).orElseThrow(() -> new NoSuchElementException("Group not found: " + id));
    }

    private FriendGroupMemberEntity requireActiveMember(Integer groupId, Integer userId) {
        if (userId == null) throw new SecurityException("User ID cannot be null");
        return memberRepository.findByFriendGroupIdAndUserIdAndLeftAtIsNull(groupId, userId)
                .orElseThrow(() -> new SecurityException("User is not an active member of this group"));
    }

    private void requireOwner(Integer groupId, Integer userId) {
        if (!"OWNER".equals(requireActiveMember(groupId, userId).getRole())) {
            throw new SecurityException("User is not the OWNER of this group");
        }
    }

    private void requireUser(Integer userId) {
        if (userId == null || !userRepository.existsById(userId)) {
            throw new IllegalArgumentException("User not found or invalid ID: " + userId);
        }
    }

    private static String requireName(String name) {
        if (name == null || name.trim().isEmpty()) throw new IllegalArgumentException("Group name cannot be blank");
        return name.trim();
    }

    private static LocalDateTime now() { return LocalDateTime.now(ZoneOffset.UTC); }
}
