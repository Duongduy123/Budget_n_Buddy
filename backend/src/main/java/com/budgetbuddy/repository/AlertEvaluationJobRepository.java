package com.budgetbuddy.repository;

import com.budgetbuddy.entity.AlertEvaluationJobEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;

@Repository
public interface AlertEvaluationJobRepository extends JpaRepository<AlertEvaluationJobEntity, Integer> {

    Optional<AlertEvaluationJobEntity> findByUserIdAndBudgetMonth(Integer userId, LocalDate budgetMonth);

    List<AlertEvaluationJobEntity> findByStatusAndAvailableAtLessThanEqual(String status, LocalDateTime time);

    List<AlertEvaluationJobEntity> findByUserId(Integer userId);

    List<AlertEvaluationJobEntity> findByStatus(String status);

    long countByStatus(String status);

    @Query(value = """
        SELECT id FROM alert_evaluation_jobs
        WHERE (available_at IS NULL OR available_at <= (clock_timestamp() AT TIME ZONE 'UTC'))
          AND (locked_until IS NULL OR locked_until < (clock_timestamp() AT TIME ZONE 'UTC'))
          AND (
              status = 'PENDING'
              OR (status = 'PROCESSING' AND locked_until < (clock_timestamp() AT TIME ZONE 'UTC'))
          )
          AND requested_version > processed_version
        ORDER BY available_at ASC NULLS FIRST, id ASC
        LIMIT :limit
        FOR UPDATE SKIP LOCKED
        """, nativeQuery = true)
    List<Integer> findEligibleJobIdsForUpdate(@Param("limit") int limit);

    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query(value = """
        UPDATE alert_evaluation_jobs
        SET status = 'PROCESSING',
            locked_until = (clock_timestamp() AT TIME ZONE 'UTC') + (:leaseSeconds * INTERVAL '1 second'),
            attempt_count = CASE
                WHEN status = 'PENDING' AND attempt_count >= :maxAttempts THEN 1
                ELSE attempt_count + 1
            END,
            updated_at = (clock_timestamp() AT TIME ZONE 'UTC')
        WHERE id = :id
        """, nativeQuery = true)
    int claimJob(
        @Param("id") Integer id,
        @Param("leaseSeconds") int leaseSeconds,
        @Param("maxAttempts") int maxAttempts
    );

    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query(value = """
        UPDATE alert_evaluation_jobs
        SET processed_version = :evaluatedVersion,
            status = CASE
                WHEN requested_version > :evaluatedVersion THEN 'PENDING'
                ELSE 'COMPLETED'
            END,
            locked_until = NULL,
            available_at = CASE
                WHEN requested_version > :evaluatedVersion THEN (clock_timestamp() AT TIME ZONE 'UTC')
                ELSE NULL
            END,
            attempt_count = 0,
            last_error = NULL
        WHERE id = :id
          AND locked_until = :claimedLockedUntil
          AND locked_until >= (clock_timestamp() AT TIME ZONE 'UTC')
        """, nativeQuery = true)
    int acknowledgeSuccess(
        @Param("id") Integer id,
        @Param("evaluatedVersion") Integer evaluatedVersion,
        @Param("claimedLockedUntil") LocalDateTime claimedLockedUntil
    );

    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query(value = """
        UPDATE alert_evaluation_jobs
        SET status = CASE
                WHEN requested_version > :claimedRequestedVersion THEN 'PENDING'
                WHEN :attemptCount >= :maxAttempts THEN 'FAILED'
                ELSE 'PENDING'
            END,
            attempt_count = CASE
                WHEN requested_version > :claimedRequestedVersion THEN 0
                ELSE :attemptCount
            END,
            available_at = CASE
                WHEN requested_version > :claimedRequestedVersion THEN (clock_timestamp() AT TIME ZONE 'UTC')
                WHEN :attemptCount >= :maxAttempts THEN NULL
                ELSE (clock_timestamp() AT TIME ZONE 'UTC') + (:backoffSeconds * INTERVAL '1 second')
            END,
            locked_until = NULL,
            last_error = :errorMessage
        WHERE id = :id
          AND locked_until = :claimedLockedUntil
          AND locked_until >= (clock_timestamp() AT TIME ZONE 'UTC')
        """, nativeQuery = true)
    int recordFailure(
        @Param("id") Integer id,
        @Param("claimedRequestedVersion") Integer claimedRequestedVersion,
        @Param("attemptCount") Integer attemptCount,
        @Param("maxAttempts") int maxAttempts,
        @Param("backoffSeconds") long backoffSeconds,
        @Param("errorMessage") String errorMessage,
        @Param("claimedLockedUntil") LocalDateTime claimedLockedUntil
    );

    @Query(value = """
        SELECT COUNT(*) > 0 FROM alert_evaluation_jobs
        WHERE id = :id
          AND locked_until = :claimedLockedUntil
          AND locked_until >= (clock_timestamp() AT TIME ZONE 'UTC')
        """, nativeQuery = true)
    boolean isLeaseValid(
        @Param("id") Integer id,
        @Param("claimedLockedUntil") LocalDateTime claimedLockedUntil
    );

    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query(value = """
        INSERT INTO alert_evaluation_jobs (
            user_id,
            budget_month,
            requested_version,
            processed_version,
            status,
            attempt_count,
            available_at
        ) VALUES (
            :userId,
            :budgetMonth,
            1,
            0,
            'PENDING',
            0,
            (clock_timestamp() AT TIME ZONE 'UTC')
        )
        ON CONFLICT (user_id, budget_month) DO UPDATE SET
            requested_version = alert_evaluation_jobs.requested_version + 1,
            status = 'PENDING',
            available_at = COALESCE(alert_evaluation_jobs.available_at, (clock_timestamp() AT TIME ZONE 'UTC'))
        """, nativeQuery = true)
    int upsertJob(@Param("userId") Integer userId, @Param("budgetMonth") LocalDate budgetMonth);
}
