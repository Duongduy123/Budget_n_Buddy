package com.budgetbuddy.service.alert;

import com.budgetbuddy.entity.BudgetEntity;
import com.budgetbuddy.repository.BudgetAlertStateRepository;
import com.budgetbuddy.repository.BudgetRepository;
import com.budgetbuddy.service.AlertEvaluationJobEnqueueService;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.time.ZoneId;
import java.util.List;
import java.util.Objects;

/**
 * Service providing scheduled daily reevaluation of active current-month budgets
 * and automatic month-boundary recovery for prior-month forecast overruns (Slice 4F.1).
 *
 * Ensures Linear Run-Rate forecast alerts stay synchronized as calendar days advance,
 * even when no new financial transactions occur on a given day.
 *
 * Automatically enqueues recovery evaluation for prior-month budgets with active
 * FORECAST_OVERRUN states when the calendar month transitions.
 *
 * Reuses the existing durable alert_evaluation_jobs queue, atomic version fencing,
 * and background worker infrastructure.
 */
@Service
@ConditionalOnProperty(name = "budgetbuddy.alert.daily-reevaluation-enabled", havingValue = "true", matchIfMissing = true)
public class DailyBudgetAlertReevaluationService {

    private static final Logger logger = LoggerFactory.getLogger(DailyBudgetAlertReevaluationService.class);

    public static final ZoneId BUSINESS_ZONE = ZoneId.of("Asia/Ho_Chi_Minh");

    private final BudgetRepository budgetRepository;
    private final BudgetAlertStateRepository budgetAlertStateRepository;
    private final AlertEvaluationJobEnqueueService jobEnqueueService;

    @Autowired
    public DailyBudgetAlertReevaluationService(
            BudgetRepository budgetRepository,
            BudgetAlertStateRepository budgetAlertStateRepository,
            AlertEvaluationJobEnqueueService jobEnqueueService
    ) {
        this.budgetRepository = Objects.requireNonNull(budgetRepository, "budgetRepository cannot be null");
        this.budgetAlertStateRepository = Objects.requireNonNull(budgetAlertStateRepository, "budgetAlertStateRepository cannot be null");
        this.jobEnqueueService = Objects.requireNonNull(jobEnqueueService, "jobEnqueueService cannot be null");
    }

    /**
     * Scheduled daily sweep running every day at 01:00 AM Asia/Ho_Chi_Minh.
     */
    @Scheduled(cron = "${budgetbuddy.alert.daily-reevaluation-cron:0 0 1 * * ?}", zone = "Asia/Ho_Chi_Minh")
    public void runDailySweep() {
        LocalDate currentMonth = LocalDate.now(BUSINESS_ZONE).withDayOfMonth(1);
        int currentEnqueued = reevaluateBudgetsForMonth(currentMonth);
        int recoveryEnqueued = reevaluatePriorMonthActiveForecastBreaches(currentMonth);
        logger.info("Daily sweep enqueued {} current budget(s) and {} prior-month recovery job(s) for month {}",
                currentEnqueued, recoveryEnqueued, currentMonth);
    }

    /**
     * Enqueues evaluation jobs for all active budgets in the given month.
     * Can be invoked programmatically or in integration tests.
     *
     * @param month Normalized first day of the month
     * @return Number of jobs successfully enqueued
     */
    @Transactional
    public int reevaluateBudgetsForMonth(LocalDate month) {
        if (month == null) {
            throw new IllegalArgumentException("month cannot be null");
        }
        LocalDate normalizedMonth = month.withDayOfMonth(1);
        List<BudgetEntity> activeBudgets = budgetRepository.findByMonth(normalizedMonth);

        int count = 0;
        for (BudgetEntity budget : activeBudgets) {
            jobEnqueueService.enqueue(budget.getUserId(), normalizedMonth);
            count++;
        }
        return count;
    }

    /**
     * Identifies prior-month budgets that still have active FORECAST_OVERRUN states
     * (both BUDGET and CATEGORY scopes) and enqueues them for recovery evaluation.
     *
     * Only touches budgets that actually require forecast recovery, avoiding
     * unnecessary historical scanning.
     *
     * @param currentMonth The active current business month
     * @return Number of prior-month recovery evaluation jobs enqueued
     */
    @Transactional
    public int reevaluatePriorMonthActiveForecastBreaches(LocalDate currentMonth) {
        if (currentMonth == null) {
            throw new IllegalArgumentException("currentMonth cannot be null");
        }
        LocalDate normalizedMonth = currentMonth.withDayOfMonth(1);
        List<Object[]> priorBreaches = budgetAlertStateRepository.findPriorMonthActiveForecastBreaches(normalizedMonth);

        int count = 0;
        for (Object[] row : priorBreaches) {
            Integer userId = (Integer) row[0];
            LocalDate budgetMonth = (LocalDate) row[1];
            jobEnqueueService.enqueue(userId, budgetMonth);
            count++;
        }
        return count;
    }
}
