package com.budgetbuddy.service.alert;

import com.budgetbuddy.entity.GroupAlertEvaluationJobEntity;
import com.budgetbuddy.repository.GroupAlertEvaluationJobRepository;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;

import java.time.Duration;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Objects;

/**
 * Service managing database lease lifecycle and transactional fencing for GroupAlertEvaluationJobs (Slice 4F.2).
 *
 * Enforces:
 * - Atomic job claiming with PostgreSQL FOR UPDATE SKIP LOCKED
 * - Prevention of concurrent claim on valid active leases
 * - Detection and transition to FAILED for crashed/poison-pill jobs exceeding max attempts
 * - Safe reset and reactivation of FAILED jobs upon new financial mutation enqueue
 * - Fencing against stale/expired workers during completion or failure recording
 * - Fully database-authoritative UTC timestamps via (clock_timestamp() AT TIME ZONE 'UTC')
 */
@Service
public class GroupAlertJobLeaseService {

    private static final Logger logger = LoggerFactory.getLogger(GroupAlertJobLeaseService.class);

    private final GroupAlertEvaluationJobRepository jobRepository;
    private final TransactionRunner transactionRunner;

    public GroupAlertJobLeaseService(GroupAlertEvaluationJobRepository jobRepository) {
        this(jobRepository, TransactionRunner.NOOP);
    }

    @Autowired
    public GroupAlertJobLeaseService(GroupAlertEvaluationJobRepository jobRepository, TransactionRunner transactionRunner) {
        this.jobRepository = Objects.requireNonNull(jobRepository, "jobRepository cannot be null");
        this.transactionRunner = transactionRunner != null ? transactionRunner : TransactionRunner.NOOP;
    }

    /**
     * Atomically claims up to limit eligible pending or expired-lease jobs in an isolated transaction.
     */
    public List<ClaimedGroupJob> claimPendingJobs(int limit, Duration leaseDuration, int maxAttempts) {
        if (limit <= 0) {
            return Collections.emptyList();
        }
        final int leaseSeconds = (int) Math.max(1, leaseDuration.toSeconds());

        return transactionRunner.runInTransaction(() -> {
            List<Integer> candidateIds = jobRepository.findEligibleJobIdsForUpdate(limit);
            if (candidateIds.isEmpty()) {
                return Collections.emptyList();
            }

            List<GroupAlertEvaluationJobEntity> candidates = jobRepository.findAllById(candidateIds);
            List<ClaimedGroupJob> claimed = new ArrayList<>(candidates.size());

            for (GroupAlertEvaluationJobEntity candidate : candidates) {
                // If candidate had expired processing and reached maxAttempts: mark FAILED
                if ("PROCESSING".equals(candidate.getStatus()) && candidate.getAttemptCount() >= maxAttempts) {
                    logger.warn("Group Job {} reached terminal failure: attempt_count={} >= maxAttempts={} with expired lease",
                            candidate.getId(), candidate.getAttemptCount(), maxAttempts);
                    candidate.setStatus("FAILED");
                    candidate.setLockedUntil(null);
                    candidate.setAvailableAt(null);
                    candidate.setLastError("Terminal failure: exceeded maximum attempts (" + maxAttempts + ") due to expired leases");
                    jobRepository.save(candidate);
                    continue;
                }

                // Execute DB-authoritative atomic claim
                jobRepository.claimJob(candidate.getId(), leaseSeconds, maxAttempts);

                // Fetch refreshed state
                GroupAlertEvaluationJobEntity refreshed = jobRepository.findById(candidate.getId()).orElseThrow();
                claimed.add(new ClaimedGroupJob(
                        refreshed.getId(),
                        refreshed.getGroupBudgetId(),
                        refreshed.getRequestedVersion(),
                        refreshed.getAttemptCount(),
                        refreshed.getLockedUntil()
                ));
            }

            jobRepository.flush();
            return claimed;
        });
    }

    /**
     * Checks whether a worker's lease is currently valid in the database (same lease timestamp and not expired).
     */
    public boolean isLeaseValid(Integer jobId, LocalDateTime claimedLockedUntil) {
        if (jobId == null || claimedLockedUntil == null) {
            return false;
        }
        return jobRepository.isLeaseValid(jobId, claimedLockedUntil);
    }

    /**
     * Atomically acknowledges successful evaluation within the caller's current transaction.
     * Uses DB fencing (locked_until = claimedLockedUntil and not expired).
     *
     * @return true if successfully acknowledged; false if lease was lost, expired, or claimed by another worker.
     */
    public boolean acknowledgeSuccessCurrentTx(Integer jobId, Integer evaluatedVersion, LocalDateTime claimedLockedUntil) {
        if (jobId == null || evaluatedVersion == null || claimedLockedUntil == null) {
            return false;
        }
        int rowsUpdated = jobRepository.acknowledgeSuccess(jobId, evaluatedVersion, claimedLockedUntil);
        if (rowsUpdated == 0) {
            logger.warn("Acknowledge success rejected for Group Job {}: lease expired or superseded by another claim", jobId);
            return false;
        }
        return true;
    }

    /**
     * Acknowledges successful evaluation of the claimed version in an isolated transaction.
     * Uses atomic DB fencing (locked_until = claimedLockedUntil and not expired).
     *
     * @return true if successfully acknowledged; false if lease was lost, expired, or claimed by another worker.
     */
    public boolean acknowledgeSuccess(Integer jobId, Integer evaluatedVersion, LocalDateTime claimedLockedUntil) {
        if (jobId == null || evaluatedVersion == null || claimedLockedUntil == null) {
            return false;
        }
        return transactionRunner.runInTransaction(() ->
                acknowledgeSuccessCurrentTx(jobId, evaluatedVersion, claimedLockedUntil)
        );
    }

    /**
     * Records evaluation failure and sets retry backoff or terminal FAILED in an isolated transaction.
     * Uses atomic DB fencing (locked_until = claimedLockedUntil and not expired).
     *
     * @return true if failure was successfully recorded; false if lease was lost, expired, or claimed by another worker.
     */
    public boolean recordFailure(
            Integer jobId,
            Integer claimedRequestedVersion,
            int attemptCount,
            int maxAttempts,
            long backoffSeconds,
            String errorMessage,
            LocalDateTime claimedLockedUntil
    ) {
        if (jobId == null || claimedRequestedVersion == null || claimedLockedUntil == null) {
            return false;
        }
        return transactionRunner.runInTransaction(() -> {
            int rowsUpdated = jobRepository.recordFailure(
                    jobId,
                    claimedRequestedVersion,
                    attemptCount,
                    maxAttempts,
                    backoffSeconds,
                    errorMessage,
                    claimedLockedUntil
            );
            if (rowsUpdated == 0) {
                logger.warn("Record failure rejected for Group Job {}: lease expired or superseded by another claim", jobId);
                return false;
            }
            return true;
        });
    }
}

