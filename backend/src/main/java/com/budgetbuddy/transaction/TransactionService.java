package com.budgetbuddy.transaction;

import com.budgetbuddy.alert.AlertEvaluationJobEnqueueService;
import com.budgetbuddy.alert.GroupAlertEvaluationJobEnqueueService;
import com.budgetbuddy.budget.BudgetEntity;
import com.budgetbuddy.budget.BudgetRepository;
import com.budgetbuddy.category.CategoryEntity;
import com.budgetbuddy.category.CategoryRepository;
import com.budgetbuddy.event.GroupBudgetMemberRepository;
import com.budgetbuddy.event.EventExpenseAllocationService;
import com.budgetbuddy.event.TripEntity;
import com.budgetbuddy.event.TripRepository;
import com.budgetbuddy.transaction.dto.FinancialAnalyticsDto;
import com.budgetbuddy.transaction.dto.SpendingSummaryDto;
import com.budgetbuddy.wallet.WalletEntity;
import com.budgetbuddy.wallet.WalletRepository;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.YearMonth;
import java.time.format.DateTimeFormatter;
import java.util.*;

@Service
public class TransactionService {

    @jakarta.persistence.PersistenceContext
    private jakarta.persistence.EntityManager entityManager;

    private Optional<TransactionEntity> lockedExpense(Integer id) {
        Optional<TransactionEntity> value = transactionRepository.findLockedById(id);
        value.ifPresent(entity -> { if (entityManager != null) entityManager.refresh(entity); });
        return value;
    }

    private com.budgetbuddy.payment.FinancialMutationGuard mutationGuard;
    @Autowired
    public void setMutationGuard(com.budgetbuddy.payment.FinancialMutationGuard guard) { mutationGuard = guard; }

    private TransactionScopeNormalizer scopeNormalizer;
    @Autowired public void setScopeNormalizer(TransactionScopeNormalizer normalizer) { scopeNormalizer=normalizer; }
    private final TransactionRepository transactionRepository;
    private final CategoryRepository categoryRepository;
    private final TripRepository tripRepository;
    private final GroupBudgetMemberRepository groupBudgetMemberRepository;
    private final AlertEvaluationJobEnqueueService jobEnqueueService;
    private final GroupAlertEvaluationJobEnqueueService groupJobEnqueueService;
    private final WalletRepository walletRepository;
    private final BudgetRepository budgetRepository;
    private EventExpenseAllocationService allocations;

    @Autowired
    public void setAllocations(EventExpenseAllocationService allocations) {
        this.allocations = allocations;
    }

    public TransactionService(TransactionRepository transactionRepository, CategoryRepository categoryRepository) {
        this(transactionRepository, categoryRepository, null, null, null, null, null, null);
    }

    public TransactionService(
            TransactionRepository transactionRepository,
            CategoryRepository categoryRepository,
            TripRepository tripRepository,
            GroupBudgetMemberRepository groupBudgetMemberRepository
    ) {
        this(transactionRepository, categoryRepository, tripRepository, groupBudgetMemberRepository, null, null, null, null);
    }

    public TransactionService(
            TransactionRepository transactionRepository,
            CategoryRepository categoryRepository,
            TripRepository tripRepository,
            GroupBudgetMemberRepository groupBudgetMemberRepository,
            AlertEvaluationJobEnqueueService jobEnqueueService
    ) {
        this(transactionRepository, categoryRepository, tripRepository, groupBudgetMemberRepository, jobEnqueueService, null, null, null);
    }

    public TransactionService(
            TransactionRepository transactionRepository,
            CategoryRepository categoryRepository,
            TripRepository tripRepository,
            GroupBudgetMemberRepository groupBudgetMemberRepository,
            AlertEvaluationJobEnqueueService jobEnqueueService,
            GroupAlertEvaluationJobEnqueueService groupJobEnqueueService
    ) {
        this(transactionRepository, categoryRepository, tripRepository, groupBudgetMemberRepository,
                Objects.requireNonNull(jobEnqueueService, "jobEnqueueService cannot be null"),
                groupJobEnqueueService, null, null);
    }

    @Autowired
    public TransactionService(
            TransactionRepository transactionRepository,
            CategoryRepository categoryRepository,
            TripRepository tripRepository,
            GroupBudgetMemberRepository groupBudgetMemberRepository,
            AlertEvaluationJobEnqueueService jobEnqueueService,
            @Autowired(required = false) GroupAlertEvaluationJobEnqueueService groupJobEnqueueService,
            @Autowired(required = false) WalletRepository walletRepository,
            @Autowired(required = false) BudgetRepository budgetRepository
    ) {
        this.transactionRepository = Objects.requireNonNull(transactionRepository, "transactionRepository cannot be null");
        this.categoryRepository = Objects.requireNonNull(categoryRepository, "categoryRepository cannot be null");
        this.tripRepository = tripRepository;
        this.groupBudgetMemberRepository = groupBudgetMemberRepository;
        this.jobEnqueueService = jobEnqueueService;
        this.groupJobEnqueueService = groupJobEnqueueService;
        this.walletRepository = walletRepository;
        this.budgetRepository = budgetRepository;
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
        if(scopeNormalizer!=null)scopeNormalizer.resolve(transaction,null).apply(transaction);
        if (mutationGuard != null) {
            if(transaction.getTripId()==null && transaction.getGroupBudgetId()!=null)mutationGuard.forGroupExpense(null,transaction.getGroupBudgetId(),transaction.getUserId());
            else mutationGuard.forNewExpense(transaction.getTripId(), transaction.getUserId());
        }
        if(scopeNormalizer!=null)scopeNormalizer.stored(transaction).apply(transaction);
        if (transaction.getId() != null) throw new IllegalArgumentException("New expense must not specify an ID");
        validatePayer(transaction);
        if (transaction.getCategoryId() == null) throw new IllegalArgumentException("Category is required");
        if (transaction.getAmount() == null || transaction.getAmount() <= 0) {
            throw new IllegalArgumentException("Transaction amount must be positive whole VND");
        }
        if (transaction.getDate() == null) {
            transaction.setDate(LocalDateTime.now(java.time.ZoneId.of("Asia/Ho_Chi_Minh")));
        }

        // Validate category ownership
        if (transaction.getCategoryId() != null) {
            CategoryEntity cat = categoryRepository.findById(transaction.getCategoryId())
                    .orElseThrow(() -> new IllegalArgumentException("Category not found: " + transaction.getCategoryId()));

            if (cat.getUserId() != null && !cat.getUserId().equals(transaction.getUserId())) {
                throw new SecurityException("User is not authorized to use category owned by another user: " + transaction.getCategoryId());
            }
            if (!cat.isActive()) throw new IllegalArgumentException("Category is inactive");
        }

        // Validate wallet ownership if provided
        if (transaction.getWalletId() != null && walletRepository != null) {
            walletRepository.findByIdAndUserId(transaction.getWalletId(), transaction.getUserId())
                    .orElseThrow(() -> new IllegalArgumentException("Wallet not found or does not belong to user: " + transaction.getWalletId()));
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
            if (transaction.getPaidByUserId() == null) {
                transaction.setPaidByUserId(transaction.getUserId());
            }
        }

        if(scopeNormalizer!=null)scopeNormalizer.requireMember(transaction,transaction.getUserId());
        TransactionEntity saved = transactionRepository.save(transaction);
        if (saved.getGroupBudgetId() != null) {
            requireAllocations().replaceSplits(saved, transaction.getSplitMode(), transaction.getParticipantUserIds(), transaction.getSplitAmounts());
        }
        adjustWalletBalance(saved.getUserId(), saved.getWalletId(), -saved.getAmount());
        LocalDate budgetMonth = saved.getDate().toLocalDate().withDayOfMonth(1);
        enqueueJob(saved.getUserId(), budgetMonth);
        enqueueGroupJobForTrip(saved.getTripId());
        if(saved.getTripId()==null && saved.getGroupBudgetId()!=null && groupJobEnqueueService!=null)groupJobEnqueueService.enqueue(saved.getGroupBudgetId());
        return saved;
    }

    @Transactional
    public TransactionEntity updateTransaction(Integer id, TransactionEntity updated) {
        int owner = transactionRepository.findById(id).orElseThrow(() -> new NoSuchElementException("Transaction not found")).getUserId();
        return updateTransaction(id, updated, owner);
    }

    @Transactional
    public TransactionEntity updateTransaction(Integer id, TransactionEntity updated, Integer actorId) {
        return mutateTransaction(id, updated, actorId, null, false);
    }

    // Adapters carry intent, while scope locking and all financial writes stay here.
    private TransactionEntity mutateTransaction(Integer id, TransactionEntity updated, Integer actorId,
                                               Integer expectedSourceTripId, boolean attachOnly) {
        return mutateTransaction(id,updated,actorId,expectedSourceTripId,attachOnly,null);
    }
    private TransactionEntity mutateTransaction(Integer id, TransactionEntity updated, Integer actorId,
            Integer expectedSourceTripId, boolean attachOnly, Integer expectedSourceGroupId) {
        TransactionScopeNormalizer.Scope requested=null;
        if(scopeNormalizer!=null)requested=scopeNormalizer.resolve(updated,transactionRepository.findById(id).orElseThrow());
        if (mutationGuard != null) {
            if(requested!=null && requested.groupId()!=null && requested.tripId()==null)mutationGuard.forGroupExpense(id,requested.groupId(),actorId);
            else mutationGuard.forExpenseActor(id,requested==null?updated.getTripId():requested.tripId(),actorId);
        }
        TransactionEntity existing = lockedExpense(id)
                .orElseThrow(() -> new NoSuchElementException("Transaction not found: " + id));
        if (!existing.getUserId().equals(actorId)) throw new SecurityException("Only the expense owner can update it");

        if(expectedSourceGroupId!=null && !Objects.equals(existing.getGroupBudgetId(),expectedSourceGroupId))throw new org.springframework.web.server.ResponseStatusException(org.springframework.http.HttpStatus.CONFLICT,"FINANCIAL_SCOPE_CHANGED");
        if (expectedSourceTripId != null && !Objects.equals(existing.getTripId(), expectedSourceTripId))
            throw new org.springframework.web.server.ResponseStatusException(org.springframework.http.HttpStatus.CONFLICT, "FINANCIAL_SCOPE_CHANGED");
        if(scopeNormalizer!=null){
            scopeNormalizer.requireMember(existing,actorId);
            var checked=scopeNormalizer.resolve(updated,existing);
            if(!checked.equals(requested))throw new IllegalStateException("FINANCIAL_SCOPE_CHANGED");
            if (attachOnly && Objects.equals(existing.getGroupBudgetId(), checked.groupId())) return existing;
            requireAllocations().assertEditable(existing);
            if(!Objects.equals(existing.getGroupBudgetId(),checked.groupId()))requireAllocations().removeSplits(existing);
            checked.apply(updated);
        }
        if (allocations != null) allocations.assertEditable(existing);
        if (updated.getAmount() != null && updated.getAmount() <= 0) {
            throw new IllegalArgumentException("Amount must be positive");
        }
        Integer userId = existing.getUserId();
        LocalDate oldMonth = existing.getDate().toLocalDate().withDayOfMonth(1);
        Integer oldTripId = existing.getTripId();
        Integer oldGroupId=existing.getGroupBudgetId();
        Integer oldWalletId = existing.getWalletId();
        Long oldAmount = existing.getAmount();

        if (updated.getCategoryId() != null) {
            CategoryEntity cat = categoryRepository.findById(updated.getCategoryId())
                    .orElseThrow(() -> new IllegalArgumentException("Category not found: " + updated.getCategoryId()));
            if (cat.getUserId() != null && !cat.getUserId().equals(existing.getUserId())) {
                throw new SecurityException("User is not authorized to use category owned by another user: " + updated.getCategoryId());
            }
            if (!cat.isActive() && !Objects.equals(existing.getCategoryId(), updated.getCategoryId())) {
                throw new IllegalArgumentException("Category is inactive");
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
        if (updated.isWalletSpecified()) {
            if (walletRepository != null && updated.getWalletId() != null) {
                walletRepository.findByIdAndUserId(updated.getWalletId(), userId)
                        .orElseThrow(() -> new IllegalArgumentException("Wallet not found or does not belong to user: " + updated.getWalletId()));
            }
            existing.setWalletId(updated.getWalletId());
        }
        if (updated.getPaidByUserId() != null) {
            existing.setPaidByUserId(updated.getPaidByUserId());
        }
        if (updated.isTripSpecified() && updated.getTripId() == null) {
            existing.setTripId(null);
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

        if(scopeNormalizer!=null){existing.setGroupBudgetId(updated.getGroupBudgetId());scopeNormalizer.requireMember(existing,actorId);}
        validatePayer(existing);
        lockWallets(userId, oldWalletId, existing.getWalletId());
        // Old allocations were retired under the original scope before association changes.
        TransactionEntity saved = transactionRepository.save(existing);
        boolean splitChanged = updated.getSplitMode() != null || updated.getParticipantUserIds() != null || updated.getSplitAmounts() != null;
        boolean amountChanged = !Objects.equals(oldAmount, saved.getAmount());
        boolean groupChanged=!Objects.equals(oldGroupId,saved.getGroupBudgetId());
        boolean tripChanged = !Objects.equals(oldTripId, saved.getTripId());
        if (saved.getGroupBudgetId() != null && (splitChanged || tripChanged || groupChanged || (amountChanged && requireAllocations().hasSplits(saved.getId())))) {
            requireAllocations().replaceSplits(saved, updated.getSplitMode(), updated.getParticipantUserIds(), updated.getSplitAmounts());
        }
        if (Objects.equals(oldWalletId, saved.getWalletId())) {
            adjustWalletBalance(userId, saved.getWalletId(), oldAmount - saved.getAmount());
        } else {
            adjustWalletBalance(userId, oldWalletId, oldAmount);
            adjustWalletBalance(userId, saved.getWalletId(), -saved.getAmount());
        }
        LocalDate newMonth = saved.getDate().toLocalDate().withDayOfMonth(1);

        enqueueJob(userId, oldMonth);
        if (!newMonth.equals(oldMonth)) {
            enqueueJob(userId, newMonth);
        }
        enqueueGroupJobForTrip(oldTripId);
        if(oldTripId==null && oldGroupId!=null && groupJobEnqueueService!=null)groupJobEnqueueService.enqueue(oldGroupId);
        if (saved.getTripId() != null && !Objects.equals(saved.getTripId(), oldTripId)) {
            enqueueGroupJobForTrip(saved.getTripId());
        }

        if(saved.getTripId()==null && saved.getGroupBudgetId()!=null && !Objects.equals(oldGroupId,saved.getGroupBudgetId()) && groupJobEnqueueService!=null)groupJobEnqueueService.enqueue(saved.getGroupBudgetId());
        return saved;
    }

    @Transactional
    public TransactionEntity attachTransactionToTrip(Integer transactionId, Integer tripId, Integer currentUserId) {
        if(tripId==null)throw new IllegalArgumentException("tripId required");
        TransactionEntity input=new TransactionEntity();input.setTripId(tripId);input.setSplitMode("EQUAL");
        return mutateTransaction(transactionId,input,currentUserId,null,true);
    }

    @Transactional
    public TransactionEntity detachTransactionFromTrip(Integer tripId, Integer transactionId, Integer currentUserId) {
        TransactionEntity input=new TransactionEntity();input.setTripId(null);
        return mutateTransaction(transactionId,input,currentUserId,tripId,false);
    }

    @Transactional
    public TransactionEntity detachTransactionFromTrip(Integer transactionId, Integer currentUserId) {
        return detachTransactionFromTrip(null, transactionId, currentUserId);
    }

    @Transactional
    public TransactionEntity associateWithGroup(Integer id,Integer group,Integer actor,boolean detach){
        var input=new TransactionEntity();input.setGroupBudgetId(detach?null:group);
        if(!detach)input.setSplitMode("EQUAL");
        return mutateTransaction(id,input,actor,null,!detach,detach?group:null);
    }

    @Transactional
    public void deleteTransaction(Integer id) {
        int owner = transactionRepository.findById(id).orElseThrow(() -> new NoSuchElementException("Transaction not found")).getUserId();
        deleteTransaction(id, owner);
    }

    @Transactional
    public void deleteTransaction(Integer id, Integer actorId) {
        if (mutationGuard != null) mutationGuard.forExpenseActor(id, null, actorId);
        TransactionEntity existing = lockedExpense(id)
                .orElseThrow(() -> new NoSuchElementException("Transaction not found: " + id));
        Integer userId = existing.getUserId();
        int actor = actorId == null ? userId : actorId;
        if (existing.getGroupBudgetId() == null) {
            if (!userId.equals(actor)) throw new SecurityException("Only the expense owner can delete it");
        } else {
            if(scopeNormalizer!=null)scopeNormalizer.requireMember(existing,actor);
            var member = groupBudgetMemberRepository.findByGroupBudgetIdAndUserIdAndLeftAtIsNull(existing.getGroupBudgetId(), actor)
                    .orElseThrow(() -> new SecurityException("Active group owner required"));
            if (!"OWNER".equals(member.getRole())) throw new SecurityException("Only a group owner can delete shared expenses");
        }
        LocalDate budgetMonth = existing.getDate().toLocalDate().withDayOfMonth(1);
        Integer oldTripId = existing.getTripId();
        Integer oldGroupId=existing.getGroupBudgetId();
        Integer oldWalletId = existing.getWalletId();
        Long oldAmount = existing.getAmount();

        if (allocations != null) allocations.assertEditable(existing);
        if (allocations != null) allocations.removeSplits(existing);
        existing.markDeleted(actor);
        transactionRepository.save(existing);
        adjustWalletBalance(userId, oldWalletId, oldAmount);
        enqueueJob(userId, budgetMonth);
        enqueueGroupJobForTrip(oldTripId);
        if(oldTripId==null && oldGroupId!=null && groupJobEnqueueService!=null)groupJobEnqueueService.enqueue(oldGroupId);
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

    @Transactional(readOnly = true)
    public FinancialAnalyticsDto getFinancialAnalytics(Integer userId, int months) {
        int clampedMonths = Math.max(1, Math.min(months, 12));
        YearMonth currentYm = YearMonth.now(java.time.ZoneId.of("Asia/Ho_Chi_Minh"));
        DateTimeFormatter labelFmt = DateTimeFormatter.ofPattern("MM/yyyy");

        List<FinancialAnalyticsDto.MonthlyTrendPoint> monthlyTrend = new ArrayList<>();
        for (int i = clampedMonths - 1; i >= 0; i--) {
            YearMonth ym = currentYm.minusMonths(i);
            LocalDateTime start = ym.atDay(1).atStartOfDay();
            LocalDateTime end = ym.plusMonths(1).atDay(1).atStartOfDay();
            Long sum = transactionRepository.sumAmountByUserIdAndDateRange(userId, start, end);
            long spending = sum != null ? sum : 0L;
            long budgetLimit = 0L;
            if (budgetRepository != null) {
                budgetLimit = budgetRepository.findByUserIdAndMonth(userId, ym.atDay(1))
                        .map(BudgetEntity::getTotalLimit)
                        .orElse(0L);
            }
            monthlyTrend.add(new FinancialAnalyticsDto.MonthlyTrendPoint(
                    ym.getYear(), ym.getMonthValue(), ym.format(labelFmt), spending, budgetLimit
            ));
        }

        LocalDateTime curStart = currentYm.atDay(1).atStartOfDay();
        LocalDateTime curEnd = currentYm.plusMonths(1).atDay(1).atStartOfDay();
        Long curTotalObj = transactionRepository.sumAmountByUserIdAndDateRange(userId, curStart, curEnd);
        long curTotal = curTotalObj != null ? curTotalObj : 0L;
        long curBudget = budgetRepository != null
                ? budgetRepository.findByUserIdAndMonth(userId, currentYm.atDay(1)).map(BudgetEntity::getTotalLimit).orElse(0L)
                : 0L;

        Map<Integer, String> catNames = new HashMap<>();
        categoryRepository.findAll().forEach(c -> catNames.put(c.getId(), c.getName()));

        List<Object[]> catRows = transactionRepository.sumAmountByCategoryAndDateRange(userId, curStart, curEnd);
        List<FinancialAnalyticsDto.CategoryBreakdownPoint> breakdown = new ArrayList<>();
        for (Object[] row : catRows) {
            Integer catId = (Integer) row[0];
            long amt = row[1] != null ? ((Number) row[1]).longValue() : 0L;
            double pct = curTotal > 0 ? Math.round((amt * 1000.0) / curTotal) / 10.0 : 0.0;
            breakdown.add(new FinancialAnalyticsDto.CategoryBreakdownPoint(
                    catId, catNames.getOrDefault(catId, "Khác"), amt, pct
            ));
        }
        breakdown.sort((a, b) -> Long.compare(b.getAmount(), a.getAmount()));

        List<TransactionEntity> curTxs = transactionRepository.findByUserIdAndDateRange(userId, curStart, curEnd);
        Map<Integer, Long> dailyTotals = new TreeMap<>();
        for (TransactionEntity tx : curTxs) {
            int day = tx.getDate().getDayOfMonth();
            dailyTotals.merge(day, tx.getAmount(), Long::sum);
        }
        List<FinancialAnalyticsDto.DailySpendPoint> dailyTrend = dailyTotals.entrySet().stream()
                .map(e -> new FinancialAnalyticsDto.DailySpendPoint(e.getKey(), e.getValue()))
                .toList();

        long totalWalletBalance = 0L;
        if (walletRepository != null) {
            totalWalletBalance = walletRepository.findByUserIdOrderByIsDefaultDescIdAsc(userId).stream()
                    .filter(w -> "VND".equals(w.getCurrency()))
                    .mapToLong(w -> w.getBalance() != null ? w.getBalance() : 0L)
                    .sum();
        }

        return new FinancialAnalyticsDto(curTotal, curBudget, totalWalletBalance, monthlyTrend, breakdown, dailyTrend);
    }

    private EventExpenseAllocationService requireAllocations() {
        if (allocations == null) throw new IllegalStateException("Expense allocation service is required for group mutations");
        return allocations;
    }

    private void validatePayer(TransactionEntity transaction) {
        if (transaction.getUserId() == null) throw new IllegalArgumentException("Expense owner is required");
        if (transaction.getPaidByUserId() != null && !transaction.getPaidByUserId().equals(transaction.getUserId())) {
            throw new SecurityException("An expense must be recorded by its payer");
        }
        transaction.setPaidByUserId(transaction.getUserId());
    }

    private void lockWallets(Integer userId, Integer firstId, Integer secondId) {
        if (walletRepository == null) return;
        java.util.stream.Stream.of(firstId, secondId).filter(Objects::nonNull).distinct().sorted().forEach(id ->
                walletRepository.findLockedByIdAndUserId(id, userId)
                        .orElseThrow(() -> new IllegalArgumentException("Wallet is not accessible")));
    }

    private void adjustWalletBalance(Integer userId, Integer walletId, long delta) {
        if (walletId == null || delta == 0L) return;
        if (walletRepository == null) throw new IllegalStateException("Wallet repository is required");
        WalletEntity wallet = walletRepository.findLockedByIdAndUserId(walletId, userId)
                .orElseThrow(() -> new IllegalArgumentException("Wallet is not accessible"));
        if (!"VND".equals(wallet.getCurrency())) throw new IllegalArgumentException("Expenses require a VND wallet");
        long balance = Math.addExact(wallet.getBalance(), delta);
        if (balance < 0) throw new IllegalArgumentException("Insufficient wallet balance");
        wallet.setBalance(balance);
        walletRepository.save(wallet);
    }
}
