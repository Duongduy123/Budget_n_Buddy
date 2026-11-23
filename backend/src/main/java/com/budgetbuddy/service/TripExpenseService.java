package com.budgetbuddy.service;

import com.budgetbuddy.dto.SplitSummaryDto;
import com.budgetbuddy.dto.TripExpenseDto;
import com.budgetbuddy.dto.TripExpenseRequest;
import com.budgetbuddy.entity.GroupBudgetMemberEntity;
import com.budgetbuddy.entity.TripEntity;
import com.budgetbuddy.entity.TripExpenseEntity;
import com.budgetbuddy.entity.UserEntity;
import com.budgetbuddy.repository.GroupBudgetMemberRepository;
import com.budgetbuddy.repository.TripExpenseRepository;
import com.budgetbuddy.repository.TripRepository;
import com.budgetbuddy.repository.UserRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.time.format.DateTimeParseException;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.NoSuchElementException;
import java.util.Set;

/**
 * Trip expenses, split bill and settlement (ported from the group_management branch onto B's
 * Integer-id / group-budget-membership model).
 *
 * Authorization: the caller must be an ACTIVE member of the trip's group budget. Payer and split members
 * must also be active members. Only the creator of an expense or the trip OWNER may edit/delete it.
 */
@Service
public class TripExpenseService {

    /** Rough upper bound for a base64 receipt (about 5 MB of image data). */
    static final int MAX_RECEIPT_CHARS = 7_000_000;

    private final TripRepository tripRepository;
    private final TripExpenseRepository tripExpenseRepository;
    private final GroupBudgetMemberRepository memberRepository;
    private final UserRepository userRepository;

    public TripExpenseService(TripRepository tripRepository,
                              TripExpenseRepository tripExpenseRepository,
                              GroupBudgetMemberRepository memberRepository,
                              UserRepository userRepository) {
        this.tripRepository = tripRepository;
        this.tripExpenseRepository = tripExpenseRepository;
        this.memberRepository = memberRepository;
        this.userRepository = userRepository;
    }

    @Transactional(readOnly = true)
    public List<TripExpenseDto> list(Integer tripId, Integer currentUserId) {
        TripEntity trip = requireTrip(tripId);
        requireActiveMember(trip, currentUserId);
        List<TripExpenseEntity> entities = tripExpenseRepository.findByTripIdOrderByExpenseDateDescIdDesc(tripId);
        Map<Integer, String> names = namesFor(trip, entities);
        List<TripExpenseDto> dtos = new ArrayList<>();
        for (TripExpenseEntity e : entities) dtos.add(TripExpenseDto.fromEntity(e, names));
        return dtos;
    }

    @Transactional
    public TripExpenseDto create(Integer tripId, Integer currentUserId, TripExpenseRequest req) {
        TripEntity trip = requireTrip(tripId);
        requireActiveMember(trip, currentUserId);
        TripExpenseEntity entity = new TripExpenseEntity();
        entity.setTripId(tripId);
        entity.setCreatedBy(currentUserId);
        apply(entity, trip, currentUserId, req);
        TripExpenseEntity saved = tripExpenseRepository.save(entity);
        return TripExpenseDto.fromEntity(saved, namesFor(trip, List.of(saved)));
    }

    @Transactional
    public TripExpenseDto update(Integer tripId, Integer expenseId, Integer currentUserId, TripExpenseRequest req) {
        TripEntity trip = requireTrip(tripId);
        requireActiveMember(trip, currentUserId);
        TripExpenseEntity entity = requireExpense(tripId, expenseId);
        requireCreatorOrOwner(trip, entity, currentUserId);
        apply(entity, trip, currentUserId, req);
        TripExpenseEntity saved = tripExpenseRepository.save(entity);
        return TripExpenseDto.fromEntity(saved, namesFor(trip, List.of(saved)));
    }

    @Transactional
    public void delete(Integer tripId, Integer expenseId, Integer currentUserId) {
        TripEntity trip = requireTrip(tripId);
        requireActiveMember(trip, currentUserId);
        TripExpenseEntity entity = requireExpense(tripId, expenseId);
        requireCreatorOrOwner(trip, entity, currentUserId);
        tripExpenseRepository.delete(entity);
    }

    @Transactional(readOnly = true)
    public SplitSummaryDto splitSummary(Integer tripId, Integer currentUserId) {
        TripEntity trip = requireTrip(tripId);
        requireActiveMember(trip, currentUserId);
        List<TripExpenseEntity> entities = tripExpenseRepository.findByTripIdOrderByExpenseDateDescIdDesc(tripId);
        Map<Integer, String> names = namesFor(trip, entities);
        List<Integer> memberIds = activeMemberIds(trip);

        List<SplitCalculator.ExpenseInput> inputs = new ArrayList<>();
        for (TripExpenseEntity e : entities) {
            inputs.add(new SplitCalculator.ExpenseInput(e.getAmount(), e.getPayerUserId(), e.getSplitMemberIds()));
        }
        return SplitCalculator.compute(memberIds, names, inputs);
    }

    // ── helpers ───────────────────────────────────────────────────────────────

    private void apply(TripExpenseEntity entity, TripEntity trip, Integer currentUserId, TripExpenseRequest req) {
        if (req.getTitle() == null || req.getTitle().trim().isEmpty()) {
            throw new IllegalArgumentException("Expense title cannot be blank");
        }
        if (req.getAmount() == null || req.getAmount() <= 0) {
            throw new IllegalArgumentException("Amount must be a positive whole VND value");
        }
        String receipt = req.getReceiptImageBase64();
        if (receipt != null && receipt.length() > MAX_RECEIPT_CHARS) {
            throw new IllegalArgumentException("Receipt image is too large (max about 5 MB)");
        }

        Set<Integer> members = new LinkedHashSet<>(activeMemberIds(trip));
        Integer payer = req.getPayerUserId() != null ? req.getPayerUserId() : currentUserId;
        if (!members.contains(payer)) {
            throw new IllegalArgumentException("Payer must be an active member of the trip");
        }

        Set<Integer> splits = new LinkedHashSet<>();
        if (req.getSplitMembers() != null) {
            for (Integer uid : req.getSplitMembers()) {
                if (uid == null || !members.contains(uid)) {
                    throw new IllegalArgumentException("Split members must be active members of the trip");
                }
                splits.add(uid);
            }
        }
        if (splits.isEmpty()) {
            splits.addAll(members);
        }

        entity.setTitle(req.getTitle().trim());
        entity.setAmount(req.getAmount());
        entity.setCategory(req.getCategory() == null || req.getCategory().isBlank() ? "other" : req.getCategory().trim());
        entity.setPayerUserId(payer);
        entity.setExpenseDate(parseDate(req.getDate(), entity.getExpenseDate()));
        entity.setReceiptImageBase64(receipt == null || receipt.isBlank() ? null : receipt);
        entity.getSplitMemberIds().clear();
        entity.getSplitMemberIds().addAll(splits);
    }

    /** Parses ISO-8601 with or without offset; result is UTC-normalized. Falls back to the previous value or now. */
    static LocalDateTime parseDate(String raw, LocalDateTime fallback) {
        if (raw == null || raw.isBlank()) {
            return fallback != null ? fallback : LocalDateTime.now(ZoneOffset.UTC);
        }
        String value = raw.trim();
        try {
            return OffsetDateTime.parse(value).withOffsetSameInstant(ZoneOffset.UTC).toLocalDateTime();
        } catch (DateTimeParseException ignored) {
            // no offset in the string
        }
        try {
            return LocalDateTime.parse(value);
        } catch (DateTimeParseException ex) {
            throw new IllegalArgumentException("Invalid date, expected ISO-8601: " + raw);
        }
    }

    private TripEntity requireTrip(Integer tripId) {
        return tripRepository.findById(tripId)
                .orElseThrow(() -> new NoSuchElementException("Trip not found: " + tripId));
    }

    private TripExpenseEntity requireExpense(Integer tripId, Integer expenseId) {
        return tripExpenseRepository.findByIdAndTripId(expenseId, tripId)
                .orElseThrow(() -> new NoSuchElementException("Trip expense not found: " + expenseId));
    }

    private void requireActiveMember(TripEntity trip, Integer userId) {
        if (userId == null || !memberRepository.existsByGroupBudgetIdAndUserIdAndLeftAtIsNull(trip.getGroupBudgetId(), userId)) {
            throw new SecurityException("User is not an active member of this trip");
        }
    }

    private void requireCreatorOrOwner(TripEntity trip, TripExpenseEntity expense, Integer userId) {
        if (userId.equals(expense.getCreatedBy())) return;
        boolean owner = memberRepository
                .findByGroupBudgetIdAndUserIdAndLeftAtIsNull(trip.getGroupBudgetId(), userId)
                .map(m -> "OWNER".equals(m.getRole()))
                .orElse(false);
        if (!owner) {
            throw new SecurityException("Only the expense creator or the trip owner can modify this expense");
        }
    }

    private List<Integer> activeMemberIds(TripEntity trip) {
        List<Integer> ids = new ArrayList<>();
        for (GroupBudgetMemberEntity m : memberRepository.findByGroupBudgetIdAndLeftAtIsNull(trip.getGroupBudgetId())) {
            ids.add(m.getUserId());
        }
        return ids;
    }

    private Map<Integer, String> namesFor(TripEntity trip, List<TripExpenseEntity> expenses) {
        Set<Integer> ids = new LinkedHashSet<>(activeMemberIds(trip));
        for (TripExpenseEntity e : expenses) {
            ids.add(e.getPayerUserId());
            ids.addAll(e.getSplitMemberIds());
        }
        Map<Integer, String> names = new LinkedHashMap<>();
        for (UserEntity u : userRepository.findAllById(ids)) {
            names.put(u.getId(), u.getName());
        }
        return names;
    }
}
