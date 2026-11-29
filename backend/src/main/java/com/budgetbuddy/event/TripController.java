package com.budgetbuddy.event;

import com.budgetbuddy.auth.AuthService;
import com.budgetbuddy.auth.UserRepository;
import com.budgetbuddy.common.security.AuthenticatedUserResolver;
import com.budgetbuddy.event.dto.*;
import com.budgetbuddy.transaction.TransactionEntity;
import com.budgetbuddy.transaction.dto.TransactionDto;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.Parameter;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping({"/api/trips", "/api/events"})
@Tag(name = "6. Event Budgets", description = "Quản lý ngân sách sự kiện (Event Budget), thành viên, phân chia chi tiêu theo từng thành viên và tất toán")
public class TripController {

    private final TripService tripService;
    private final AuthenticatedUserResolver userResolver;

    public TripController(TripService tripService, AuthService authService, UserRepository ignoredUserRepository) {
        this(tripService, new AuthenticatedUserResolver(authService));
    }

    @Autowired
    public TripController(TripService tripService, AuthenticatedUserResolver userResolver) {
        this.tripService = tripService;
        this.userResolver = userResolver;
    }

    // ── Event Budgets (Trips) CRUD ────────────────────────────────────────────

    @PostMapping
    @Operation(summary = "Tạo Event Budget mới")
    @ApiResponse(responseCode = "201", description = "Tạo sự kiện thành công")
    public ResponseEntity<TripDto> createTrip(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Valid @RequestBody CreateTripRequest request
    ) {
        Integer currentUserId = userResolver.requireUserId(authHeader);
        TripEntity trip = tripService.createTrip(
                currentUserId,
                request.getName(),
                request.getStartDate(),
                request.getEndDate(),
                request.getTotalLimit()
        );
        return ResponseEntity.status(HttpStatus.CREATED).body(tripService.toTripDto(trip));
    }

    @GetMapping
    @Operation(summary = "Lấy danh sách Event Budgets của người dùng")
    @ApiResponse(responseCode = "200", description = "Danh sách Event Budgets")
    public ResponseEntity<List<TripDto>> listTrips(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader
    ) {
        Integer currentUserId = userResolver.requireUserId(authHeader);
        return ResponseEntity.ok(tripService.listTripDtosForUser(currentUserId));
    }

    @GetMapping("/{id}")
    @Operation(summary = "Lấy chi tiết Event Budget theo ID")
    @ApiResponse(responseCode = "200", description = "Tìm thấy Event Budget")
    public ResponseEntity<TripDto> getTripById(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Parameter(description = "ID sự kiện") @PathVariable Integer id
    ) {
        Integer currentUserId = userResolver.requireUserId(authHeader);
        TripEntity trip = tripService.getTripById(id, currentUserId);
        return ResponseEntity.ok(tripService.toTripDto(trip));
    }

    @PutMapping("/{id}")
    @Operation(summary = "Cập nhật thông tin Event Budget")
    @ApiResponse(responseCode = "200", description = "Cập nhật thành công")
    public ResponseEntity<TripDto> updateTrip(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Parameter(description = "ID sự kiện") @PathVariable Integer id,
            @RequestBody UpdateTripRequest request
    ) {
        Integer currentUserId = userResolver.requireUserId(authHeader);
        TripEntity trip = tripService.updateTrip(id, currentUserId, request.getName(), request.getStartDate(), request.getEndDate());
        return ResponseEntity.ok(tripService.toTripDto(trip));
    }

    @DeleteMapping("/{id}")
    @Operation(summary = "Xóa Event Budget theo ID")
    @ApiResponse(responseCode = "204", description = "Xóa thành công")
    public ResponseEntity<Void> deleteTrip(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Parameter(description = "ID sự kiện") @PathVariable Integer id
    ) {
        Integer currentUserId = userResolver.requireUserId(authHeader);
        tripService.deleteTrip(id, currentUserId);
        return ResponseEntity.noContent().build();
    }

    // ── Memberships & Per-Member Expense Summary ──────────────────────────────

    @GetMapping("/{id}/members")
    @Operation(summary = "Lấy danh sách thành viên trong Event Budget")
    public ResponseEntity<List<TripMemberDto>> listMembers(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id
    ) {
        Integer currentUserId = userResolver.requireUserId(authHeader);
        return ResponseEntity.ok(tripService.listActiveMemberDtos(id, currentUserId));
    }

    @GetMapping("/{id}/members/summary")
    @Operation(summary = "Tổng hợp chi tiêu theo từng thành viên trong Event Budget")
    public ResponseEntity<List<EventMemberSummaryDto>> getMemberSummaries(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id
    ) {
        Integer currentUserId = userResolver.requireUserId(authHeader);
        return ResponseEntity.ok(tripService.getMemberSummaries(id, currentUserId));
    }

    @PostMapping("/{id}/members")
    @Operation(summary = "Thêm thành viên vào Event Budget (theo userId hoặc email)")
    public ResponseEntity<TripMemberDto> addMember(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id,
            @Valid @RequestBody AddMemberRequest request
    ) {
        Integer currentUserId = userResolver.requireUserId(authHeader);
        GroupBudgetMemberEntity member = tripService.addMemberByIdOrEmail(id, currentUserId, request.getUserId(), request.getEmail());
        return ResponseEntity.status(HttpStatus.CREATED).body(tripService.toMemberDto(member));
    }

    @DeleteMapping("/{id}/members/{userId}")
    @Operation(summary = "Xóa thành viên khỏi Event Budget")
    public ResponseEntity<Void> removeMember(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id,
            @PathVariable Integer userId
    ) {
        Integer currentUserId = userResolver.requireUserId(authHeader);
        tripService.removeMember(id, currentUserId, userId);
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/{id}/leave")
    @Operation(summary = "Rời khỏi Event Budget")
    public ResponseEntity<Void> leaveTrip(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id
    ) {
        Integer currentUserId = userResolver.requireUserId(authHeader);
        tripService.leaveTrip(id, currentUserId);
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/{id}/settle")
    @Operation(summary = "Đánh dấu tất toán công nợ trong Event Budget")
    public ResponseEntity<Map<String, Object>> settleEvent(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id,
            @RequestBody(required = false) SettleEventRequest request
    ) {
        Integer currentUserId = userResolver.requireUserId(authHeader);
        Integer memberId = request != null ? request.getMemberUserId() : null;
        int settledCount = tripService.settleEvent(id, currentUserId, memberId);
        return ResponseEntity.ok(Map.of("settledCount", settledCount));
    }

    // ── Group Budget Endpoints ────────────────────────────────────────────────

    @PostMapping("/{id}/transfer-ownership")
    public ResponseEntity<TripDto> transferOwnership(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id, @RequestBody Map<String, Integer> request) {
        Integer successorId = request.get("userId");
        if (successorId == null) throw new IllegalArgumentException("Choose the new owner");
        return ResponseEntity.ok(tripService.toTripDto(tripService.transferOwnership(
                id, userResolver.requireUserId(authHeader), successorId)));
    }

    @GetMapping("/{id}/transactions/{txId}/splits")
    public ResponseEntity<List<EventExpenseSplitEntity>> expenseSplits(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id, @PathVariable Integer txId) {
        return ResponseEntity.ok(tripService.getExpenseSplits(id, txId, userResolver.requireUserId(authHeader)));
    }

    @GetMapping("/{id}/budget")
    @Operation(summary = "Lấy thông tin ngân sách nhóm của Event Budget")
    public ResponseEntity<GroupBudgetDto> getGroupBudget(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id
    ) {
        Integer currentUserId = userResolver.requireUserId(authHeader);
        GroupBudgetEntity budget = tripService.getGroupBudget(id, currentUserId);
        return ResponseEntity.ok(GroupBudgetDto.fromEntity(budget));
    }

    @PutMapping("/{id}/budget")
    @Operation(summary = "Cập nhật tổng hạn mức ngân sách nhóm")
    public ResponseEntity<GroupBudgetDto> updateGroupBudget(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id,
            @RequestBody UpdateGroupBudgetRequest request
    ) {
        Integer currentUserId = userResolver.requireUserId(authHeader);
        GroupBudgetEntity budget = tripService.updateGroupBudgetLimit(id, currentUserId, request.getTotalLimit());
        return ResponseEntity.ok(GroupBudgetDto.fromEntity(budget));
    }

    @GetMapping("/{id}/budget/categories")
    @Operation(summary = "Lấy hạn mức theo danh mục của Event Budget")
    public ResponseEntity<List<GroupBudgetCategoryLimitDto>> listGroupCategoryLimits(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id
    ) {
        Integer currentUserId = userResolver.requireUserId(authHeader);
        List<GroupBudgetCategoryLimitDto> dtos = tripService.listGroupCategoryLimits(id, currentUserId).stream()
                .map(GroupBudgetCategoryLimitDto::fromEntity)
                .toList();
        return ResponseEntity.ok(dtos);
    }

    @PutMapping("/{id}/budget/categories/{categoryId}")
    @Operation(summary = "Thiết lập hạn mức danh mục cho Event Budget")
    public ResponseEntity<GroupBudgetCategoryLimitDto> setGroupCategoryLimit(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id,
            @PathVariable Integer categoryId,
            @Valid @RequestBody SetGroupCategoryLimitRequest request
    ) {
        Integer currentUserId = userResolver.requireUserId(authHeader);
        GroupBudgetCategoryLimitEntity limit = tripService.setGroupCategoryLimit(id, currentUserId, categoryId, request.getLimit());
        return ResponseEntity.ok(GroupBudgetCategoryLimitDto.fromEntity(limit));
    }

    @DeleteMapping("/{id}/budget/categories/{categoryId}")
    @Operation(summary = "Xóa hạn mức danh mục của Event Budget")
    public ResponseEntity<Void> removeGroupCategoryLimit(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id,
            @PathVariable Integer categoryId
    ) {
        Integer currentUserId = userResolver.requireUserId(authHeader);
        tripService.removeGroupCategoryLimit(id, currentUserId, categoryId);
        return ResponseEntity.noContent().build();
    }

    // ── Transaction Association Endpoints ─────────────────────────────────────

    @GetMapping("/{id}/transactions")
    @Operation(summary = "Lấy danh sách chi tiêu trong Event Budget")
    public ResponseEntity<List<TransactionDto>> listEventTransactions(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id
    ) {
        Integer currentUserId = userResolver.requireUserId(authHeader);
        List<TransactionDto> dtos = tripService.getEventTransactions(id, currentUserId).stream()
                .map(TransactionDto::fromEntity)
                .toList();
        return ResponseEntity.ok(dtos);
    }

    @PostMapping("/{id}/transactions/{txId}")
    @Operation(summary = "Gắn một giao dịch vào Event Budget")
    public ResponseEntity<TransactionDto> attachTransaction(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id,
            @PathVariable Integer txId
    ) {
        Integer currentUserId = userResolver.requireUserId(authHeader);
        TransactionEntity tx = tripService.attachTransaction(id, txId, currentUserId);
        return ResponseEntity.ok(TransactionDto.fromEntity(tx));
    }

    @DeleteMapping("/{id}/transactions/{txId}")
    @Operation(summary = "Hủy liên kết giao dịch khỏi Event Budget")
    public ResponseEntity<Void> detachTransaction(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id,
            @PathVariable Integer txId
    ) {
        Integer currentUserId = userResolver.requireUserId(authHeader);
        tripService.detachTransaction(id, txId, currentUserId);
        return ResponseEntity.noContent().build();
    }
}
