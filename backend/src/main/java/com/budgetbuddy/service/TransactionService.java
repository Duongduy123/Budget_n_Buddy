package com.budgetbuddy.service;

import com.budgetbuddy.dto.SpendingSummaryDto;
import com.budgetbuddy.entity.CategoryEntity;
import com.budgetbuddy.entity.TransactionEntity;
import com.budgetbuddy.entity.TripEntity;
import com.budgetbuddy.repository.CategoryRepository;
import com.budgetbuddy.repository.GroupBudgetMemberRepository;
import com.budgetbuddy.repository.TransactionRepository;
import com.budgetbuddy.repository.TripRepository;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.YearMonth;
import java.util.*;

@Service
public class TransactionService {

    private final TransactionRepository transactionRepository;
    private final CategoryRepository categoryRepository;
    private final TripRepository tripRepository;
    private final GroupBudgetMemberRepository groupBudgetMemberRepository;
    private final AlertEvaluationJobEnqueueService jobEnqueueService;
    private final GroupAlertEvaluationJobEnqueueService groupJobEnqueueService;

    public TransactionService(TransactionRepository transactionRepository, CategoryRepository categoryRepository) {
        this.transactionRepository = Objects.requireNonNull(transactionRepository, "transactionRepository cannot be null");
        this.categoryRepository = Objects.requireNonNull(categoryRepository, "categoryRepository cannot be null");
        this.tripRepository = null;
        this.groupBudgetMemberRepository = null;
        this.jobEnqueueService = null;
        this.groupJobEnqueueService = null;
    }

    public TransactionService(
            TransactionRepository transactionRepository,
            CategoryRepository categoryRepository,
            TripRepository tripRepository,
            GroupBudgetMemberRepository groupBudgetMemberRepository
    ) {
        this.transactionRepository = Objects.requireNonNull(transactionRepository, "transactionRepository cannot be null");
        this.categoryRepository = Objects.requireNonNull(categoryRepository, "categoryRepository cannot be null");
        this.tripRepository = tripRepository;
        this.groupBudgetMemberRepository = groupBudgetMemberRepository;
        this.jobEnqueueService = null;
        this.groupJobEnqueueService = null;
    }

    public TransactionService(
            TransactionRepository transactionRepository,
            CategoryRepository categoryRepository,
            TripRepository tripRepository,
            GroupBudgetMemberRepository groupBudgetMemberRepository,
            AlertEvaluationJobEnqueueService jobEnqueueService
    ) {
        this(transactionRepository, categoryRepository, tripRepository, groupBudgetMemberRepository, jobEnqueueService, null);
    }

    @Autowired
    public TransactionService(
            TransactionRepository transactionRepository,
            CategoryRepository categoryRepository,
            TripRepository tripRepository,
            GroupBudgetMemberRepository groupBudgetMemberRepository,
            AlertEvaluationJobEnqueueService jobEnqueueService,
            @Autowired(required = false) GroupAlertEvaluationJobEnqueueService groupJobEnqueueService
    ) {
        this.transactionRepository = Objects.requireNonNull(transactionRepository, "transactionRepository cannot be null");
        this.categoryRepository = Objects.requireNonNull(categoryRepository, "categoryRepository cannot be null");
        this.tripRepository = tripRepository;
        this.groupBudgetMemberRepository = groupBudgetMemberRepository;
        this.jobEnqueueService = Objects.requireNonNull(jobEnqueueService, "jobEnqueueService cannot be null");
        this.groupJobEnqueueService = groupJobEnqueueService;
    }

    private void enqueueJob(Integer userId, LocalDate budgetMonth) {
        if (jobEnqueueService == null) {
            throw new IllegalStateException("AlertEvaluationJobEnqueueService is required to perform financial mutations");
        }
        jobEnqueueService.enqueue(userId, budgetMonth);
    }

    private void enqueueGroupJobForTrip(Integer tripId) {
        if (tripId != null && groupJobEnqueueService != null && tripRepository != null) {
            tripRepository.findById(tripId).ifPresent(trip -> {
                if (trip.getGroupBudgetId() != null) {
                    groupJobEnqueueService.enqueue(trip.getGroupBudgetId());
                }
            });
        }
    }

    public List<TransactionEntity> getTransactions(Integer userId, Integer year, Integer month) {
        if (year != null && month != null) {
            YearMonth ym = YearMonth.of(year, month);
            LocalDateTime startDate = ym.atDay(1).atStartOfDay();
            LocalDateTime endDate = ym.plusMonths(1).atDay(1).atStartOfDay();
            return transactionRepository.findByUserIdAndDateRange(userId, startDate, endDate);
        }
        return transactionRepository.findByUserIdOrderByDateDesc(userId);
    }

    public List<TransactionEntity> getTransactionsByDateRange(Integer userId, LocalDateTime startDate, LocalDateTime endDate) {
        return transactionRepository.findByUserIdAndDateRange(userId, startDate, endDate);
    }

    public Optional<TransactionEntity> getTransactionById(Integer id) {
        return transactionRepository.findById(id);
    }

    @Transactional
    public TransactionEntity createTransaction(TransactionEntity transaction) {
        if (transaction.getAmount() == null || transaction.getAmount() <= 0) {
            throw new IllegalArgumentException("Transaction amount must be positive whole VND");
        }
        if (transaction.getDate() == null) {
            transaction.setDate(LocalDateTime.now());
        }

        // Validate category ownership
        if (transaction.getCategoryId() != null) {
            CategoryEntity cat = categoryRepository.findById(transaction.getCategoryId())
                    .orElseThrow(() -> new IllegalArgumentException("Category not found: " + transaction.getCategoryId()));

            if (cat.getUserId() != null && !cat.getUserId().equals(transaction.getUserId())) {
                throw new SecurityException("User is not authorized to use category owned by another user: " + transaction.getCategoryId());
            }
        }

        // Validate trip membership if attaching to a trip
        if (transaction.getTripId() != null) {
            if (tripRepository == null || groupBudgetMemberRepository == null) {
                throw new IllegalStateException("Trip repository dependencies are required to validate trip transactions");
            }
            if (transaction.getUserId() == null) {
                throw new IllegalArgumentException("Transaction userId cannot be null");
            }
            TripEntity trip = tripRepository.findById(transaction.getTripId())
                    .orElseThrow(() -> new IllegalArgumentException("Trip not found: " + transaction.getTripId()));
            boolean isMember = groupBudgetMemberRepository.existsByGroupBudgetIdAndUserIdAndLeftAtIsNull(
                    trip.getGroupBudgetId(), transaction.getUserId());
            if (!isMember) {
                throw new SecurityException("User is not an active member of trip: " + transaction.getTripId());
            }
        }

        TransactionEntity saved = transactionRepository.save(transaction);
        LocalDate budgetMonth = saved.getDate().toLocalDate().withDayOfMonth(1);
        enqueueJob(saved.getUserId(), budgetMonth);
        enqueueGroupJobForTrip(saved.getTripId());
        return saved;
    }

    @Transactional
    public TransactionEntity updateTransaction(Integer id, TransactionEntity updated) {
        TransactionEntity existing = transactionRepository.findById(id)
                .orElseThrow(() -> new NoSuchElementException("Transaction not found: " + id));

        Integer userId = existing.getUserId();
        LocalDate oldMonth = existing.getDate().toLocalDate().withDayOfMonth(1);
        Integer oldTripId = existing.getTripId();

        if (updated.getCategoryId() != null) {
            CategoryEntity cat = categoryRepository.findById(updated.getCategoryId())
                    .orElseThrow(() -> new IllegalArgumentException("Category not found: " + updated.getCategoryId()));
            if (cat.getUserId() != null && !cat.getUserId().equals(existing.getUserId())) {
                throw new SecurityException("User is not authorized to use category owned by another user: " + updated.getCategoryId());
            }
            existing.setCategoryId(updated.getCategoryId());
        }

        if (updated.getAmount() != null && updated.getAmount() > 0) {
            existing.setAmount(updated.getAmount());
        }
        if (updated.getDate() != null) {
            existing.setDate(updated.getDate());
        }
        if (updated.getNote() != null) {
            existing.setNote(updated.getNote());
        }
        if (updated.getTitle() != null) {
            existing.setTitle(updated.getTitle());
        }
        if (updated.getPaymentMethod() != null) {
            existing.setPaymentMethod(updated.getPaymentMethod());
        }
        if (updated.getTripId() != null) {
            if (tripRepository == null || groupBudgetMemberRepository == null) {
                throw new IllegalStateException("Trip repository dependencies are required to validate trip transactions");
            }
            TripEntity trip = tripRepository.findById(updated.getTripId())
                    .orElseThrow(() -> new IllegalArgumentException("Trip not found: " + updated.getTripId()));
            boolean isMember = groupBudgetMemberRepository.existsByGroupBudgetIdAndUserIdAndLeftAtIsNull(
                    trip.getGroupBudgetId(), existing.getUserId());
            if (!isMember) {
                throw new SecurityException("User is not an active member of trip: " + updated.getTripId());
            }
            existing.setTripId(updated.getTripId());
        }

        TransactionEntity saved = transactionRepository.save(existing);
        LocalDate newMonth = saved.getDate().toLocalDate().withDayOfMonth(1);

        enqueueJob(userId, oldMonth);
        if (!newMonth.equals(oldMonth)) {
            enqueueJob(userId, newMonth);
        }
        enqueueGroupJobForTrip(oldTripId);
        if (saved.getTripId() != null && !Objects.equals(saved.getTripId(), oldTripId)) {
            enqueueGroupJobForTrip(saved.getTripId());
        }

        return saved;
    }

    @Transactional
    public TransactionEntity attachTransactionToTrip(Integer transactionId, Integer tripId, Integer currentUserId) {
        if (tripId == null) {
            throw new IllegalArgumentException("tripId cannot be null");
        }
        if (currentUserId == null) {
            throw new IllegalArgumentException("currentUserId cannot be null");
        }
        if (tripRepository == null || groupBudgetMemberRepository == null) {
            throw new IllegalStateException("Trip repository dependencies are required to validate trip transactions");
        }
        TransactionEntity existing = transactionRepository.findById(transactionId)
                .orElseThrow(() -> new NoSuchElementException("Transaction not found: " + transactionId));
        if (!existing.getUserId().equals(currentUserId)) {
            throw new SecurityException("Cannot attach another user's transaction");
        }
        TripEntity trip = tripRepository.findById(tripId)
                .orElseThrow(() -> new NoSuchElementException("Trip not found: " + tripId));
        boolean isMember = groupBudgetMemberRepository.existsByGroupBudgetIdAndUserIdAndLeftAtIsNull(
                trip.getGroupBudgetId(), currentUserId);
        if (!isMember) {
            throw new SecurityException("User is not an active member of trip: " + tripId);
        }
        Integer oldTripId = existing.getTripId();
        existing.setTripId(tripId);
        TransactionEntity saved = transactionRepository.save(existing);
        enqueueJob(saved.getUserId(), saved.getDate().toLocalDate().withDayOfMonth(1));
        enqueueGroupJobForTrip(oldTripId);
        if (saved.getTripId() != null && !Objects.equals(saved.getTripId(), oldTripId)) {
            enqueueGroupJobForTrip(saved.getTripId());
        }
        return saved;
    }

    @Transactional
    public TransactionEntity detachTransactionFromTrip(Integer tripId, Integer transactionId, Integer currentUserId) {
        if (currentUserId == null) {
            throw new IllegalArgumentException("currentUserId cannot be null");
        }
        TransactionEntity existing = transactionRepository.findById(transactionId)
                .orElseThrow(() -> new NoSuchElementException("Transaction not found: " + transactionId));
        if (!existing.getUserId().equals(currentUserId)) {
            throw new SecurityException("Cannot detach another user's transaction");
        }
        if (tripId != null) {
            if (existing.getTripId() == null || !existing.getTripId().equals(tripId)) {
                throw new IllegalArgumentException("Transaction " + transactionId + " is not attached to trip " + tripId);
            }
        }
        Integer oldTripId = existing.getTripId();
        existing.setTripId(null);
        TransactionEntity saved = transactionRepository.save(existing);
        enqueueJob(saved.getUserId(), saved.getDate().toLocalDate().withDayOfMonth(1));
        enqueueGroupJobForTrip(oldTripId);
        return saved;
    }

    @Transactional
    public TransactionEntity detachTransactionFromTrip(Integer transactionId, Integer currentUserId) {
        return detachTransactionFromTrip(null, transactionId, currentUserId);
    }

    @Transactional
    public void deleteTransaction(Integer id) {
        TransactionEntity existing = transactionRepository.findById(id)
                .orElseThrow(() -> new NoSuchElementException("Transaction not found: " + id));
        Integer userId = existing.getUserId();
        LocalDate budgetMonth = existing.getDate().toLocalDate().withDayOfMonth(1);
        Integer oldTripId = existing.getTripId();

        transactionRepository.delete(existing);
        enqueueJob(userId, budgetMonth);
        enqueueGroupJobForTrip(oldTripId);
    }

    public SpendingSummaryDto getSpendingSummary(Integer userId, int year, int month) {
        YearMonth ym = YearMonth.of(year, month);
        LocalDateTime startDate = ym.atDay(1).atStartOfDay();
        LocalDateTime endDate = ym.plusMonths(1).atDay(1).atStartOfDay();

        Long totalSpending = transactionRepository.sumAmountByUserIdAndDateRange(userId, startDate, endDate);
        List<Object[]> categorySums = transactionRepository.sumAmountByCategoryAndDateRange(userId, startDate, endDate);

        Map<Integer, Long> categoryMap = new HashMap<>();
        for (Object[] row : categorySums) {
            Integer catId = (Integer) row[0];
            Long sum = (Long) row[1];
            categoryMap.put(catId, sum);
        }

        List<TransactionEntity> list = transactionRepository.findByUserIdAndDateRange(userId, startDate, endDate);
        return new SpendingSummaryDto(totalSpending != null ? totalSpending : 0L, list.size(), categoryMap);
    }
}
