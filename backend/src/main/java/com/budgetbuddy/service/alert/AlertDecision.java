package com.budgetbuddy.service.alert;

/**
 * Value object representing the outcome of evaluating an alert policy against a budget/category scope.
 */
public record AlertDecision(
        boolean isBreached,
        String alertType,
        String notificationType,
        String title,
        String message,
        Long observedAmount,
        Long thresholdAmount,
        Long forecastAmount
) {
    public static AlertDecision safe(
            String alertType,
            Long observedAmount,
            Long thresholdAmount
    ) {
        return new AlertDecision(
                false,
                alertType,
                null,
                null,
                null,
                observedAmount,
                thresholdAmount,
                null
        );
    }

    public static AlertDecision breach(
            String alertType,
            String notificationType,
            String title,
            String message,
            Long observedAmount,
            Long thresholdAmount,
            Long forecastAmount
    ) {
        return new AlertDecision(
                true,
                alertType,
                notificationType,
                title,
                message,
                observedAmount,
                thresholdAmount,
                forecastAmount
        );
    }
}

