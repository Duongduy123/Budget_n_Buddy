package com.budgetbuddy.service;

import com.budgetbuddy.entity.GroupAlertEvaluationJobEntity;
import com.budgetbuddy.repository.GroupAlertEvaluationJobRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/**
 * Service providing atomic, durable enqueueing of GroupAlertEvaluationJobs
 * whenever relevant persisted financial mutations (transactions, group budgets, category limits) occur (Slice 4F.2).
 *
 * Invariants:
 * - Operates with Propagation.MANDATORY to participate in the caller's active database transaction.
 * - Enforces groupBudgetId is a positive Integer.
 * - Uses an atomic PostgreSQL UPSERT to avoid race conditions and coalesce repeated requests (BR-G09).
 */
@Service
public class GroupAlertEvaluationJobEnqueueService {

    private final GroupAlertEvaluationJobRepository groupAlertEvaluationJobRepository;

    public GroupAlertEvaluationJobEnqueueService(GroupAlertEvaluationJobRepository groupAlertEvaluationJobRepository) {
        this.groupAlertEvaluationJobRepository = groupAlertEvaluationJobRepository;
    }

    @Transactional(propagation = Propagation.MANDATORY)
    public GroupAlertEvaluationJobEntity enqueue(Integer groupBudgetId) {
        if (groupBudgetId == null || groupBudgetId <= 0) {
            throw new IllegalArgumentException("groupBudgetId must be a positive integer, got: " + groupBudgetId);
        }

        groupAlertEvaluationJobRepository.upsertJob(groupBudgetId);

        return groupAlertEvaluationJobRepository.findByGroupBudgetId(groupBudgetId)
                .orElseThrow(() -> new IllegalStateException("Failed to retrieve group alert evaluation job after atomic upsert"));
    }
}

