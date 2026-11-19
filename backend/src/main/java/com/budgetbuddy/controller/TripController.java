package com.budgetbuddy.controller;

import com.budgetbuddy.dto.*;
import com.budgetbuddy.entity.*;
import com.budgetbuddy.repository.UserRepository;
import com.budgetbuddy.service.AuthService;
import com.budgetbuddy.service.TripService;
import jakarta.validation.Valid;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;

@RestController
@RequestMapping("/api/trips")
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
    public ResponseEntity<TripDto> createTrip(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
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
    public ResponseEntity<List<TripDto>> listTrips(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        List<TripEntity> trips = tripService.listTripsForUser(currentUserId);
        List<TripDto> dtos = trips.stream().map(TripDto::fromEntity).toList();
        return ResponseEntity.ok(dtos);
    }

    @GetMapping("/{id}")
    public ResponseEntity<TripDto> getTripById(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        TripEntity trip = tripService.getTripById(id, currentUserId);
        return ResponseEntity.ok(TripDto.fromEntity(trip));
    }

    @PutMapping("/{id}")
    public ResponseEntity<TripDto> updateTrip(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id,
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
    public ResponseEntity<Void> deleteTrip(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        tripService.deleteTrip(id, currentUserId);
        return ResponseEntity.noContent().build();
    }

    // ── Memberships Endpoints ─────────────────────────────────────────────────

    @GetMapping("/{id}/members")
    public ResponseEntity<List<TripMemberDto>> listMembers(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id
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
    public ResponseEntity<TripMemberDto> addMember(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id,
            @Valid @RequestBody AddMemberRequest request
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        GroupBudgetMemberEntity member = tripService.addMember(id, currentUserId, request.getUserId());
        UserEntity user = userRepository.findById(member.getUserId()).orElse(null);
        return ResponseEntity.status(HttpStatus.CREATED).body(TripMemberDto.fromEntity(member, user));
    }

    @DeleteMapping("/{id}/members/{userId}")
    public ResponseEntity<Void> removeMember(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id,
            @PathVariable Integer userId
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        tripService.removeMember(id, currentUserId, userId);
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/{id}/leave")
    public ResponseEntity<Void> leaveTrip(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        tripService.leaveTrip(id, currentUserId);
        return ResponseEntity.noContent().build();
    }

    // ── Group Budget Endpoints ────────────────────────────────────────────────

    @GetMapping("/{id}/budget")
    public ResponseEntity<GroupBudgetDto> getGroupBudget(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        GroupBudgetEntity budget = tripService.getGroupBudget(id, currentUserId);
        return ResponseEntity.ok(GroupBudgetDto.fromEntity(budget));
    }

    @PutMapping("/{id}/budget")
    public ResponseEntity<GroupBudgetDto> updateGroupBudget(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id,
            @RequestBody UpdateGroupBudgetRequest request
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        GroupBudgetEntity budget = tripService.updateGroupBudgetLimit(id, currentUserId, request.getTotalLimit());
        return ResponseEntity.ok(GroupBudgetDto.fromEntity(budget));
    }

    @GetMapping("/{id}/budget/categories")
    public ResponseEntity<List<GroupBudgetCategoryLimitDto>> listGroupCategoryLimits(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        List<GroupBudgetCategoryLimitEntity> limits = tripService.listGroupCategoryLimits(id, currentUserId);
        List<GroupBudgetCategoryLimitDto> dtos = limits.stream()
                .map(GroupBudgetCategoryLimitDto::fromEntity)
                .toList();
        return ResponseEntity.ok(dtos);
    }

    @PutMapping("/{id}/budget/categories/{categoryId}")
    public ResponseEntity<GroupBudgetCategoryLimitDto> setGroupCategoryLimit(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id,
            @PathVariable Integer categoryId,
            @Valid @RequestBody SetGroupCategoryLimitRequest request
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        GroupBudgetCategoryLimitEntity limit = tripService.setGroupCategoryLimit(id, currentUserId, categoryId, request.getLimit());
        return ResponseEntity.ok(GroupBudgetCategoryLimitDto.fromEntity(limit));
    }

    @DeleteMapping("/{id}/budget/categories/{categoryId}")
    public ResponseEntity<Void> removeGroupCategoryLimit(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id,
            @PathVariable Integer categoryId
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        tripService.removeGroupCategoryLimit(id, currentUserId, categoryId);
        return ResponseEntity.noContent().build();
    }

    // ── Transaction Association Endpoints ─────────────────────────────────────

    @PostMapping("/{id}/transactions/{txId}")
    public ResponseEntity<TransactionDto> attachTransaction(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id,
            @PathVariable Integer txId
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        TransactionEntity tx = tripService.attachTransaction(id, txId, currentUserId);
        return ResponseEntity.ok(TransactionDto.fromEntity(tx));
    }

    @DeleteMapping("/{id}/transactions/{txId}")
    public ResponseEntity<Void> detachTransaction(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id,
            @PathVariable Integer txId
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

