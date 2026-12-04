package com.budgetbuddy.group;

import com.budgetbuddy.auth.UserEntity;
import com.budgetbuddy.auth.UserRepository;
import com.budgetbuddy.event.TripEntity;
import com.budgetbuddy.event.TripRepository;
import com.budgetbuddy.event.TripService;
import com.budgetbuddy.event.dto.TripDto;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.List;
import java.util.NoSuchElementException;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

class FriendGroupServiceTest {
    private FriendGroupRepository groups;
    private FriendGroupMemberRepository members;
    private UserRepository users;
    private TripRepository trips;
    private TripService tripService;
    private FriendGroupService service;

    private static final int GROUP = 10;

    @BeforeEach
    void setUp() {
        groups = mock(FriendGroupRepository.class);
        members = mock(FriendGroupMemberRepository.class);
        users = mock(UserRepository.class);
        trips = mock(TripRepository.class);
        tripService = mock(TripService.class);
        service = new FriendGroupService(groups, members, users, trips, tripService);

        FriendGroupEntity g = new FriendGroupEntity("Hội bạn", 1);
        when(groups.findById(GROUP)).thenReturn(Optional.of(g));
        // user 1 = OWNER, user 2 = MEMBER, user 3 = not in the group
        when(members.findByFriendGroupIdAndUserIdAndLeftAtIsNull(GROUP, 1))
                .thenReturn(Optional.of(member(1, "OWNER")));
        when(members.findByFriendGroupIdAndUserIdAndLeftAtIsNull(GROUP, 2))
                .thenReturn(Optional.of(member(2, "MEMBER")));
        when(members.findByFriendGroupIdAndUserIdAndLeftAtIsNull(GROUP, 3)).thenReturn(Optional.empty());
        when(members.save(any())).thenAnswer(i -> i.getArgument(0));
        when(users.existsById(anyInt())).thenReturn(true);
    }

    private static FriendGroupMemberEntity member(int userId, String role) {
        return new FriendGroupMemberEntity(GROUP, userId, role, LocalDateTime.now());
    }

    private static UserEntity user(int id, String email) {
        return new UserEntity(id, "User" + id, email, "x");
    }

    @Test
    @DisplayName("createGroup makes the creator the OWNER")
    void createGroupAddsOwner() {
        when(groups.save(any())).thenAnswer(i -> i.getArgument(0));
        service.createGroup(1, "  Nhóm mới ");
        var captor = org.mockito.ArgumentCaptor.forClass(FriendGroupMemberEntity.class);
        verify(members).save(captor.capture());
        assertEquals("OWNER", captor.getValue().getRole());
        assertEquals(1, captor.getValue().getUserId());
    }

    @Test
    @DisplayName("blank group name is rejected")
    void blankNameRejected() {
        assertThrows(IllegalArgumentException.class, () -> service.createGroup(1, "   "));
    }

    @Test
    @DisplayName("only the OWNER can add members; a MEMBER gets SecurityException")
    void onlyOwnerAddsMembers() {
        assertThrows(SecurityException.class, () -> service.addMember(GROUP, 2, null, "x@y.z"));
        assertThrows(SecurityException.class, () -> service.addMember(GROUP, 3, null, "x@y.z"));
    }

    @Test
    @DisplayName("add by email resolves the account and saves a MEMBER")
    void addByEmail() {
        when(users.findByEmailIgnoreCase("new@x.com")).thenReturn(Optional.of(user(5, "new@x.com")));
        when(users.findById(5)).thenReturn(Optional.of(user(5, "new@x.com")));
        when(members.findByFriendGroupIdAndUserId(GROUP, 5)).thenReturn(Optional.empty());

        var dto = service.addMember(GROUP, 1, null, "new@x.com");
        assertEquals(5, dto.userId());
        assertEquals("MEMBER", dto.role());
    }

    @Test
    @DisplayName("a person added to the group is also added to every event of the group")
    void addMemberSyncsIntoEvents() {
        when(users.findByEmailIgnoreCase("new@x.com")).thenReturn(Optional.of(user(5, "new@x.com")));
        when(users.findById(5)).thenReturn(Optional.of(user(5, "new@x.com")));
        when(members.findByFriendGroupIdAndUserId(GROUP, 5)).thenReturn(Optional.empty());
        TripEntity e1 = new TripEntity("A", 1, LocalDate.now(), LocalDate.now(), 70);
        e1.setId(21);
        TripEntity e2 = new TripEntity("B", 2, LocalDate.now(), LocalDate.now(), 71);
        e2.setId(22);
        when(trips.findByFriendGroupId(GROUP)).thenReturn(List.of(e1, e2));

        service.addMember(GROUP, 1, null, "new@x.com");

        verify(tripService).addMemberFromGroup(21, 1, 5);
        verify(tripService).addMemberFromGroup(22, 1, 5);
    }

    @Test
    @DisplayName("unknown email gives NoSuchElementException, duplicate gives IllegalStateException")
    void addErrors() {
        when(users.findByEmailIgnoreCase("none@x.com")).thenReturn(Optional.empty());
        assertThrows(NoSuchElementException.class, () -> service.addMember(GROUP, 1, null, "none@x.com"));

        when(users.findByEmailIgnoreCase("dup@x.com")).thenReturn(Optional.of(user(2, "dup@x.com")));
        when(users.findById(2)).thenReturn(Optional.of(user(2, "dup@x.com")));
        when(members.findByFriendGroupIdAndUserId(GROUP, 2)).thenReturn(Optional.of(member(2, "MEMBER")));
        assertThrows(IllegalStateException.class, () -> service.addMember(GROUP, 1, null, "dup@x.com"));
    }

    @Test
    @DisplayName("a member can leave, the owner cannot, a member cannot remove others")
    void leaveRules() {
        service.removeMember(GROUP, 2, 2);
        verify(members).save(argThat(m -> m.getUserId() == 2 && m.getLeftAt() != null));

        assertThrows(IllegalStateException.class, () -> service.removeMember(GROUP, 1, 1));
        assertThrows(SecurityException.class, () -> service.removeMember(GROUP, 2, 1));
    }

    @Test
    @DisplayName("non-members cannot read the group")
    void nonMemberCannotRead() {
        assertThrows(SecurityException.class, () -> service.getGroup(GROUP, 3));
    }

    @Test
    @DisplayName("createEvent tags the trip with the group and copies the other active members into it")
    void createEventCopiesMembers() {
        TripEntity trip = new TripEntity("Đà Lạt", 1, LocalDate.of(2026, 12, 8), LocalDate.of(2026, 12, 11), 77);
        trip.setId(9);
        when(tripService.createTrip(eq(1), eq("Đà Lạt"), any(), any(), eq(500000L))).thenReturn(trip);
        when(members.findByFriendGroupIdAndLeftAtIsNull(GROUP))
                .thenReturn(List.of(member(1, "OWNER"), member(2, "MEMBER")));
        when(tripService.toTripDto(trip)).thenAnswer(i -> TripDto.fromEntity(trip));

        TripDto dto = service.createEvent(GROUP, 1, "Đà Lạt", LocalDate.of(2026, 12, 8), LocalDate.of(2026, 12, 11), 500000L);

        assertEquals(GROUP, trip.getFriendGroupId());
        assertEquals(GROUP, dto.getGroupId());
        verify(tripService).addMember(9, 1, 2);
        verify(tripService, never()).addMember(9, 1, 1);
        verify(trips).save(trip);
    }

    @Test
    @DisplayName("a non-member cannot create an event in the group")
    void nonMemberCannotCreateEvent() {
        assertThrows(SecurityException.class, () ->
                service.createEvent(GROUP, 3, "X", LocalDate.now(), LocalDate.now(), null));
        verifyNoInteractions(tripService);
    }

    @Test
    @DisplayName("creating a group and adding a person write activity notifications")
    void activityNotifications() {
        var activity = mock(com.budgetbuddy.notification.ActivityNotifier.class);
        service.setActivityNotifier(activity);
        when(groups.save(any())).thenAnswer(i -> i.getArgument(0));
        service.createGroup(1, "Hội bạn");
        verify(activity).friendGroupCreated(1, "Hội bạn");

        when(users.findByEmailIgnoreCase("new@x.com")).thenReturn(Optional.of(user(5, "new@x.com")));
        when(users.findById(5)).thenReturn(Optional.of(user(5, "new@x.com")));
        when(members.findByFriendGroupIdAndUserId(GROUP, 5)).thenReturn(Optional.empty());
        TripEntity e1 = new TripEntity("A", 1, LocalDate.now(), LocalDate.now(), 70);
        e1.setId(21);
        when(trips.findByFriendGroupId(GROUP)).thenReturn(List.of(e1));
        service.addMember(GROUP, 1, null, "new@x.com");
        // one notification naming the group and its event count, not one per event
        verify(activity).addedToFriendGroup(5, 1, "Hội bạn", 1);
    }
}
