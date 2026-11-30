package com.budgetbuddy.alert;

import com.budgetbuddy.budget.BudgetAlertStateEntity;
import com.budgetbuddy.category.CategoryEntity;
import com.budgetbuddy.event.GroupBudgetCategoryLimitEntity;
import com.budgetbuddy.event.GroupBudgetEntity;
import com.budgetbuddy.event.GroupBudgetMemberEntity;
import com.budgetbuddy.notification.NotificationEntity;
import com.budgetbuddy.event.TripEntity;
import com.budgetbuddy.budget.BudgetAlertStateRepository;
import com.budgetbuddy.category.CategoryRepository;
import com.budgetbuddy.event.GroupBudgetCategoryLimitRepository;
import com.budgetbuddy.event.GroupBudgetMemberRepository;
import com.budgetbuddy.event.GroupBudgetRepository;
import com.budgetbuddy.notification.NotificationRepository;
import com.budgetbuddy.transaction.TransactionRepository;
import com.budgetbuddy.event.TripRepository;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.time.ZoneId;
import java.util.*;
import java.util.stream.Collectors;

/**
 * Deterministic, transaction-safe Alert Evaluation Engine for Group Budgets and
 * Group Category limits (Slice 4F.2).
 *
 * Scopes:
 * - GROUP: Total group budget limit (scopeKey: "group:{groupBudgetId}")
 * - GROUP_CATEGORY: Group budget category limit (scopeKey: "group:{groupBudgetId}:cat:{categoryId}")
 *
 * Enforces:
 * - BR-G01: Evaluate total Group Budget limit and category limits
 * - BR-G02: Notify all active Group Budget members
 * - BR-G03: Maintain recipient-specific alert states (one state per active member per scope)
 * - BR-G04: Exactly one notification per member per breach episode (deduplicated)
 * - BR-G05: Automatic recovery when spending drops below limits
 * - BR-G06: Members who have left the group do not receive new notifications
 * - BR-G10: Atomic side effect persistence and rollback on lease failure
 */
@Service
public class GroupAlertEvaluationService {

    public static final ZoneId BUSINESS_ZONE = ZoneId.of("Asia/Ho_Chi_Minh");

    public static final String ALERT_TYPE_OVERRUN = "OVERRUN";
    public static final String NOTIFICATION_TYPE_GROUP_OVERRUN = "GROUP_OVERRUN";
    public static final String NOTIFICATION_TYPE_GROUP_CATEGORY_OVERRUN = "GROUP_CATEGORY_OVERRUN";

    private final GroupBudgetRepository groupBudgetRepository;
    private final GroupBudgetCategoryLimitRepository groupBudgetCategoryLimitRepository;
    private final GroupBudgetMemberRepository groupBudgetMemberRepository;
    private final TripRepository tripRepository;
    private final TransactionRepository transactionRepository;
    private final CategoryRepository categoryRepository;
    private final BudgetAlertStateRepository budgetAlertStateRepository;
    private final NotificationRepository notificationRepository;

    /** GB-04: optional so legacy hand-built test harnesses keep compiling; always injected by Spring. */
    private com.budgetbuddy.payment.FinancialMutationGuard mutationGuard;

    @Autowired(required = false)
    public void setMutationGuard(com.budgetbuddy.payment.FinancialMutationGuard mutationGuard) {
        this.mutationGuard = mutationGuard;
    }

    @Autowired
    public GroupAlertEvaluationService(
            GroupBudgetRepository groupBudgetRepository,
            GroupBudgetCategoryLimitRepository groupBudgetCategoryLimitRepository,
            GroupBudgetMemberRepository groupBudgetMemberRepository,
            TripRepository tripRepository,
            TransactionRepository transactionRepository,
            CategoryRepository categoryRepository,
            BudgetAlertStateRepository budgetAlertStateRepository,
            NotificationRepository notificationRepository
    ) {
        this.groupBudgetRepository = Objects.requireNonNull(groupBudgetRepository, "groupBudgetRepository cannot be null");
        this.groupBudgetCategoryLimitRepository = Objects.requireNonNull(groupBudgetCategoryLimitRepository, "groupBudgetCategoryLimitRepository cannot be null");
        this.groupBudgetMemberRepository = Objects.requireNonNull(groupBudgetMemberRepository, "groupBudgetMemberRepository cannot be null");
        this.tripRepository = Objects.requireNonNull(tripRepository, "tripRepository cannot be null");
        this.transactionRepository = Objects.requireNonNull(transactionRepository, "transactionRepository cannot be null");
        this.categoryRepository = Objects.requireNonNull(categoryRepository, "categoryRepository cannot be null");
        this.budgetAlertStateRepository = Objects.requireNonNull(budgetAlertStateRepository, "budgetAlertStateRepository cannot be null");
        this.notificationRepository = Objects.requireNonNull(notificationRepository, "notificationRepository cannot be null");
    }

    @Transactional
    public GroupAlertEvaluationResult evaluateGroupBudget(Integer groupBudgetId) {
        return evaluateGroupBudget(groupBudgetId, LocalDateTime.now(BUSINESS_ZONE));
    }

    @Transactional
    public GroupAlertEvaluationResult evaluateGroupBudget(Integer groupBudgetId, LocalDateTime evaluationTime) {
        Objects.requireNonNull(groupBudgetId, "groupBudgetId cannot be null");
        if (evaluationTime == null) {
            evaluationTime = LocalDateTime.now(BUSINESS_ZONE);
        }

        // 0. GB-04: serialize with archive and financial writers (users -> group -> Event, no actor).
        // After the lock, an archived group is invisible below and the job is an acknowledged no-op.
        if (mutationGuard != null) {
            mutationGuard.forAlertEvaluation(groupBudgetId);
        }

        // 1. Load group budget (archived groups are excluded by the entity restriction => no-op)
        Optional<GroupBudgetEntity> budgetOpt = groupBudgetRepository.findById(groupBudgetId);
        if (budgetOpt.isEmpty()) {
            return GroupAlertEvaluationResult.notFound(groupBudgetId);
        }
        GroupBudgetEntity groupBudget = budgetOpt.get();

        // 2. Load associated trip
        Optional<TripEntity> tripOpt = tripRepository.findByGroupBudgetId(groupBudgetId);
        // Event notifications keep Trip.name; standalone groups use the canonical group name.
        String tripName = tripOpt.map(TripEntity::getName).orElseGet(groupBudget::getName);

        // 3. Load active members (BR-G02, BR-G06)
        List<GroupBudgetMemberEntity> activeMembers = groupBudgetMemberRepository.findByGroupBudgetIdAndLeftAtIsNull(groupBudgetId);

        // 4. Load all existing alert states for this group budget
        List<BudgetAlertStateEntity> existingGroupStates = budgetAlertStateRepository.findByGroupBudgetId(groupBudgetId);

        // 5. GB-04: aggregate lifetime live spending by canonical group identity (Event and standalone alike).
        // Event totals are identical to the former Trip-resolved query because Trip<->group is one-to-one.
        Long totalSpent = transactionRepository.sumAmountByGroupBudgetId(groupBudgetId);
        if (totalSpent == null) {
            totalSpent = 0L;
        }

        Map<Integer, Long> categorySpendingMap = new HashMap<>();
        for (Object[] row : transactionRepository.sumAmountByGroupBudgetIdGroupedByCategory(groupBudgetId)) {
            Integer catId = (Integer) row[0];
            Long sum = (Long) row[1];
            if (catId != null) {
                categorySpendingMap.put(catId, sum != null ? sum : 0L);
            }
        }

        List<BudgetAlertStateEntity> updatedStates = new ArrayList<>();
        List<NotificationEntity> newNotifications = new ArrayList<>();

        // 6. Evaluate Total Group Budget Limit (BR-G01)
        Long totalLimit = groupBudget.getTotalLimit();
        String totalScopeKey = "group:" + groupBudgetId;
        String totalScopeType = "GROUP";

        if (totalLimit != null && totalLimit > 0) {
            boolean isTotalBreached = totalSpent >= totalLimit;

            if (isTotalBreached) {
                String title = "Cảnh báo vượt tổng ngân sách " + tripName;
                String message = String.format("Chi tiêu nhóm đã đạt %,d VND, vượt hạn mức %,d VND.", totalSpent, totalLimit);

                // Notify all active members with recipient-specific states (BR-G02, BR-G03, BR-G04)
                for (GroupBudgetMemberEntity member : activeMembers) {
                    processScopeTransition(
                            member.getUserId(),
                            totalScopeType,
                            totalScopeKey,
                            groupBudgetId,
                            null,
                            true,
                            NOTIFICATION_TYPE_GROUP_OVERRUN,
                            title,
                            message,
                            totalSpent,
                            totalLimit,
                            evaluationTime,
                            updatedStates,
                            newNotifications
                    );
                }
            } else {
                // Spending below limit: recover all active breaches (BR-G05)
                for (BudgetAlertStateEntity state : existingGroupStates) {
                    if (totalScopeKey.equals(state.getScopeKey()) && Boolean.TRUE.equals(state.getIsBreached())) {
                        recoverState(state, evaluationTime, updatedStates);
                    }
                }
            }
        } else {
            // totalLimit is NULL (tracking-only mode): recover any existing breached total states
            for (BudgetAlertStateEntity state : existingGroupStates) {
                if (totalScopeKey.equals(state.getScopeKey()) && Boolean.TRUE.equals(state.getIsBreached())) {
                    recoverState(state, evaluationTime, updatedStates);
                }
            }
        }

        // 7. Evaluate Group Budget Category Limits (BR-G01)
        List<GroupBudgetCategoryLimitEntity> categoryLimits = groupBudgetCategoryLimitRepository.findByGroupBudgetId(groupBudgetId);
        Set<Integer> activeCategoryIds = new HashSet<>();

        for (GroupBudgetCategoryLimitEntity limit : categoryLimits) {
            Integer catId = limit.getCategoryId();
            Long catLimit = limit.getLimit();
            if (catId == null || catLimit == null || catLimit <= 0) {
                continue;
            }
            activeCategoryIds.add(catId);

            Long catSpent = categorySpendingMap.getOrDefault(catId, 0L);
            String catScopeKey = "group:" + groupBudgetId + ":cat:" + catId;
            String catScopeType = "GROUP_CATEGORY";

            boolean isCatBreached = catSpent >= catLimit;

            if (isCatBreached) {
                String catName = categoryRepository.findById(catId)
                        .map(CategoryEntity::getName)
                        .orElse("danh mục");
                String title = "Cảnh báo vượt hạn mức danh mục nhóm: " + catName;
                String message = String.format("Chi tiêu nhóm cho danh mục %s đã đạt %,d VND, vượt hạn mức %,d VND.",
                        catName, catSpent, catLimit);

                // Notify all active members with recipient-specific states (BR-G02, BR-G03, BR-G04)
                for (GroupBudgetMemberEntity member : activeMembers) {
                    processScopeTransition(
                            member.getUserId(),
                            catScopeType,
                            catScopeKey,
                            groupBudgetId,
                            catId,
                            true,
                            NOTIFICATION_TYPE_GROUP_CATEGORY_OVERRUN,
                            title,
                            message,
                            catSpent,
                            catLimit,
                            evaluationTime,
                            updatedStates,
                            newNotifications
                    );
                }
            } else {
                // Spending below category limit: recover existing breaches (BR-G05)
                for (BudgetAlertStateEntity state : existingGroupStates) {
                    if (catScopeKey.equals(state.getScopeKey()) && Boolean.TRUE.equals(state.getIsBreached())) {
                        recoverState(state, evaluationTime, updatedStates);
                    }
                }
            }
        }

        // 8. Recover obsolete category limits (removed from group budget)
        for (BudgetAlertStateEntity state : existingGroupStates) {
            if ("GROUP_CATEGORY".equals(state.getScopeType())
                    && state.getCategoryId() != null
                    && !activeCategoryIds.contains(state.getCategoryId())) {
                if (Boolean.TRUE.equals(state.getIsBreached())) {
                    recoverState(state, evaluationTime, updatedStates);
                }
            }
        }

        return new GroupAlertEvaluationResult(
                groupBudgetId,
                true,
                updatedStates,
                newNotifications
        );
    }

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

    private void processScopeTransition(
            Integer userId,
            String scopeType,
            String scopeKey,
            Integer groupBudgetId,
            Integer categoryId,
            boolean isBreached,
            String notificationType,
            String title,
            String message,
            Long observedAmount,
            Long thresholdAmount,
            LocalDateTime evaluationTime,
            List<BudgetAlertStateEntity> updatedStates,
            List<NotificationEntity> newNotifications
    ) {
        String alertType = ALERT_TYPE_OVERRUN;

        Optional<BudgetAlertStateEntity> existingOpt = budgetAlertStateRepository
                .findByUserIdAndScopeKeyAndAlertTypeWithLock(userId, scopeKey, alertType);

        BudgetAlertStateEntity state;
        if (existingOpt.isPresent()) {
            state = existingOpt.get();
        } else {
            state = new BudgetAlertStateEntity(
                    userId,
                    scopeType,
                    scopeKey,
                    null, // budgetId null for group scopes
                    groupBudgetId,
                    categoryId,
                    alertType
            );
        }

        boolean wasBreached = Boolean.TRUE.equals(state.getIsBreached());

        if (isBreached) {
            if (!wasBreached) {
                // New breach episode! (BR-G04)
                int nextEpisode = (state.getBreachEpisode() != null ? state.getBreachEpisode() : 0) + 1;
                state.setBreachEpisode(nextEpisode);
                state.setIsBreached(true);
                state.setBreachedSince(evaluationTime);
                state.setRecoveredAt(null);
                state.setLastEvaluatedAt(evaluationTime);

                state = budgetAlertStateRepository.save(state);
                updatedStates.add(state);

                // Persist exactly one notification for this member and breach episode
                NotificationEntity notification = new NotificationEntity(
                        userId,
                        state.getId(),
                        state.getBreachEpisode(),
                        notificationType,
                        title,
                        message
                );
                notification.setGroupBudgetId(groupBudgetId);
                notification.setCategoryId(categoryId);
                notification.setObservedAmount(observedAmount);
                notification.setThresholdAmount(thresholdAmount);
                notification.setStatus("PENDING");
                notification.setChannel("PUSH");
                notification.setAttemptCount(0);
                notification.setMaxAttempts(5);

                notification = notificationRepository.save(notification);
                newNotifications.add(notification);
            } else {
                // Already breached: preserve episode, do NOT duplicate notification (BR-G04)
                state.setLastEvaluatedAt(evaluationTime);
                state = budgetAlertStateRepository.save(state);
                updatedStates.add(state);
            }
        } else {
            if (wasBreached) {
                // Recovered from breach (BR-G05)
                state.setIsBreached(false);
                state.setRecoveredAt(evaluationTime);
                state.setLastEvaluatedAt(evaluationTime);
                state = budgetAlertStateRepository.save(state);
                updatedStates.add(state);
            } else {
                state.setLastEvaluatedAt(evaluationTime);
                state = budgetAlertStateRepository.save(state);
                updatedStates.add(state);
            }
        }
    }
}

