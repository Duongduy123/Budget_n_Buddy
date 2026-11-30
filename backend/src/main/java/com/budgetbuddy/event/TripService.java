package com.budgetbuddy.event;

import com.budgetbuddy.alert.GroupAlertEvaluationJobEnqueueService;
import com.budgetbuddy.auth.UserEntity;
import com.budgetbuddy.auth.UserRepository;
import com.budgetbuddy.category.CategoryEntity;
import com.budgetbuddy.category.CategoryRepository;
import com.budgetbuddy.event.dto.EventMemberSummaryDto;
import com.budgetbuddy.event.dto.TripMemberDto;
import com.budgetbuddy.transaction.TransactionEntity;
import com.budgetbuddy.transaction.TransactionRepository;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.*;

@Service
public class TripService {

    private EventExpenseAllocationService expenseAllocations;
    @Autowired
    public void setExpenseAllocations(EventExpenseAllocationService service) { expenseAllocations = service; }

    @jakarta.persistence.PersistenceContext
    private jakarta.persistence.EntityManager entityManager;

    private Optional<TripEntity> lockedTrip(Integer id) {
        Optional<TripEntity> value = tripRepository.findLockedById(id);
        value.ifPresent(entity -> { if (entityManager != null) entityManager.refresh(entity); });
        return value;
    }

    private Optional<TransactionEntity> lockedExpense(Integer id) {
        Optional<TransactionEntity> value = transactionRepository.findLockedById(id);
        value.ifPresent(entity -> { if (entityManager != null) entityManager.refresh(entity); });
        return value;
    }

    private com.budgetbuddy.payment.FinancialMutationGuard mutationGuard;
    @Autowired
    public void setMutationGuard(com.budgetbuddy.payment.FinancialMutationGuard guard) { mutationGuard = guard; }

    private com.budgetbuddy.payment.DebtQueryService debtQueries;

    @Autowired
    public void setDebtQueries(com.budgetbuddy.payment.DebtQueryService debtQueries) {
        this.debtQueries = debtQueries;
    }

    private final TripRepository tripRepository;
    private final GroupBudgetRepository groupBudgetRepository;
    private final GroupBudgetMemberRepository groupBudgetMemberRepository;
    private final GroupBudgetCategoryLimitRepository groupBudgetCategoryLimitRepository;
    private final UserRepository userRepository;
    private final CategoryRepository categoryRepository;
    private final TransactionRepository transactionRepository;
    private final GroupAlertEvaluationJobEnqueueService groupJobEnqueueService;
    private final EventExpenseSplitRepository eventExpenseSplitRepository;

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
                transactionRepository, null, null);
    }

    public TripService(
            TripRepository tripRepository,
            GroupBudgetRepository groupBudgetRepository,
            GroupBudgetMemberRepository groupBudgetMemberRepository,
            GroupBudgetCategoryLimitRepository groupBudgetCategoryLimitRepository,
            UserRepository userRepository,
            CategoryRepository categoryRepository,
            TransactionRepository transactionRepository,
            GroupAlertEvaluationJobEnqueueService groupJobEnqueueService
    ) {
        this(tripRepository, groupBudgetRepository, groupBudgetMemberRepository,
                groupBudgetCategoryLimitRepository, userRepository, categoryRepository,
                transactionRepository, groupJobEnqueueService, null);
    }

    @Autowired
    public TripService(
            TripRepository tripRepository,
            GroupBudgetRepository groupBudgetRepository,
            GroupBudgetMemberRepository groupBudgetMemberRepository,
            GroupBudgetCategoryLimitRepository groupBudgetCategoryLimitRepository,
            UserRepository userRepository,
            CategoryRepository categoryRepository,
            TransactionRepository transactionRepository,
            @Autowired(required = false) GroupAlertEvaluationJobEnqueueService groupJobEnqueueService,
            @Autowired(required = false) EventExpenseSplitRepository eventExpenseSplitRepository
    ) {
        this.tripRepository = tripRepository;
        this.groupBudgetRepository = groupBudgetRepository;
        this.groupBudgetMemberRepository = groupBudgetMemberRepository;
        this.groupBudgetCategoryLimitRepository = groupBudgetCategoryLimitRepository;
        this.userRepository = userRepository;
        this.categoryRepository = categoryRepository;
        this.transactionRepository = transactionRepository;
        this.groupJobEnqueueService = groupJobEnqueueService;
        this.eventExpenseSplitRepository = eventExpenseSplitRepository;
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
        if (mutationGuard != null) mutationGuard.forUser(currentUserId);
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
        groupBudget.setName(name);
        groupBudget.setTag("OTHER");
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

    public List<com.budgetbuddy.event.dto.TripDto> listTripDtosForUser(Integer currentUserId) {
        if (currentUserId == null) {
            throw new IllegalArgumentException("User ID cannot be null");
        }
        List<TripEntity> trips = tripRepository.findVisibleTripsByUserId(currentUserId);
        return trips.stream().map(trip -> {
            com.budgetbuddy.event.dto.TripDto dto = com.budgetbuddy.event.dto.TripDto.fromEntity(trip);
            if (trip.getGroupBudgetId() != null) {
                groupBudgetRepository.findById(trip.getGroupBudgetId()).ifPresent(gb -> {
                    dto.setTotalLimit(gb.getTotalLimit());
                });
                List<GroupBudgetMemberEntity> activeMembers = groupBudgetMemberRepository.findByGroupBudgetIdAndLeftAtIsNull(trip.getGroupBudgetId());
                List<com.budgetbuddy.event.dto.TripMemberDto> memberDtos = activeMembers.stream().map(m -> {
                    UserEntity user = userRepository.findById(m.getUserId()).orElse(null);
                    return com.budgetbuddy.event.dto.TripMemberDto.fromEntity(m, user);
                }).toList();
                dto.setMembers(memberDtos);
            }
            return dto;
        }).toList();
    }

    @Transactional(readOnly = true)
    public com.budgetbuddy.event.dto.TripDto toTripDto(TripEntity trip) {
        com.budgetbuddy.event.dto.TripDto dto = com.budgetbuddy.event.dto.TripDto.fromEntity(trip);
        groupBudgetRepository.findById(trip.getGroupBudgetId()).ifPresent(budget -> dto.setTotalLimit(budget.getTotalLimit()));
        dto.setMembers(groupBudgetMemberRepository.findByGroupBudgetIdAndLeftAtIsNull(trip.getGroupBudgetId())
                .stream().map(this::toMemberDto).toList());
        return dto;
    }

    @Transactional
    public TripEntity updateTrip(Integer tripId, Integer currentUserId, String name, LocalDate startDate, LocalDate endDate) {
        if (mutationGuard != null) mutationGuard.forEvent(tripId, currentUserId);
        TripEntity trip = lockedTrip(tripId)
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
        if (mutationGuard != null) mutationGuard.forEvent(tripId, currentUserId);
        TripEntity trip = lockedTrip(tripId)
                .orElseThrow(() -> new NoSuchElementException("Trip not found: " + tripId));
        checkOwnerAccess(trip.getGroupBudgetId(), currentUserId);

        Integer groupBudgetId = trip.getGroupBudgetId();
        if (debtQueries != null && debtQueries.listForEvent(tripId).stream()
                .anyMatch(debt -> debt.remainingAmount() != 0)) {
            throw new IllegalStateException("Settle outstanding obligations before archiving the event");
        }
        trip.archive();
        tripRepository.save(trip);
        GroupBudgetEntity group = groupBudgetRepository.findById(groupBudgetId).orElseThrow();
        group.archive();
        groupBudgetRepository.save(group);
    }

    @Transactional
    public GroupBudgetMemberEntity addMember(Integer tripId, Integer currentUserId, Integer newUserId) {
        if (mutationGuard != null) {
            mutationGuard.forEvent(tripId, currentUserId, newUserId);
            mutationGuard.requireActive(newUserId);
        }
        TripEntity trip = lockedTrip(tripId)
                .orElseThrow(() -> new NoSuchElementException("Trip not found: " + tripId));
        checkOwnerAccess(trip.getGroupBudgetId(), currentUserId);

        if (userRepository.findById(newUserId).filter(u -> u.getDeletedAt() == null).isEmpty()) {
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

    @Transactional(readOnly = true)
    public List<TripMemberDto> listActiveMemberDtos(Integer tripId, Integer currentUserId) {
        return listActiveMembers(tripId, currentUserId).stream()
                .map(this::toMemberDto)
                .toList();
    }

    @Transactional(readOnly = true)
    public TripMemberDto toMemberDto(GroupBudgetMemberEntity member) {
        UserEntity user = userRepository.findById(member.getUserId()).orElse(null);
        return TripMemberDto.fromEntity(member, user);
    }

    @Transactional
    public GroupBudgetMemberEntity addMemberByIdOrEmail(Integer tripId, Integer currentUserId, Integer newUserId, String email) {
        Integer resolvedUserId = newUserId;
        if (email != null && !email.isBlank()) {
            UserEntity target = userRepository.findByEmailIgnoreCase(email.trim())
                    .orElseThrow(() -> new NoSuchElementException("User not found with email: " + email.trim()));
            if (newUserId != null && !newUserId.equals(target.getId())) {
                throw new IllegalArgumentException("Member ID and email refer to different accounts");
            }
            resolvedUserId = target.getId();
        }
        if (resolvedUserId == null) {
            throw new IllegalArgumentException("Either userId or email must be provided");
        }
        return addMember(tripId, currentUserId, resolvedUserId);
    }

    @Transactional(readOnly = true)
    public List<TransactionEntity> getEventTransactions(Integer tripId, Integer currentUserId) {
        TripEntity trip = tripRepository.findById(tripId)
                .orElseThrow(() -> new NoSuchElementException("Trip not found: " + tripId));
        checkActiveMemberAccess(trip.getGroupBudgetId(), currentUserId);
        return transactionRepository.findByTripId(tripId);
    }

    @Transactional(readOnly = true, isolation = org.springframework.transaction.annotation.Isolation.REPEATABLE_READ)
    public List<EventMemberSummaryDto> getMemberSummaries(Integer tripId, Integer currentUserId) {
        TripEntity trip = tripRepository.findById(tripId)
                .orElseThrow(() -> new NoSuchElementException("Trip not found: " + tripId));
        checkActiveMemberAccess(trip.getGroupBudgetId(), currentUserId);

        List<GroupBudgetMemberEntity> members = groupBudgetMemberRepository.findByGroupBudgetId(trip.getGroupBudgetId());
        List<TransactionEntity> txs = transactionRepository.findByTripId(tripId);
        Map<Integer, TransactionEntity> byId = new HashMap<>();
        Map<Integer, Long> paid = new HashMap<>();
        Map<Integer, Integer> counts = new HashMap<>();
        for (TransactionEntity tx : txs) {
            byId.put(tx.getId(), tx);
            paid.merge(payer(tx), tx.getAmount(), Math::addExact);
            counts.merge(payer(tx), 1, Integer::sum);
        }
        Map<Integer, Long> shares = new HashMap<>();
        Map<Integer, Long> payables = new HashMap<>();
        Map<Integer, Long> receivables = new HashMap<>();
        Set<Integer> allocated = new HashSet<>();
        List<EventExpenseSplitEntity> splits = eventExpenseSplitRepository == null ? List.of()
                : eventExpenseSplitRepository.findByTripId(tripId);
        for (EventExpenseSplitEntity split : splits) {
            TransactionEntity tx = byId.get(split.getTransactionId());
            if (tx == null) throw new IllegalStateException("Expense allocation has an inconsistent event association");
            allocated.add(tx.getId());
            shares.merge(split.getUserId(), split.getShareAmount(), Math::addExact);
            if (debtQueries == null && !split.isSettled() && !split.getUserId().equals(payer(tx))) {
                payables.merge(split.getUserId(), split.getShareAmount(), Math::addExact);
                receivables.merge(payer(tx), split.getShareAmount(), Math::addExact);
            }
        }
        if (debtQueries != null) {
            for (com.budgetbuddy.payment.DebtBalance debt : debtQueries.listForEvent(tripId)) {
                payables.merge(debt.debtorUserId(), debt.remainingAmount(), Math::addExact);
                receivables.merge(debt.creditorUserId(), debt.remainingAmount(), Math::addExact);
            }
        }
        Map<Integer, Long> unallocated = new HashMap<>();
        for (TransactionEntity tx : txs) {
            if (!allocated.contains(tx.getId())) unallocated.merge(payer(tx), tx.getAmount(), Math::addExact);
        }
        Map<Integer, GroupBudgetMemberEntity> allMembers = new TreeMap<>();
        for (GroupBudgetMemberEntity member : members) allMembers.put(member.getUserId(), member);
        Set<Integer> historicalIds = new HashSet<>(paid.keySet());
        historicalIds.addAll(shares.keySet());
        for (Integer uid : historicalIds) allMembers.putIfAbsent(uid,
                new GroupBudgetMemberEntity(trip.getGroupBudgetId(), uid, "MEMBER", null));
        List<EventMemberSummaryDto> summaries = new ArrayList<>();
        for (Map.Entry<Integer, GroupBudgetMemberEntity> entry : allMembers.entrySet()) {
            Integer uid = entry.getKey();
            UserEntity user = userRepository.findById(uid).orElse(null);
            long totalPaid = paid.getOrDefault(uid, 0L);
            long share = shares.getOrDefault(uid, 0L);
            EventMemberSummaryDto summary = new EventMemberSummaryDto(uid,
                    user == null ? "Member #" + uid : user.getName(), user == null ? null : user.getEmail(),
                    entry.getValue().getRole(), totalPaid, share, totalPaid - share, counts.getOrDefault(uid, 0));
            summary.setOutstandingPayable(payables.getOrDefault(uid, 0L));
            summary.setOutstandingReceivable(receivables.getOrDefault(uid, 0L));
            summary.setUnallocatedAmount(unallocated.getOrDefault(uid, 0L));
            summary.setActive(members.stream().anyMatch(member -> uid.equals(member.getUserId()) && member.getLeftAt() == null));
            summaries.add(summary);
        }
        return summaries;
    }

    @Transactional
    public int settleEvent(Integer tripId, Integer currentUserId, Integer memberUserId) {
        if (mutationGuard != null) mutationGuard.forEvent(tripId, currentUserId, memberUserId);
        TripEntity trip = lockedTrip(tripId)
                .orElseThrow(() -> new NoSuchElementException("Event not found"));
        checkOwnerAccess(trip.getGroupBudgetId(), currentUserId);
        if (memberUserId == null) throw new IllegalArgumentException("Choose a member to settle");
        if (!groupBudgetMemberRepository.existsByGroupBudgetIdAndUserId(trip.getGroupBudgetId(), memberUserId)) {
            throw new IllegalArgumentException("Settlement target must be an event member");
        }
        throw new IllegalStateException("SETTLEMENT_FLOW_REPLACED: pay an individual debt through the wallet payment endpoint");
    }

    private Integer payer(TransactionEntity tx) {
        return tx.getPaidByUserId() == null ? tx.getUserId() : tx.getPaidByUserId();
    }

    @Transactional
    public TripEntity transferOwnership(Integer tripId, Integer currentUserId, Integer newOwnerId) {
        if (mutationGuard != null) {
            mutationGuard.forEvent(tripId, currentUserId, newOwnerId);
            mutationGuard.requireActive(newOwnerId);
        }
        TripEntity trip = lockedTrip(tripId)
                .orElseThrow(() -> new NoSuchElementException("Event not found"));
        checkOwnerAccess(trip.getGroupBudgetId(), currentUserId);
        if (Objects.equals(currentUserId, newOwnerId)) return trip;
        GroupBudgetMemberEntity successor = groupBudgetMemberRepository
                .findByGroupBudgetIdAndUserIdAndLeftAtIsNull(trip.getGroupBudgetId(), newOwnerId)
                .orElseThrow(() -> new IllegalArgumentException("New owner must be an active event member"));
        GroupBudgetMemberEntity previous = groupBudgetMemberRepository
                .findByGroupBudgetIdAndUserIdAndLeftAtIsNull(trip.getGroupBudgetId(), currentUserId).orElseThrow();
        previous.setRole("MEMBER");
        groupBudgetMemberRepository.saveAndFlush(previous);
        successor.setRole("OWNER");
        groupBudgetMemberRepository.save(successor);
        GroupBudgetEntity budget = groupBudgetRepository.findById(trip.getGroupBudgetId()).orElseThrow();
        budget.setOwnerId(newOwnerId);
        groupBudgetRepository.save(budget);
        trip.setCreatedBy(newOwnerId);
        return tripRepository.save(trip);
    }

    public List<EventExpenseSplitEntity> getExpenseSplits(Integer tripId, Integer txId, Integer currentUserId) {
        getTripById(tripId, currentUserId);
        TransactionEntity tx = transactionRepository.findById(txId).orElseThrow(() -> new NoSuchElementException("Expense not found"));
        if (!Objects.equals(tx.getTripId(), tripId)) throw new IllegalArgumentException("Expense belongs to a different event");
        return eventExpenseSplitRepository.findByTransactionId(txId);
    }

    @Transactional
    public GroupBudgetMemberEntity removeMember(Integer tripId, Integer currentUserId, Integer targetUserId) {
        if (mutationGuard != null) mutationGuard.forEvent(tripId, currentUserId, targetUserId);
        TripEntity trip = lockedTrip(tripId)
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
        if (mutationGuard != null) mutationGuard.forEvent(tripId, currentUserId);
        TripEntity trip = lockedTrip(tripId)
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
        if (mutationGuard != null) mutationGuard.forEvent(tripId, currentUserId);
        TripEntity trip = lockedTrip(tripId)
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
        if (mutationGuard != null) mutationGuard.forEvent(tripId, currentUserId);
        TripEntity trip = lockedTrip(tripId)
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
        if (mutationGuard != null) mutationGuard.forEvent(tripId, currentUserId);
        TripEntity trip = lockedTrip(tripId)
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
        if (mutationGuard != null) mutationGuard.forExpenseActor(transactionId, tripId, currentUserId);
        TransactionEntity tx = lockedExpense(transactionId)
                .orElseThrow(() -> new NoSuchElementException("Transaction not found: " + transactionId));

        if (!tx.getUserId().equals(currentUserId)) {
            throw new SecurityException("Cannot attach another user's transaction");
        }

        TripEntity trip = tripRepository.findById(tripId)
                .orElseThrow(() -> new NoSuchElementException("Trip not found: " + tripId));
        checkActiveMemberAccess(trip.getGroupBudgetId(), currentUserId);

        if (Objects.equals(tx.getTripId(), tripId)) return tx;
        EventExpenseAllocationService allocation = expenseAllocations != null ? expenseAllocations
                : new EventExpenseAllocationService(tripRepository, groupBudgetMemberRepository, eventExpenseSplitRepository);
        allocation.assertEditable(tx);
        Integer oldTripId = tx.getTripId();
        allocation.removeSplits(tx);
        tx.setTripId(tripId);
        TransactionEntity saved = transactionRepository.saveAndFlush(tx);
        allocation.replaceSplits(saved, "EQUAL", null, null);
        if (oldTripId != null && !oldTripId.equals(tripId)) {
            tripRepository.findById(oldTripId).ifPresent(t -> enqueueGroupJob(t.getGroupBudgetId()));
        }
        enqueueGroupJob(trip.getGroupBudgetId());
        return saved;
    }

    @Transactional
    public TransactionEntity detachTransaction(Integer tripId, Integer transactionId, Integer currentUserId) {
        if (mutationGuard != null) mutationGuard.forExpenseActor(transactionId, tripId, currentUserId);
        TransactionEntity tx = lockedExpense(transactionId)
                .orElseThrow(() -> new NoSuchElementException("Transaction not found: " + transactionId));

        if (!tx.getUserId().equals(currentUserId)) {
            throw new SecurityException("Cannot detach another user's transaction");
        }

        if (tripId != null) {
            if (tx.getTripId() == null || !tx.getTripId().equals(tripId)) {
                throw new IllegalArgumentException("Transaction " + transactionId + " is not attached to trip " + tripId);
            }
        }

        EventExpenseAllocationService allocation = expenseAllocations != null ? expenseAllocations
                : new EventExpenseAllocationService(tripRepository, groupBudgetMemberRepository, eventExpenseSplitRepository);
        allocation.removeSplits(tx);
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
