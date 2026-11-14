package com.budgetbuddy.service.alert;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;

import java.time.Duration;
import java.util.List;
import java.util.Objects;

/**
 * Orchestrating service for the background Alert Evaluation Worker (Slice 4D).
 *
 * Coordinates:
 * - Atomic job claim through AlertJobLeaseService
 * - Isolated transaction evaluation through AlertEvaluationService
 * - Version-aware DB fenced completion acknowledgement
 * - Bounded exponential backoff retry and terminal failure handling
 * - DB-authoritative UTC timestamps via PostgreSQL (clock_timestamp() AT TIME ZONE 'UTC')
 */
@Service
public class AlertEvaluationWorkerService {

    private static final Logger logger = LoggerFactory.getLogger(AlertEvaluationWorkerService.class);

    private final AlertJobLeaseService leaseService;
    private final AlertEvaluationService alertEvaluationService;
    private final AlertWorkerProperties properties;
    private final TransactionRunner evaluationRunner;

    public AlertEvaluationWorkerService(
            AlertJobLeaseService leaseService,
            AlertEvaluationService alertEvaluationService,
            AlertWorkerProperties properties
    ) {
        this(leaseService, alertEvaluationService, properties, TransactionRunner.NOOP);
    }

    @Autowired
    public AlertEvaluationWorkerService(
            AlertJobLeaseService leaseService,
            AlertEvaluationService alertEvaluationService,
            AlertWorkerProperties properties,
            TransactionRunner evaluationRunner
    ) {
        this.leaseService = Objects.requireNonNull(leaseService, "leaseService cannot be null");
        this.alertEvaluationService = Objects.requireNonNull(alertEvaluationService, "alertEvaluationService cannot be null");
        this.properties = Objects.requireNonNull(properties, "properties cannot be null");
        this.evaluationRunner = evaluationRunner != null ? evaluationRunner : TransactionRunner.NOOP;
    }

    public AlertWorkerProperties getProperties() {
        return properties;
    }

    public AlertJobLeaseService getLeaseService() {
        return leaseService;
    }

    public AlertEvaluationService getAlertEvaluationService() {
        return alertEvaluationService;
    }

    /**
     * Polls and processes one batch of due jobs.
     *
     * @return count of successfully acknowledged jobs.
     */
    public int processNextBatch() {
        if (!properties.isEnabled()) {
            return 0;
        }

        Duration leaseDuration = Duration.ofSeconds(properties.getLeaseDurationSeconds());

        List<ClaimedJob> claimedJobs = leaseService.claimPendingJobs(
                properties.getBatchSize(),
                leaseDuration,
                properties.getMaxAttempts()
        );

        if (claimedJobs.isEmpty()) {
            return 0;
        }

        int successCount = 0;
        for (ClaimedJob job : claimedJobs) {
            boolean success = processSingleJob(job);
            if (success) {
                successCount++;
            }
        }

        return successCount;
    }

    /**
     * Evaluates a single claimed job and acknowledges completion or records failure.
     *
     * @param job the claimed job representation
     * @return true if evaluation succeeded and was acknowledged; false otherwise
     */
    public boolean processSingleJob(ClaimedJob job) {
        Objects.requireNonNull(job, "job cannot be null");

        try {
            // Evaluation and lease acknowledgment execute atomically within the SAME transaction boundary
            evaluationRunner.runInTransaction(() -> {
                alertEvaluationService.evaluateUserMonth(job.userId(), job.budgetMonth());
                boolean acknowledged = leaseService.acknowledgeSuccessCurrentTx(
                        job.id(),
                        job.requestedVersion(),
                        job.lockedUntil()
                );
                if (!acknowledged) {
                    throw new IllegalStateException("Lease lost or expired for job " + job.id() + "; rolling back evaluation");
                }
                return null;
            });

            return true;
        } catch (Exception ex) {
            if (ex instanceof IllegalStateException && ex.getMessage() != null && ex.getMessage().contains("Lease lost or expired")) {
                logger.warn("Job {} evaluation rolled back: lease was lost or superseded", job.id());
                return false;
            }

            logger.error("Job {} evaluation threw exception: {}", job.id(), ex.getMessage(), ex);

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
