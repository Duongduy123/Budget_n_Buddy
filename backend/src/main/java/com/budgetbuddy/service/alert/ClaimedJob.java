package com.budgetbuddy.service.alert;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.Objects;

/**
 * Immutable value representation of an atomically claimed alert evaluation job.
 */
public record ClaimedJob(
    Integer id,
    Integer userId,
    LocalDate budgetMonth,
    Integer requestedVersion,
    Integer attemptCount,
    LocalDateTime lockedUntil
) {
    public ClaimedJob {
        Objects.requireNonNull(id, "id cannot be null");
        Objects.requireNonNull(userId, "userId cannot be null");
        Objects.requireNonNull(budgetMonth, "budgetMonth cannot be null");
        Objects.requireNonNull(requestedVersion, "requestedVersion cannot be null");
        Objects.requireNonNull(attemptCount, "attemptCount cannot be null");
        Objects.requireNonNull(lockedUntil, "lockedUntil cannot be null");
    }
}

