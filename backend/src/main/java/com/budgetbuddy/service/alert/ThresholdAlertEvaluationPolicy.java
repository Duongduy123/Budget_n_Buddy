package com.budgetbuddy.service.alert;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;

/**
 * Standard implementation of AlertEvaluationPolicy.
 *
 * Implements deterministic personal threshold evaluation with a strict, testable
 * policy boundary between actual overspending (spent >= limit, alert_type = OVERRUN)
 * and speculative run-rate forecasting (alert_type = FORECAST_OVERRUN).
 */
public class ThresholdAlertEvaluationPolicy implements AlertEvaluationPolicy {

    public static final String ALERT_TYPE_OVERRUN = "OVERRUN";
    public static final String ALERT_TYPE_FORECAST_OVERRUN = "FORECAST_OVERRUN";

    public static final String NOTIFICATION_TYPE_BUDGET_OVERRUN = "BUDGET_OVERRUN";
    public static final String NOTIFICATION_TYPE_CATEGORY_OVERRUN = "CATEGORY_OVERRUN";
    public static final String NOTIFICATION_TYPE_BUDGET_WARNING = "BUDGET_WARNING";
    public static final String NOTIFICATION_TYPE_CATEGORY_WARNING = "CATEGORY_WARNING";

    @FunctionalInterface
    public interface ForecastCalculator {
        /**
         * Calculates projected spending for the period, rounded HALF_UP to whole VND,
         * or returns null if history is insufficient or period is ineligible.
         */
        Long calculateForecast(long observedSpent, long limitAmount, LocalDate budgetMonth, LocalDateTime evaluationTime);

        /**
         * Evaluates whether an unrounded forecast mathematically breaches the threshold (BR-F01, BR-F06).
         * Default fallback compares the rounded forecast against the limit.
         */
        default boolean isForecastBreached(long observedSpent, long limitAmount, LocalDate budgetMonth, LocalDateTime evaluationTime) {
            Long forecast = calculateForecast(observedSpent, limitAmount, budgetMonth, evaluationTime);
            return forecast != null && forecast >= limitAmount;
        }
    }

    private final ForecastCalculator forecastCalculator;

    public ThresholdAlertEvaluationPolicy() {
        this((ForecastCalculator) null);
    }

    public ThresholdAlertEvaluationPolicy(ForecastCalculator forecastCalculator) {
        this.forecastCalculator = forecastCalculator;
    }

    public ThresholdAlertEvaluationPolicy(String alertType) {
        this((ForecastCalculator) null);
    }

    public ThresholdAlertEvaluationPolicy(String alertType, ForecastCalculator forecastCalculator) {
        this(forecastCalculator);
    }

    public ForecastCalculator getForecastCalculator() {
        return forecastCalculator;
    }

    @Override
    public List<AlertDecision> evaluate(
            String scopeType,
            String scopeKey,
            Integer budgetId,
            Integer categoryId,
            long observedSpent,
            long limitAmount,
            LocalDate budgetMonth,
            LocalDateTime evaluationTime
    ) {
        List<AlertDecision> decisions = new ArrayList<>(2);

        String scopeLabel = "BUDGET".equalsIgnoreCase(scopeType)
                ? "Tổng ngân sách tháng " + budgetMonth.getMonthValue() + "/" + budgetMonth.getYear()
                : "Hạn mức danh mục";

        // 1. Direct actual threshold evaluation: spent >= limit -> alert_type = OVERRUN
        // Unconditional: actual overrun does NOT require a forecast calculator
        if (observedSpent >= limitAmount) {
            String notificationType = "BUDGET".equalsIgnoreCase(scopeType)
                    ? NOTIFICATION_TYPE_BUDGET_OVERRUN
                    : NOTIFICATION_TYPE_CATEGORY_OVERRUN;
            String title = "Cảnh báo vượt " + scopeLabel;
            String message = String.format("Chi tiêu đã đạt %,d VND, vượt hạn mức %,d VND.", observedSpent, limitAmount);

            decisions.add(AlertDecision.breach(
                    ALERT_TYPE_OVERRUN,
                    notificationType,
                    title,
                    message,
                    observedSpent,
                    limitAmount,
                    null // forecastAmount is only populated when an actual forecast is available
            ));
        } else {
            decisions.add(AlertDecision.safe(ALERT_TYPE_OVERRUN, observedSpent, limitAmount));
        }

        // 2. Speculative forecast evaluation: alert_type = FORECAST_OVERRUN
        // Only evaluated if a forecast calculator is provided AND evaluationTime is provided
        if (forecastCalculator != null && evaluationTime != null) {
            if (observedSpent < limitAmount) {
                Long forecast = forecastCalculator.calculateForecast(observedSpent, limitAmount, budgetMonth, evaluationTime);
                boolean isBreached = forecastCalculator.isForecastBreached(observedSpent, limitAmount, budgetMonth, evaluationTime);
                if (isBreached && forecast != null) {
                    String notificationType = "BUDGET".equalsIgnoreCase(scopeType)
                            ? NOTIFICATION_TYPE_BUDGET_WARNING
                            : NOTIFICATION_TYPE_CATEGORY_WARNING;
                    String title = "Dự báo vượt " + scopeLabel;
                    String message = String.format(
                            "Chi tiêu hiện tại %,d VND. Dự báo cuối kỳ %,d VND, có nguy cơ vượt hạn mức %,d VND.",
                            observedSpent, forecast, limitAmount
                    );

                    decisions.add(AlertDecision.breach(
                            ALERT_TYPE_FORECAST_OVERRUN,
                            notificationType,
                            title,
                            message,
                            observedSpent,
                            limitAmount,
                            forecast
                    ));
                } else {
                    decisions.add(AlertDecision.safe(ALERT_TYPE_FORECAST_OVERRUN, observedSpent, limitAmount));
                }
            } else {
                // Actual overrun has already materialized; clear speculative forecast alert
                decisions.add(AlertDecision.safe(ALERT_TYPE_FORECAST_OVERRUN, observedSpent, limitAmount));
            }
        }

        return decisions;
    }
}
