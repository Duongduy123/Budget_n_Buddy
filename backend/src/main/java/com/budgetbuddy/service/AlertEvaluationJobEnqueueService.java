package com.budgetbuddy.service;

import com.budgetbuddy.entity.AlertEvaluationJobEntity;
import com.budgetbuddy.repository.AlertEvaluationJobRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;

/**
 * Service providing atomic, durable enqueueing of AlertEvaluationJobs
 * whenever relevant persisted financial mutations (transactions, budgets) occur.
 *
 * Invariants:
 * - Operates with Propagation.MANDATORY to ensure it participates in the caller's active database transaction.
 * - Enforces userId is a positive Integer and budgetMonth is normalized to the first day of the month.
 * - Uses an atomic PostgreSQL UPSERT (INSERT ... ON CONFLICT (user_id, budget_month) DO UPDATE) to avoid race conditions.
 */
@Service
public class AlertEvaluationJobEnqueueService {

    private final AlertEvaluationJobRepository alertEvaluationJobRepository;

    public AlertEvaluationJobEnqueueService(AlertEvaluationJobRepository alertEvaluationJobRepository) {
        this.alertEvaluationJobRepository = alertEvaluationJobRepository;
    }

    @Transactional(propagation = Propagation.MANDATORY)
    public AlertEvaluationJobEntity enqueue(Integer userId, LocalDate budgetMonth) {
        if (userId == null || userId <= 0) {
            throw new IllegalArgumentException("userId must be a positive integer, got: " + userId);
        }
        if (budgetMonth == null) {
            throw new IllegalArgumentException("budgetMonth cannot be null");
        }

        LocalDate normalizedMonth = budgetMonth.withDayOfMonth(1);
        alertEvaluationJobRepository.upsertJob(userId, normalizedMonth);

        return alertEvaluationJobRepository.findByUserIdAndBudgetMonth(userId, normalizedMonth)
                .orElseThrow(() -> new IllegalStateException("Failed to retrieve alert evaluation job after atomic upsert"));
    }
}

