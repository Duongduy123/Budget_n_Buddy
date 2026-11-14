package com.budgetbuddy.service.alert;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.List;

/**
 * Isolated policy interface defining whether a specific financial scope is considered in breach.
 *
 * Encapsulates the distinction between actual threshold overrun (spent >= limit, alert_type = OVERRUN)
 * and speculative run-rate forecasting (projected >= limit, alert_type = FORECAST_OVERRUN).
 */
@FunctionalInterface
public interface AlertEvaluationPolicy {

    /**
     * Evaluate a scope (personal monthly budget or budget category limit).
     *
     * @param scopeType      "BUDGET" or "CATEGORY"
     * @param scopeKey       deterministic scope key, e.g. "budget:10" or "budget:10:cat:5"
     * @param budgetId       persisted budget ID
     * @param categoryId     persisted category ID (null for BUDGET scope)
     * @param observedSpent  aggregated spending for the month in whole VND
     * @param limitAmount    configured limit amount in whole VND
     * @param budgetMonth    first day of the month (e.g. 2026-11-01)
     * @param evaluationTime timestamp when evaluation is triggered
     * @return list of decisions indicating breach status, alert type, notification details, and monetary snapshots
     */
    List<AlertDecision> evaluate(
            String scopeType,
            String scopeKey,
            Integer budgetId,
            Integer categoryId,
            long observedSpent,
            long limitAmount,
            LocalDate budgetMonth,
            LocalDateTime evaluationTime
    );
}
