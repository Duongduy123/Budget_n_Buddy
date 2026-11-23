package com.budgetbuddy.service.push;

import java.time.LocalDateTime;

public record ClaimedNotification(
        Integer id,
        Integer userId,
        int attemptCount,
        LocalDateTime processingLeaseUntil
) {}

