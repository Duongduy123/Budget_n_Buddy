package com.budgetbuddy.service;

import com.budgetbuddy.entity.*;
import com.budgetbuddy.repository.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.List;
import java.util.NoSuchElementException;
import java.util.Optional;

@Service
public class TripService {

    private final TripRepository tripRepository;
    private final GroupBudgetRepository groupBudgetRepository;
    private final GroupBudgetMemberRepository groupBudgetMemberRepository;
    private final GroupBudgetCategoryLimitRepository groupBudgetCategoryLimitRepository;
    private final UserRepository userRepository;
    private final CategoryRepository categoryRepository;
    private final TransactionRepository transactionRepository;
    private final GroupAlertEvaluationJobEnqueueService groupJobEnqueueService;

    public TripService(
            TripRepository tripRepository,
            GroupBudgetRepository groupBudgetRepository,
            GroupBudgetMemberRepository groupBudgetMemberRepository,
            GroupBudgetCategoryLimitRepository groupBudgetCategoryLimitRepository,
            UserRepository userRepository,
            CategoryRepository categoryRepository,
            TransactionRepository transactionRepository
    ) {
        this(tripRepository, groupBudgetRepository, groupBudgetMemberRepository,
                groupBudgetCategoryLimitRepository, userRepository, categoryRepository,
                transactionRepository, null);
    }

    @org.springframework.beans.factory.annotation.Autowired
    public TripService(
            TripRepository tripRepository,
            GroupBudgetRepository groupBudgetRepository,
            GroupBudgetMemberRepository groupBudgetMemberRepository,
            GroupBudgetCategoryLimitRepository groupBudgetCategoryLimitRepository,
            UserRepository userRepository,
            CategoryRepository categoryRepository,
            TransactionRepository transactionRepository,
            @org.springframework.beans.factory.annotation.Autowired(required = false) GroupAlertEvaluationJobEnqueueService groupJobEnqueueService
    ) {
        this.tripRepository = tripRepository;
        this.groupBudgetRepository = groupBudgetRepository;
        this.groupBudgetMemberRepository = groupBudgetMemberRepository;
        this.groupBudgetCategoryLimitRepository = groupBudgetCategoryLimitRepository;
        this.userRepository = userRepository;
        this.categoryRepository = categoryRepository;
        this.transactionRepository = transactionRepository;
        this.groupJobEnqueueService = groupJobEnqueueService;
    }

    private void enqueueGroupJob(Integer groupBudgetId) {
        if (groupBudgetId != null && groupJobEnqueueService != null) {
            groupJobEnqueueService.enqueue(groupBudgetId);
        }
    }

    /**
     * Atomically creates a Trip along with its corresponding GroupBudget and OWNER membership.
     * If totalLimit is null, the budget is tracking-only without a hard spending ceiling.
     */
    @Transactional
    public TripEntity createTrip(Integer currentUserId, String name, LocalDate startDate, LocalDate endDate, Long totalLimit) {
        if (currentUserId == null || !userRepository.existsById(currentUserId)) {
            throw new IllegalArgumentException("User not found or invalid ID: " + currentUserId);
        }
        if (name == null || name.trim().isEmpty()) {
            throw new IllegalArgumentException("Trip name cannot be blank");
        }
        if (startDate == null || endDate == null) {
            throw new IllegalArgumentException("Start date and end date cannot be null");
        }
        if (startDate.isAfter(endDate)) {
            throw new IllegalArgumentException("Start date cannot be after end date");
        }
        if (totalLimit != null && totalLimit <= 0) {
            throw new IllegalArgumentException("Total limit must be positive whole VND or null for tracking-only");
        }

        // 1. Create GroupBudget
        GroupBudgetEntity groupBudget = new GroupBudgetEntity(currentUserId, totalLimit);
        groupBudget = groupBudgetRepository.save(groupBudget);

        // 2. Create Trip referencing the newly created GroupBudget
        TripEntity trip = new TripEntity(name.trim(), currentUserId, startDate, endDate, groupBudget.getId());
        trip = tripRepository.save(trip);

        // 3. Register creator as OWNER in group_budget_members
        GroupBudgetMemberEntity ownerMember = new GroupBudgetMemberEntity(
                groupBudget.getId(), currentUserId, "OWNER", LocalDateTime.now()
        );
        groupBudgetMemberRepository.save(ownerMember);

        return trip;
    }

    public TripEntity getTripById(Integer tripId, Integer currentUserId) {
        TripEntity trip = tripRepository.findById(tripId)
                .orElseThrow(() -> new NoSuchElementException("Trip not found: " + tripId));
        checkActiveMemberAccess(trip.getGroupBudgetId(), currentUserId);
        return trip;
    }

    public List<TripEntity> listTripsForUser(Integer currentUserId) {
        if (currentUserId == null) {
            throw new IllegalArgumentException("User ID cannot be null");
        }
        return tripRepository.findVisibleTripsByUserId(currentUserId);
    }

    public List<com.budgetbuddy.dto.TripDto> listTripDtosForUser(Integer currentUserId) {
        if (currentUserId == null) {
            throw new IllegalArgumentException("User ID cannot be null");
        }
        List<TripEntity> trips = tripRepository.findVisibleTripsByUserId(currentUserId);
        return trips.stream().map(trip -> {
            com.budgetbuddy.dto.TripDto dto = com.budgetbuddy.dto.TripDto.fromEntity(trip);
            if (trip.getGroupBudgetId() != null) {
                groupBudgetRepository.findById(trip.getGroupBudgetId()).ifPresent(gb -> {
                    dto.setTotalLimit(gb.getTotalLimit());
                });
                List<GroupBudgetMemberEntity> activeMembers = groupBudgetMemberRepository.findByGroupBudgetIdAndLeftAtIsNull(trip.getGroupBudgetId());
                List<com.budgetbuddy.dto.TripMemberDto> memberDtos = activeMembers.stream().map(m -> {
                    UserEntity user = userRepository.findById(m.getUserId()).orElse(null);
                    return com.budgetbuddy.dto.TripMemberDto.fromEntity(m, user);
                }).toList();
                dto.setMembers(memberDtos);
            }
            return dto;
        }).toList();
    }

    @Transactional
    public TripEntity updateTrip(Integer tripId, Integer currentUserId, String name, LocalDate startDate, LocalDate endDate) {
        TripEntity trip = tripRepository.findById(tripId)
                .orElseThrow(() -> new NoSuchElementException("Trip not found: " + tripId));
        checkOwnerAccess(trip.getGroupBudgetId(), currentUserId);

        if (name != null) {
            if (name.trim().isEmpty()) {
                throw new IllegalArgumentException("Trip name cannot be blank");
            }
            trip.setName(name.trim());
        }

        LocalDate newStart = startDate != null ? startDate : trip.getStartDate();
        LocalDate newEnd = endDate != null ? endDate : trip.getEndDate();
        if (newStart.isAfter(newEnd)) {
            throw new IllegalArgumentException("Start date cannot be after end date");
        }
        trip.setStartDate(newStart);
        trip.setEndDate(newEnd);

        return tripRepository.save(trip);
    }

    /**
     * Deletes a Trip and its underlying GroupBudget.
     * Deletion order:
     * 1. Delete Trip entity -> PostgreSQL triggers ON DELETE SET NULL on transactions.trip_id.
     * 2. Delete GroupBudget entity -> PostgreSQL triggers ON DELETE CASCADE on members & category limits.
     * No orphaned group budgets are left behind.
     */
    @Transactional
    public void deleteTrip(Integer tripId, Integer currentUserId) {
        TripEntity trip = tripRepository.findById(tripId)
                .orElseThrow(() -> new NoSuchElementException("Trip not found: " + tripId));
        checkOwnerAccess(trip.getGroupBudgetId(), currentUserId);

        Integer groupBudgetId = trip.getGroupBudgetId();

        // Delete trip first (disassociates transactions via DB ON DELETE SET NULL)
        tripRepository.delete(trip);
        tripRepository.flush();

        // Delete group budget (cleans up members and category limits via DB ON DELETE CASCADE)
        groupBudgetRepository.deleteById(groupBudgetId);
        groupBudgetRepository.flush();
    }

    @Transactional
    public GroupBudgetMemberEntity addMember(Integer tripId, Integer currentUserId, Integer newUserId) {
        TripEntity trip = tripRepository.findById(tripId)
                .orElseThrow(() -> new NoSuchElementException("Trip not found: " + tripId));
        checkOwnerAccess(trip.getGroupBudgetId(), currentUserId);

        if (!userRepository.existsById(newUserId)) {
            throw new IllegalArgumentException("User not found: " + newUserId);
        }

        Optional<GroupBudgetMemberEntity> existing = groupBudgetMemberRepository
                .findByGroupBudgetIdAndUserId(trip.getGroupBudgetId(), newUserId);

        if (existing.isPresent()) {
            GroupBudgetMemberEntity member = existing.get();
            if (member.getLeftAt() == null) {
                throw new IllegalStateException("User is already an active member of this trip");
            }
            // Reactivate previous membership with composite PK (group_budget_id, user_id)
            member.setLeftAt(null);
            member.setJoinedAt(LocalDateTime.now());
            member.setRole("MEMBER");
            GroupBudgetMemberEntity saved = groupBudgetMemberRepository.save(member);
            enqueueGroupJob(trip.getGroupBudgetId());
            return saved;
        }

        GroupBudgetMemberEntity newMember = new GroupBudgetMemberEntity(
                trip.getGroupBudgetId(), newUserId, "MEMBER", LocalDateTime.now()
        );
        GroupBudgetMemberEntity saved = groupBudgetMemberRepository.save(newMember);
        enqueueGroupJob(trip.getGroupBudgetId());
        return saved;
    }

    public List<GroupBudgetMemberEntity> listActiveMembers(Integer tripId, Integer currentUserId) {
        TripEntity trip = tripRepository.findById(tripId)
                .orElseThrow(() -> new NoSuchElementException("Trip not found: " + tripId));
        checkActiveMemberAccess(trip.getGroupBudgetId(), currentUserId);
        return groupBudgetMemberRepository.findByGroupBudgetIdAndLeftAtIsNull(trip.getGroupBudgetId());
    }

    @Transactional
    public GroupBudgetMemberEntity removeMember(Integer tripId, Integer currentUserId, Integer targetUserId) {
        TripEntity trip = tripRepository.findById(tripId)
                .orElseThrow(() -> new NoSuchElementException("Trip not found: " + tripId));
        checkOwnerAccess(trip.getGroupBudgetId(), currentUserId);

        if (targetUserId.equals(currentUserId)) {
            throw new IllegalStateException("Cannot remove self as owner. Delete trip instead.");
        }

        GroupBudgetMemberEntity target = groupBudgetMemberRepository
                .findByGroupBudgetIdAndUserIdAndLeftAtIsNull(trip.getGroupBudgetId(), targetUserId)
                .orElseThrow(() -> new NoSuchElementException("Target user is not an active member of this trip"));

        if ("OWNER".equals(target.getRole())) {
            throw new IllegalStateException("Cannot remove an OWNER");
        }

        target.setLeftAt(LocalDateTime.now());
        GroupBudgetMemberEntity saved = groupBudgetMemberRepository.save(target);
        enqueueGroupJob(trip.getGroupBudgetId());
        return saved;
    }

    @Transactional
    public GroupBudgetMemberEntity leaveTrip(Integer tripId, Integer currentUserId) {
        TripEntity trip = tripRepository.findById(tripId)
                .orElseThrow(() -> new NoSuchElementException("Trip not found: " + tripId));

        GroupBudgetMemberEntity member = groupBudgetMemberRepository
                .findByGroupBudgetIdAndUserIdAndLeftAtIsNull(trip.getGroupBudgetId(), currentUserId)
                .orElseThrow(() -> new NoSuchElementException("User is not an active member of this trip"));

        if ("OWNER".equals(member.getRole())) {
            long activeOwners = groupBudgetMemberRepository.countByGroupBudgetIdAndRoleAndLeftAtIsNull(trip.getGroupBudgetId(), "OWNER");
            if (activeOwners <= 1) {
                throw new IllegalStateException("Sole owner cannot leave trip. Delete trip instead.");
            }
        }

        member.setLeftAt(LocalDateTime.now());
        GroupBudgetMemberEntity saved = groupBudgetMemberRepository.save(member);
        enqueueGroupJob(trip.getGroupBudgetId());
        return saved;
    }

    public GroupBudgetEntity getGroupBudget(Integer tripId, Integer currentUserId) {
        TripEntity trip = tripRepository.findById(tripId)
                .orElseThrow(() -> new NoSuchElementException("Trip not found: " + tripId));
        checkActiveMemberAccess(trip.getGroupBudgetId(), currentUserId);
        return groupBudgetRepository.findById(trip.getGroupBudgetId())
                .orElseThrow(() -> new NoSuchElementException("Group budget not found: " + trip.getGroupBudgetId()));
    }

    @Transactional
    public GroupBudgetEntity updateGroupBudgetLimit(Integer tripId, Integer currentUserId, Long totalLimit) {
        TripEntity trip = tripRepository.findById(tripId)
                .orElseThrow(() -> new NoSuchElementException("Trip not found: " + tripId));
        checkOwnerAccess(trip.getGroupBudgetId(), currentUserId);

        if (totalLimit != null && totalLimit <= 0) {
            throw new IllegalArgumentException("Total limit must be positive whole VND or null for tracking-only");
        }

        GroupBudgetEntity budget = groupBudgetRepository.findById(trip.getGroupBudgetId())
                .orElseThrow(() -> new NoSuchElementException("Group budget not found: " + trip.getGroupBudgetId()));
        budget.setTotalLimit(totalLimit);
        GroupBudgetEntity saved = groupBudgetRepository.save(budget);
        enqueueGroupJob(saved.getId());
        return saved;
    }

    @Transactional
    public GroupBudgetCategoryLimitEntity setGroupCategoryLimit(Integer tripId, Integer currentUserId, Integer categoryId, Long limit) {
        TripEntity trip = tripRepository.findById(tripId)
                .orElseThrow(() -> new NoSuchElementException("Trip not found: " + tripId));
        checkOwnerAccess(trip.getGroupBudgetId(), currentUserId);

        if (limit == null || limit <= 0) {
            throw new IllegalArgumentException("Category limit must be positive whole VND");
        }

        CategoryEntity category = categoryRepository.findById(categoryId)
                .orElseThrow(() -> new IllegalArgumentException("Category not found: " + categoryId));

        // Smallest safe policy: category must be system default (userId == null) OR owned by trip creator
        if (category.getUserId() != null && !category.getUserId().equals(trip.getCreatedBy())) {
            throw new SecurityException("Category does not belong to trip owner or system default: " + categoryId);
        }

        Optional<GroupBudgetCategoryLimitEntity> existing = groupBudgetCategoryLimitRepository
                .findByGroupBudgetIdAndCategoryId(trip.getGroupBudgetId(), categoryId);

        GroupBudgetCategoryLimitEntity limitEntity;
        if (existing.isPresent()) {
            limitEntity = existing.get();
            limitEntity.setLimit(limit);
        } else {
            limitEntity = new GroupBudgetCategoryLimitEntity(trip.getGroupBudgetId(), categoryId, limit);
        }

        GroupBudgetCategoryLimitEntity saved = groupBudgetCategoryLimitRepository.save(limitEntity);
        enqueueGroupJob(trip.getGroupBudgetId());
        return saved;
    }

    @Transactional
    public void removeGroupCategoryLimit(Integer tripId, Integer currentUserId, Integer categoryId) {
        TripEntity trip = tripRepository.findById(tripId)
                .orElseThrow(() -> new NoSuchElementException("Trip not found: " + tripId));
        checkOwnerAccess(trip.getGroupBudgetId(), currentUserId);
        groupBudgetCategoryLimitRepository.deleteByGroupBudgetIdAndCategoryId(trip.getGroupBudgetId(), categoryId);
        enqueueGroupJob(trip.getGroupBudgetId());
    }

    public List<GroupBudgetCategoryLimitEntity> listGroupCategoryLimits(Integer tripId, Integer currentUserId) {
        TripEntity trip = tripRepository.findById(tripId)
                .orElseThrow(() -> new NoSuchElementException("Trip not found: " + tripId));
        checkActiveMemberAccess(trip.getGroupBudgetId(), currentUserId);
        return groupBudgetCategoryLimitRepository.findByGroupBudgetId(trip.getGroupBudgetId());
    }

    @Transactional
    public TransactionEntity attachTransaction(Integer tripId, Integer transactionId, Integer currentUserId) {
        TransactionEntity tx = transactionRepository.findById(transactionId)
                .orElseThrow(() -> new NoSuchElementException("Transaction not found: " + transactionId));

        if (!tx.getUserId().equals(currentUserId)) {
            throw new SecurityException("Cannot attach another user's transaction");
        }

        TripEntity trip = tripRepository.findById(tripId)
                .orElseThrow(() -> new NoSuchElementException("Trip not found: " + tripId));
        checkActiveMemberAccess(trip.getGroupBudgetId(), currentUserId);

        Integer oldTripId = tx.getTripId();
        tx.setTripId(tripId);
        TransactionEntity saved = transactionRepository.save(tx);
        if (oldTripId != null && !oldTripId.equals(tripId)) {
            tripRepository.findById(oldTripId).ifPresent(t -> enqueueGroupJob(t.getGroupBudgetId()));
        }
        enqueueGroupJob(trip.getGroupBudgetId());
        return saved;
    }

    @Transactional
    public TransactionEntity detachTransaction(Integer tripId, Integer transactionId, Integer currentUserId) {
        TransactionEntity tx = transactionRepository.findById(transactionId)
                .orElseThrow(() -> new NoSuchElementException("Transaction not found: " + transactionId));

        if (!tx.getUserId().equals(currentUserId)) {
            throw new SecurityException("Cannot detach another user's transaction");
        }

        if (tripId != null) {
            if (tx.getTripId() == null || !tx.getTripId().equals(tripId)) {
                throw new IllegalArgumentException("Transaction " + transactionId + " is not attached to trip " + tripId);
            }
        }

        Integer oldTripId = tx.getTripId();
        tx.setTripId(null);
        TransactionEntity saved = transactionRepository.save(tx);
        if (oldTripId != null) {
            tripRepository.findById(oldTripId).ifPresent(t -> enqueueGroupJob(t.getGroupBudgetId()));
        }
        return saved;
    }

    @Transactional
    public TransactionEntity detachTransaction(Integer transactionId, Integer currentUserId) {
        return detachTransaction(null, transactionId, currentUserId);
    }

    // ── Helper Access Checks ──────────────────────────────────────────────────

    private void checkActiveMemberAccess(Integer groupBudgetId, Integer userId) {
        if (userId == null) {
            throw new SecurityException("User ID cannot be null");
        }
        boolean isMember = groupBudgetMemberRepository
                .existsByGroupBudgetIdAndUserIdAndLeftAtIsNull(groupBudgetId, userId);
        if (!isMember) {
            throw new SecurityException("User is not an active member of this group budget");
        }
    }

    private void checkOwnerAccess(Integer groupBudgetId, Integer userId) {
        if (userId == null) {
            throw new SecurityException("User ID cannot be null");
        }
        Optional<GroupBudgetMemberEntity> memberOpt = groupBudgetMemberRepository
                .findByGroupBudgetIdAndUserIdAndLeftAtIsNull(groupBudgetId, userId);
        if (memberOpt.isEmpty() || !"OWNER".equals(memberOpt.get().getRole())) {
            throw new SecurityException("User is not the active OWNER of this group budget");
        }
    }
}
