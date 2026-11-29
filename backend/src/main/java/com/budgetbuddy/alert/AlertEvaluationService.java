package com.budgetbuddy.alert;

import com.budgetbuddy.budget.BudgetAlertStateEntity;
import com.budgetbuddy.budget.BudgetCategoryLimitEntity;
import com.budgetbuddy.budget.BudgetEntity;
import com.budgetbuddy.notification.NotificationEntity;
import com.budgetbuddy.budget.BudgetAlertStateRepository;
import com.budgetbuddy.budget.BudgetCategoryLimitRepository;
import com.budgetbuddy.budget.BudgetRepository;
import com.budgetbuddy.notification.NotificationRepository;
import com.budgetbuddy.transaction.TransactionRepository;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.*;

/**
 * Deterministic, transaction-safe Alert Evaluation Engine for personal monthly budgets
 * and category limits (Slice 4C).
 *
 * Scopes:
 * - BUDGET: Personal monthly budget (scopeKey: "budget:{id}")
 * - CATEGORY: Budget category limit (scopeKey: "budget:{budgetId}:cat:{categoryId}")
 *
 * Enforces:
 * - Exact whole VND aggregation with half-open boundaries [startOfMonth, startOfNextMonth)
 * - Deterministic, monotonic breach episode state machine (0 -> 1 -> recovered -> 2)
 * - Distinct alert types: actual overspending (OVERRUN) and speculative run-rate (FORECAST_OVERRUN)
 * - Automatic recovery of obsolete category limits and inapplicable total budget scopes
 * - Atomic persistence of BudgetAlertState and NotificationEntity within the same transaction
 * - PostgreSQL row-level pessimistic locking for concurrent evaluation safety
 * - Fail-closed rollback on unexpected error
 */
@Service
public class AlertEvaluationService {

    private final BudgetRepository budgetRepository;
    private final BudgetCategoryLimitRepository budgetCategoryLimitRepository;
    private final TransactionRepository transactionRepository;
    private final BudgetAlertStateRepository budgetAlertStateRepository;
    private final NotificationRepository notificationRepository;
    private final AlertEvaluationPolicy defaultPolicy;

    @Autowired
    public AlertEvaluationService(
            BudgetRepository budgetRepository,
            BudgetCategoryLimitRepository budgetCategoryLimitRepository,
            TransactionRepository transactionRepository,
            BudgetAlertStateRepository budgetAlertStateRepository,
            NotificationRepository notificationRepository,
            @Autowired(required = false) AlertEvaluationPolicy policy
    ) {
        this.budgetRepository = Objects.requireNonNull(budgetRepository, "budgetRepository cannot be null");
        this.budgetCategoryLimitRepository = Objects.requireNonNull(budgetCategoryLimitRepository, "budgetCategoryLimitRepository cannot be null");
        this.transactionRepository = Objects.requireNonNull(transactionRepository, "transactionRepository cannot be null");
        this.budgetAlertStateRepository = Objects.requireNonNull(budgetAlertStateRepository, "budgetAlertStateRepository cannot be null");
        this.notificationRepository = Objects.requireNonNull(notificationRepository, "notificationRepository cannot be null");
        this.defaultPolicy = policy != null ? policy : new ThresholdAlertEvaluationPolicy();
    }

    public AlertEvaluationPolicy getDefaultPolicy() {
        return defaultPolicy;
    }

    public static final java.time.ZoneId BUSINESS_ZONE = java.time.ZoneId.of("Asia/Ho_Chi_Minh");

    @Transactional
    public AlertEvaluationResult evaluateUserMonth(Integer userId, LocalDate budgetMonth) {
        return evaluateUserMonth(userId, budgetMonth, LocalDateTime.now(BUSINESS_ZONE), this.defaultPolicy);
    }

    @Transactional
    public AlertEvaluationResult evaluateUserMonth(Integer userId, LocalDate budgetMonth, LocalDateTime evaluationTime) {
        return evaluateUserMonth(userId, budgetMonth, evaluationTime, this.defaultPolicy);
    }

    @Transactional
    public AlertEvaluationResult evaluateUserMonth(
            Integer userId,
            LocalDate budgetMonth,
            LocalDateTime evaluationTime,
            AlertEvaluationPolicy policy
    ) {
        Objects.requireNonNull(userId, "userId cannot be null");
        Objects.requireNonNull(budgetMonth, "budgetMonth cannot be null");
        if (evaluationTime == null) {
            evaluationTime = LocalDateTime.now(BUSINESS_ZONE);
        }
        AlertEvaluationPolicy activePolicy = policy != null ? policy : this.defaultPolicy;

        LocalDate normalizedMonth = budgetMonth.withDayOfMonth(1);

        // 1. Load monthly budget with pessimistic write lock for concurrency serialization
        Optional<BudgetEntity> budgetOpt = budgetRepository.findByUserIdAndMonthWithLock(userId, normalizedMonth);
        if (budgetOpt.isEmpty()) {
            return AlertEvaluationResult.noBudget(userId, normalizedMonth);
        }
        BudgetEntity budget = budgetOpt.get();

        // Load all existing alert states for this budget to manage state identities & recoveries
        List<BudgetAlertStateEntity> existingBudgetStates = budgetAlertStateRepository.findByBudgetId(budget.getId());

        // 2. Compute calendar month date range: [startDate, endDate)
        LocalDateTime startDate = normalizedMonth.atStartOfDay();
        LocalDateTime endDate = normalizedMonth.plusMonths(1).atStartOfDay();

        // 3. Aggregate spending for the evaluated user and month in whole VND
        Long totalSpent = transactionRepository.sumAmountByUserIdAndDateRange(userId, startDate, endDate);
        if (totalSpent == null) {
            totalSpent = 0L;
        }

        List<Object[]> categorySums = transactionRepository.sumAmountByCategoryAndDateRange(userId, startDate, endDate);
        Map<Integer, Long> categorySpendingMap = new HashMap<>();
        for (Object[] row : categorySums) {
            Integer catId = (Integer) row[0];
            Long sum = (Long) row[1];
            if (catId != null) {
                categorySpendingMap.put(catId, sum != null ? sum : 0L);
            }
        }

        List<BudgetAlertStateEntity> updatedStates = new ArrayList<>();
        List<NotificationEntity> newNotifications = new ArrayList<>();

        // 4. Evaluate BUDGET scope
        Long totalLimit = budget.getTotalLimit();
        String budgetScopeKey = "budget:" + budget.getId();
        if (totalLimit != null && totalLimit > 0) {
            String scopeType = "BUDGET";

            List<AlertDecision> decisions = activePolicy.evaluate(
                    scopeType,
                    budgetScopeKey,
                    budget.getId(),
                    null,
                    totalSpent,
                    totalLimit,
                    normalizedMonth,
                    evaluationTime
            );

            Set<String> evaluatedAlertTypes = new HashSet<>();
            for (AlertDecision decision : decisions) {
                evaluatedAlertTypes.add(decision.alertType());
                processScopeTransition(
                        userId,
                        scopeType,
                        budgetScopeKey,
                        budget.getId(),
                        null,
                        decision,
                        evaluationTime,
                        updatedStates,
                        newNotifications
                );
            }

            // If any existing alert state for this scope was not evaluated (e.g. FORECAST_OVERRUN when no forecast active)
            // and is currently breached, recover it so it does not remain stale.
            for (BudgetAlertStateEntity existingState : existingBudgetStates) {
                if (budgetScopeKey.equals(existingState.getScopeKey()) && !evaluatedAlertTypes.contains(existingState.getAlertType())) {
                    if (Boolean.TRUE.equals(existingState.getIsBreached())) {
                        recoverState(existingState, evaluationTime, updatedStates);
                    }
                }
            }
        } else {
            // Total budget limit is null or <= 0 (tracking-only mode).
            // Any existing breached BUDGET alert states for this budget must be recovered.
            for (BudgetAlertStateEntity existingState : existingBudgetStates) {
                if ("BUDGET".equals(existingState.getScopeType()) || budgetScopeKey.equals(existingState.getScopeKey())) {
                    if (Boolean.TRUE.equals(existingState.getIsBreached())) {
                        recoverState(existingState, evaluationTime, updatedStates);
                    }
                }
            }
        }

        // 5. Evaluate CATEGORY scopes (for each defined category limit)
        List<BudgetCategoryLimitEntity> categoryLimits = budgetCategoryLimitRepository.findByBudgetId(budget.getId());
        Set<Integer> activeCategoryIds = new HashSet<>();
        for (BudgetCategoryLimitEntity limit : categoryLimits) {
            Integer catId = limit.getCategoryId();
            Long catLimit = limit.getLimit();
            if (catId == null || catLimit == null || catLimit <= 0) {
                continue;
            }
            activeCategoryIds.add(catId);

            Long catSpent = categorySpendingMap.getOrDefault(catId, 0L);
            String scopeType = "CATEGORY";
            String scopeKey = "budget:" + budget.getId() + ":cat:" + catId;

            List<AlertDecision> decisions = activePolicy.evaluate(
                    scopeType,
                    scopeKey,
                    budget.getId(),
                    catId,
                    catSpent,
                    catLimit,
                    normalizedMonth,
                    evaluationTime
            );

            Set<String> evaluatedAlertTypes = new HashSet<>();
            for (AlertDecision decision : decisions) {
                evaluatedAlertTypes.add(decision.alertType());
                processScopeTransition(
                        userId,
                        scopeType,
                        scopeKey,
                        budget.getId(),
                        catId,
                        decision,
                        evaluationTime,
                        updatedStates,
                        newNotifications
                );
            }

            // Recover non-evaluated alert types for this active category limit if previously breached
            for (BudgetAlertStateEntity existingState : existingBudgetStates) {
                if (scopeKey.equals(existingState.getScopeKey()) && !evaluatedAlertTypes.contains(existingState.getAlertType())) {
                    if (Boolean.TRUE.equals(existingState.getIsBreached())) {
                        recoverState(existingState, evaluationTime, updatedStates);
                    }
                }
            }
        }

        // 6. Recover obsolete CATEGORY scopes (category limits deleted or removed from this budget)
        for (BudgetAlertStateEntity existingState : existingBudgetStates) {
            if ("CATEGORY".equals(existingState.getScopeType())
                    && existingState.getCategoryId() != null
                    && !activeCategoryIds.contains(existingState.getCategoryId())) {
                if (Boolean.TRUE.equals(existingState.getIsBreached())) {
                    recoverState(existingState, evaluationTime, updatedStates);
                }
            }
        }

        return new AlertEvaluationResult(
                userId,
                normalizedMonth,
                true,
                updatedStates,
                newNotifications
        );
    }

    /**
     * Marks a previously breached alert state as recovered according to V1 lifecycle:
     * - is_breached = false
     * - recovered_at = evaluationTime
     * - last_evaluated_at = evaluationTime
     * - breach_episode is preserved (NOT incremented)
     * - NO new notification created
     * - Previous notifications preserved
     */
    private void recoverState(
            BudgetAlertStateEntity state,
            LocalDateTime evaluationTime,
            List<BudgetAlertStateEntity> updatedStates
    ) {
        state.setIsBreached(false);
        state.setRecoveredAt(evaluationTime);
        state.setLastEvaluatedAt(evaluationTime);
        state = budgetAlertStateRepository.save(state);
        updatedStates.add(state);
    }

    /**
     * Executes the breach episode state machine for a specific alert state.
     *
     * Transitions:
     * - Unbreached -> Breached: episode = episode + 1, breached_since = now, is_breached = true. Trigger notification!
     * - Breached -> Breached: episode unchanged, last_evaluated_at = now. No duplicate notification!
     * - Breached -> Recovered: is_breached = false, recovered_at = now, last_evaluated_at = now.
     * - Recovered -> Breached: episode = episode + 1, breached_since = now, is_breached = true. Trigger notification!
     * - Unbreached -> Unbreached: last_evaluated_at = now.
     */
    private void processScopeTransition(
            Integer userId,
            String scopeType,
            String scopeKey,
            Integer budgetId,
            Integer categoryId,
            AlertDecision decision,
            LocalDateTime evaluationTime,
            List<BudgetAlertStateEntity> updatedStates,
            List<NotificationEntity> newNotifications
    ) {
        String alertType = decision.alertType();

        // Find existing state with pessimistic lock if available
        Optional<BudgetAlertStateEntity> existingOpt = budgetAlertStateRepository
                .findByUserIdAndScopeKeyAndAlertTypeWithLock(userId, scopeKey, alertType);

        BudgetAlertStateEntity state;
        boolean isNewState = false;
        if (existingOpt.isPresent()) {
            state = existingOpt.get();
        } else {
            state = new BudgetAlertStateEntity(
                    userId,
                    scopeType,
                    scopeKey,
                    budgetId,
                    null, // groupBudgetId is null for personal scopes
                    categoryId,
                    alertType
            );
            isNewState = true;
        }

        boolean wasBreached = Boolean.TRUE.equals(state.getIsBreached());
        boolean isNowBreached = decision.isBreached();

        if (isNowBreached) {
            if (!wasBreached) {
                // New breach episode!
                int nextEpisode = (state.getBreachEpisode() != null ? state.getBreachEpisode() : 0) + 1;
                state.setBreachEpisode(nextEpisode);
                state.setIsBreached(true);
                state.setBreachedSince(evaluationTime);
                state.setRecoveredAt(null);
                state.setLastEvaluatedAt(evaluationTime);

                state = budgetAlertStateRepository.save(state);
                updatedStates.add(state);

                // Persist exactly one notification for this alert state and breach episode
                NotificationEntity notification = createNotificationForEpisode(
                        state,
                        decision,
                        budgetId,
                        categoryId
                );
                notification = notificationRepository.save(notification);
                newNotifications.add(notification);
            } else {
                // Already breached: preserve episode, do NOT duplicate notification
                state.setLastEvaluatedAt(evaluationTime);
                state = budgetAlertStateRepository.save(state);
                updatedStates.add(state);
            }
        } else {
            if (wasBreached) {
                // Recovered from breach!
                state.setIsBreached(false);
                state.setRecoveredAt(evaluationTime);
                state.setLastEvaluatedAt(evaluationTime);
                state = budgetAlertStateRepository.save(state);
                updatedStates.add(state);
            } else {
                // Was safe, still safe
                state.setLastEvaluatedAt(evaluationTime);
                state = budgetAlertStateRepository.save(state);
                updatedStates.add(state);
            }
        }
    }

    private NotificationEntity createNotificationForEpisode(
            BudgetAlertStateEntity state,
            AlertDecision decision,
            Integer budgetId,
            Integer categoryId
    ) {
        NotificationEntity notification = new NotificationEntity(
                state.getUserId(),
                state.getId(),
                state.getBreachEpisode(),
                decision.notificationType(),
                decision.title(),
                decision.message()
        );

        notification.setBudgetId(budgetId);
        notification.setCategoryId(categoryId);
        notification.setObservedAmount(decision.observedAmount());
        notification.setThresholdAmount(decision.thresholdAmount());
        notification.setForecastAmount(decision.forecastAmount());
        notification.setStatus("PENDING");
        notification.setChannel("PUSH");
        notification.setAttemptCount(0);
        notification.setMaxAttempts(5);

        return notification;
    }
}
