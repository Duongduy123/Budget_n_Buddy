package com.budgetbuddy.group;

import com.budgetbuddy.common.security.AuthenticatedUserResolver;
import com.budgetbuddy.event.dto.CreateTripRequest;
import com.budgetbuddy.event.dto.TripDto;
import com.budgetbuddy.group.dto.*;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/api/groups")
@Tag(name = "6a. Groups", description = "Nhóm bạn bè chứa nhiều sự kiện (Event Budget): thành viên nhóm và danh sách sự kiện")
public class FriendGroupController {
    private final FriendGroupService groupService;
    private final AuthenticatedUserResolver userResolver;

    public FriendGroupController(FriendGroupService groupService, AuthenticatedUserResolver userResolver) {
        this.groupService = groupService;
        this.userResolver = userResolver;
    }

    @GetMapping
    @Operation(summary = "Danh sách nhóm của người dùng")
    public ResponseEntity<List<GroupSummaryDto>> list(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader) {
        return ResponseEntity.ok(groupService.listGroups(userResolver.requireUserId(authHeader)));
    }

    @PostMapping
    @Operation(summary = "Tạo nhóm mới")
    public ResponseEntity<GroupDetailDto> create(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Valid @RequestBody CreateGroupRequest request) {
        Integer userId = userResolver.requireUserId(authHeader);
        FriendGroupEntity group = groupService.createGroup(userId, request.name());
        return ResponseEntity.status(HttpStatus.CREATED).body(groupService.getGroup(group.getId(), userId));
    }

    @GetMapping("/{id}")
    @Operation(summary = "Chi tiết nhóm: thành viên và các sự kiện")
    public ResponseEntity<GroupDetailDto> get(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id) {
        return ResponseEntity.ok(groupService.getGroup(id, userResolver.requireUserId(authHeader)));
    }

    @PutMapping("/{id}")
    @Operation(summary = "Đổi tên nhóm (chỉ trưởng nhóm)")
    public ResponseEntity<GroupDetailDto> rename(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id,
            @Valid @RequestBody CreateGroupRequest request) {
        Integer userId = userResolver.requireUserId(authHeader);
        groupService.renameGroup(id, userId, request.name());
        return ResponseEntity.ok(groupService.getGroup(id, userId));
    }

    @DeleteMapping("/{id}")
    @Operation(summary = "Xóa nhóm (chỉ trưởng nhóm). Các sự kiện được giữ lại, không thuộc nhóm nào")
    public ResponseEntity<Void> delete(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id) {
        groupService.deleteGroup(id, userResolver.requireUserId(authHeader));
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/{id}/members")
    @Operation(summary = "Thêm thành viên vào nhóm theo email hoặc userId (chỉ trưởng nhóm)")
    public ResponseEntity<GroupMemberDto> addMember(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id,
            @RequestBody AddGroupMemberRequest request) {
        Integer userId = userResolver.requireUserId(authHeader);
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(groupService.addMember(id, userId, request.userId(), request.email()));
    }

    @DeleteMapping("/{id}/members/{userId}")
    @Operation(summary = "Xóa thành viên khỏi nhóm, hoặc tự rời nhóm")
    public ResponseEntity<Void> removeMember(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id,
            @PathVariable Integer userId) {
        groupService.removeMember(id, userResolver.requireUserId(authHeader), userId);
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/{id}/events")
    @Operation(summary = "Tạo sự kiện trong nhóm; mọi thành viên đang hoạt động của nhóm được thêm vào sự kiện")
    public ResponseEntity<TripDto> createEvent(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id,
            @Valid @RequestBody CreateTripRequest request) {
        Integer userId = userResolver.requireUserId(authHeader);
        TripDto dto = groupService.createEvent(id, userId, request.getName(), request.getStartDate(),
                request.getEndDate(), request.getTotalLimit());
        return ResponseEntity.status(HttpStatus.CREATED).body(dto);
    }
}
