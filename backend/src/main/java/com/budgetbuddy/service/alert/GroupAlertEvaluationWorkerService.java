package com.budgetbuddy.service.alert;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;

import java.time.Duration;
import java.util.List;
import java.util.Objects;

/**
 * Orchestrating service for the background Group Budget Alert Evaluation Worker (Slice 4F.2).
 *
 * Coordinates:
 * - Atomic job claim through GroupAlertJobLeaseService (BR-G08)
 * - Isolated transaction evaluation through GroupAlertEvaluationService
 * - Version-aware DB fenced completion acknowledgement (BR-G10)
 * - Atomic side-effect rollback if worker lease expired or was superseded
 * - Bounded exponential backoff retry and terminal failure handling
 * - DB-authoritative UTC timestamps via PostgreSQL (clock_timestamp() AT TIME ZONE 'UTC')
 */
@Service
public class GroupAlertEvaluationWorkerService {

    private static final Logger logger = LoggerFactory.getLogger(GroupAlertEvaluationWorkerService.class);

    private final GroupAlertJobLeaseService leaseService;
    private final GroupAlertEvaluationService groupAlertEvaluationService;
    private final AlertWorkerProperties properties;
    private final TransactionRunner evaluationRunner;

    public GroupAlertEvaluationWorkerService(
            GroupAlertJobLeaseService leaseService,
            GroupAlertEvaluationService groupAlertEvaluationService,
            AlertWorkerProperties properties
    ) {
        this(leaseService, groupAlertEvaluationService, properties, TransactionRunner.NOOP);
    }

    @Autowired
    public GroupAlertEvaluationWorkerService(
            GroupAlertJobLeaseService leaseService,
            GroupAlertEvaluationService groupAlertEvaluationService,
            AlertWorkerProperties properties,
            TransactionRunner evaluationRunner
    ) {
        this.leaseService = Objects.requireNonNull(leaseService, "leaseService cannot be null");
        this.groupAlertEvaluationService = Objects.requireNonNull(groupAlertEvaluationService, "groupAlertEvaluationService cannot be null");
        this.properties = Objects.requireNonNull(properties, "properties cannot be null");
        this.evaluationRunner = evaluationRunner != null ? evaluationRunner : TransactionRunner.NOOP;
    }

    public AlertWorkerProperties getProperties() {
        return properties;
    }

    public GroupAlertJobLeaseService getLeaseService() {
        return leaseService;
    }

    public GroupAlertEvaluationService getGroupAlertEvaluationService() {
        return groupAlertEvaluationService;
    }

    /**
     * Polls and processes one batch of due group jobs.
     *
     * @return count of successfully acknowledged jobs.
     */
    public int processNextBatch() {
        if (!properties.isEnabled()) {
            return 0;
        }

        Duration leaseDuration = Duration.ofSeconds(properties.getLeaseDurationSeconds());

        List<ClaimedGroupJob> claimedJobs = leaseService.claimPendingJobs(
                properties.getBatchSize(),
                leaseDuration,
                properties.getMaxAttempts()
        );

        if (claimedJobs.isEmpty()) {
            return 0;
        }

        int successCount = 0;
        for (ClaimedGroupJob job : claimedJobs) {
            boolean success = processSingleJob(job);
            if (success) {
                successCount++;
            }
        }

        return successCount;
    }

    /**
     * Evaluates a single claimed group job and acknowledges completion or records failure.
     *
     * Invariant (BR-G10): Evaluation side effects and lease acknowledgment execute atomically
     * within the SAME database transaction.
     *
     * @param job the claimed group job representation
     * @return true if evaluation succeeded and was acknowledged; false otherwise
     */
    public boolean processSingleJob(ClaimedGroupJob job) {
        Objects.requireNonNull(job, "job cannot be null");

        try {
            evaluationRunner.runInTransaction(() -> {
                groupAlertEvaluationService.evaluateGroupBudget(job.groupBudgetId());
                boolean acknowledged = leaseService.acknowledgeSuccessCurrentTx(
                        job.id(),
                        job.requestedVersion(),
                        job.lockedUntil()
                );
                if (!acknowledged) {
                    throw new IllegalStateException("Lease lost or expired for group job " + job.id() + "; rolling back evaluation");
                }
                return null;
            });

            return true;
        } catch (Exception ex) {
            if (ex instanceof IllegalStateException && ex.getMessage() != null && ex.getMessage().contains("Lease lost or expired")) {
                logger.warn("Group Job {} evaluation rolled back: lease was lost or superseded", job.id());
                return false;
            }

            logger.error("Group Job {} evaluation threw exception: {}", job.id(), ex.getMessage(), ex);

            long backoffSeconds = computeBackoffSeconds(job.attemptCount());
            leaseService.recordFailure(
                    job.id(),
                    job.requestedVersion(),
                    job.attemptCount(),
                    properties.getMaxAttempts(),
                    backoffSeconds,
                    ex.getMessage(),
                    job.lockedUntil()
            );

            return false;
        }
    }

    /**
     * Computes exponential backoff delay in seconds for retrying a failed attempt.
     */
    public long computeBackoffSeconds(int attemptCount) {
        int exponent = Math.max(0, attemptCount - 1);
        double multiplier = Math.pow(properties.getBackoffMultiplier(), exponent);
        long delaySeconds = (long) (properties.getBackoffInitialDelaySeconds() * multiplier);
        return Math.min(delaySeconds, properties.getBackoffMaxDelaySeconds());
    }
}

