package com.budgetbuddy.service.alert;

import java.time.LocalDateTime;

/**
 * Value object representing an atomically claimed group alert evaluation job lease.
 */
public record ClaimedGroupJob(
        Integer id,
        Integer groupBudgetId,
        Integer requestedVersion,
        int attemptCount,
        LocalDateTime lockedUntil
) {
}

