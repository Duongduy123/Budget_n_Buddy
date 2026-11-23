package com.budgetbuddy.controller;

import com.budgetbuddy.dto.*;
import com.budgetbuddy.entity.*;
import com.budgetbuddy.repository.UserRepository;
import com.budgetbuddy.service.AuthService;
import com.budgetbuddy.service.TripService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.Parameter;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;

@RestController
@RequestMapping("/api/trips")
@Tag(name = "6. Trips & Group Budgets", description = "Quản lý chuyến đi nhóm, phân bổ ngân sách chung và chia sẻ chi tiêu nhóm")
public class TripController {

    private final TripService tripService;
    private final AuthService authService;
    private final UserRepository userRepository;

    public TripController(TripService tripService, AuthService authService, UserRepository userRepository) {
        this.tripService = tripService;
        this.authService = authService;
        this.userRepository = userRepository;
    }

    // ── Trips Endpoints ───────────────────────────────────────────────────────

    @PostMapping
    @Operation(summary = "Tạo chuyến đi nhóm mới")
    @ApiResponse(responseCode = "201", description = "Tạo chuyến đi thành công")
    public ResponseEntity<TripDto> createTrip(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Valid @RequestBody CreateTripRequest request
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        TripEntity trip = tripService.createTrip(
                currentUserId,
                request.getName(),
                request.getStartDate(),
                request.getEndDate(),
                request.getTotalLimit()
        );
        return ResponseEntity.status(HttpStatus.CREATED).body(TripDto.fromEntity(trip));
    }

    @GetMapping
    @Operation(summary = "Lấy danh sách các chuyến đi của người dùng")
    @ApiResponse(responseCode = "200", description = "Danh sách chuyến đi")
    public ResponseEntity<List<TripDto>> listTrips(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        List<TripEntity> trips = tripService.listTripsForUser(currentUserId);
        List<TripDto> dtos = trips.stream().map(TripDto::fromEntity).toList();
        return ResponseEntity.ok(dtos);
    }

    @GetMapping("/{id}")
    @Operation(summary = "Lấy chi tiết chuyến đi theo ID")
    @ApiResponse(responseCode = "200", description = "Tìm thấy chuyến đi")
    public ResponseEntity<TripDto> getTripById(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Parameter(description = "ID chuyến đi") @PathVariable Integer id
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        TripEntity trip = tripService.getTripById(id, currentUserId);
        return ResponseEntity.ok(TripDto.fromEntity(trip));
    }

    @PutMapping("/{id}")
    @Operation(summary = "Cập nhật thông tin chuyến đi")
    @ApiResponse(responseCode = "200", description = "Cập nhật thành công")
    public ResponseEntity<TripDto> updateTrip(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Parameter(description = "ID chuyến đi") @PathVariable Integer id,
            @RequestBody UpdateTripRequest request
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        TripEntity trip = tripService.updateTrip(
                id,
                currentUserId,
                request.getName(),
                request.getStartDate(),
                request.getEndDate()
        );
        return ResponseEntity.ok(TripDto.fromEntity(trip));
    }

    @DeleteMapping("/{id}")
    @Operation(summary = "Xóa chuyến đi theo ID")
    @ApiResponse(responseCode = "204", description = "Xóa thành công")
    public ResponseEntity<Void> deleteTrip(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Parameter(description = "ID chuyến đi") @PathVariable Integer id
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        tripService.deleteTrip(id, currentUserId);
        return ResponseEntity.noContent().build();
    }

    // ── Memberships Endpoints ─────────────────────────────────────────────────

    @GetMapping("/{id}/members")
    @Operation(summary = "Lấy danh sách thành viên trong chuyến đi")
    public ResponseEntity<List<TripMemberDto>> listMembers(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Parameter(description = "ID chuyến đi") @PathVariable Integer id
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        List<GroupBudgetMemberEntity> members = tripService.listActiveMembers(id, currentUserId);
        List<TripMemberDto> dtos = members.stream()
                .map(m -> {
                    UserEntity user = userRepository.findById(m.getUserId()).orElse(null);
                    return TripMemberDto.fromEntity(m, user);
                })
                .toList();
        return ResponseEntity.ok(dtos);
    }

    @PostMapping("/{id}/members")
    @Operation(summary = "Thêm thành viên vào chuyến đi")
    public ResponseEntity<TripMemberDto> addMember(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Parameter(description = "ID chuyến đi") @PathVariable Integer id,
            @Valid @RequestBody AddMemberRequest request
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        Integer targetUserId = request.getUserId();
        Integer createdGuestId = null;
        if (targetUserId == null) {
            String email = request.getEmail() == null ? "" : request.getEmail().trim();
            String name = request.getName() == null ? "" : request.getName().trim();
            if (!email.isEmpty()) {
                targetUserId = userRepository.findByEmailIgnoreCase(email).map(UserEntity::getId).orElse(null);
            }
            if (targetUserId == null) {
                // Person has no account: create a guest member (cannot log in) so expenses can still be split with them.
                if (name.isEmpty()) {
                    throw new IllegalArgumentException("Vui lòng nhập tên thành viên (hoặc email của người đã có tài khoản)");
                }
                if (name.length() > 255) {
                    name = name.substring(0, 255);
                }
                String token = java.util.UUID.randomUUID().toString();
                UserEntity guest = userRepository.save(new UserEntity(
                        name,
                        "guest-" + token + AuthService.GUEST_EMAIL_SUFFIX,
                        "!guest!" + token + java.util.UUID.randomUUID()));
                targetUserId = guest.getId();
                createdGuestId = guest.getId();
            }
        }
        GroupBudgetMemberEntity member;
        try {
            member = tripService.addMember(id, currentUserId, targetUserId);
        } catch (RuntimeException e) {
            if (createdGuestId != null) {
                userRepository.deleteById(createdGuestId); // do not leave an orphan guest behind
            }
            throw e;
        }
        UserEntity user = userRepository.findById(member.getUserId()).orElse(null);
        return ResponseEntity.status(HttpStatus.CREATED).body(TripMemberDto.fromEntity(member, user));
    }

    @DeleteMapping("/{id}/members/{userId}")
    @Operation(summary = "Xóa thành viên khỏi chuyến đi")
    public ResponseEntity<Void> removeMember(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Parameter(description = "ID chuyến đi") @PathVariable Integer id,
            @Parameter(description = "ID thành viên cần xóa") @PathVariable Integer userId
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        tripService.removeMember(id, currentUserId, userId);
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/{id}/leave")
    @Operation(summary = "Rời khỏi chuyến đi")
    public ResponseEntity<Void> leaveTrip(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Parameter(description = "ID chuyến đi") @PathVariable Integer id
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        tripService.leaveTrip(id, currentUserId);
        return ResponseEntity.noContent().build();
    }

    // ── Group Budget Endpoints ────────────────────────────────────────────────

    @GetMapping("/{id}/budget")
    @Operation(summary = "Lấy thông tin ngân sách nhóm của chuyến đi")
    public ResponseEntity<GroupBudgetDto> getGroupBudget(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Parameter(description = "ID chuyến đi") @PathVariable Integer id
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        GroupBudgetEntity budget = tripService.getGroupBudget(id, currentUserId);
        return ResponseEntity.ok(GroupBudgetDto.fromEntity(budget));
    }

    @PutMapping("/{id}/budget")
    @Operation(summary = "Cập nhật tổng hạn mức ngân sách nhóm")
    public ResponseEntity<GroupBudgetDto> updateGroupBudget(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Parameter(description = "ID chuyến đi") @PathVariable Integer id,
            @RequestBody UpdateGroupBudgetRequest request
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        GroupBudgetEntity budget = tripService.updateGroupBudgetLimit(id, currentUserId, request.getTotalLimit());
        return ResponseEntity.ok(GroupBudgetDto.fromEntity(budget));
    }

    @GetMapping("/{id}/budget/categories")
    @Operation(summary = "Lấy hạn mức theo danh mục của ngân sách nhóm")
    public ResponseEntity<List<GroupBudgetCategoryLimitDto>> listGroupCategoryLimits(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Parameter(description = "ID chuyến đi") @PathVariable Integer id
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        List<GroupBudgetCategoryLimitEntity> limits = tripService.listGroupCategoryLimits(id, currentUserId);
        List<GroupBudgetCategoryLimitDto> dtos = limits.stream()
                .map(GroupBudgetCategoryLimitDto::fromEntity)
                .toList();
        return ResponseEntity.ok(dtos);
    }

    @PutMapping("/{id}/budget/categories/{categoryId}")
    @Operation(summary = "Thiết lập hạn mức danh mục cho ngân sách nhóm")
    public ResponseEntity<GroupBudgetCategoryLimitDto> setGroupCategoryLimit(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Parameter(description = "ID chuyến đi") @PathVariable Integer id,
            @Parameter(description = "ID danh mục") @PathVariable Integer categoryId,
            @Valid @RequestBody SetGroupCategoryLimitRequest request
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        GroupBudgetCategoryLimitEntity limit = tripService.setGroupCategoryLimit(id, currentUserId, categoryId, request.getLimit());
        return ResponseEntity.ok(GroupBudgetCategoryLimitDto.fromEntity(limit));
    }

    @DeleteMapping("/{id}/budget/categories/{categoryId}")
    @Operation(summary = "Xóa hạn mức danh mục của ngân sách nhóm")
    public ResponseEntity<Void> removeGroupCategoryLimit(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Parameter(description = "ID chuyến đi") @PathVariable Integer id,
            @Parameter(description = "ID danh mục") @PathVariable Integer categoryId
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        tripService.removeGroupCategoryLimit(id, currentUserId, categoryId);
        return ResponseEntity.noContent().build();
    }

    // ── Transaction Association Endpoints ─────────────────────────────────────

    @PostMapping("/{id}/transactions/{txId}")
    @Operation(summary = "Gắn một giao dịch cá nhân vào chuyến đi nhóm")
    public ResponseEntity<TransactionDto> attachTransaction(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Parameter(description = "ID chuyến đi") @PathVariable Integer id,
            @Parameter(description = "ID giao dịch") @PathVariable Integer txId
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        TransactionEntity tx = tripService.attachTransaction(id, txId, currentUserId);
        return ResponseEntity.ok(TransactionDto.fromEntity(tx));
    }

    @DeleteMapping("/{id}/transactions/{txId}")
    @Operation(summary = "Hủy liên kết giao dịch khỏi chuyến đi nhóm")
    public ResponseEntity<Void> detachTransaction(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Parameter(description = "ID chuyến đi") @PathVariable Integer id,
            @Parameter(description = "ID giao dịch") @PathVariable Integer txId
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        tripService.detachTransaction(id, txId, currentUserId);
        return ResponseEntity.noContent().build();
    }

    // ── Security Authentication Resolver ──────────────────────────────────────

    private Integer resolveAuthenticatedUserId(String authHeader) {
        // 1. Check active HTTP session (PostgreSQL-persisted session for browser/Flutter Web)
        org.springframework.web.context.request.RequestAttributes attrs =
                org.springframework.web.context.request.RequestContextHolder.getRequestAttributes();
        if (attrs instanceof org.springframework.web.context.request.ServletRequestAttributes servletAttrs) {
            jakarta.servlet.http.HttpSession session = servletAttrs.getRequest().getSession(false);
            if (session != null && session.getAttribute(AuthController.SESSION_USER_ID_KEY) instanceof Integer uid) {
                return uid;
            }
        }

        // 2. Fall back to Bearer token (mobile apps & automated test suites)
        if (authHeader == null || authHeader.isBlank()) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Missing or empty Authorization header");
        }
        String token = authHeader.startsWith("Bearer ") ? authHeader.substring(7).trim() : authHeader.trim();
        Integer userId = authService.getUserIdByToken(token);
        if (userId == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Invalid or revoked bearer token");
        }
        return userId;
    }
}


