package com.budgetbuddy.notification;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;

@Repository
public interface NotificationRepository extends JpaRepository<NotificationEntity, Integer> {

    Optional<NotificationEntity> findByAlertStateIdAndBreachEpisode(Integer alertStateId, Integer breachEpisode);

    List<NotificationEntity> findByUserIdOrderByCreatedAtDesc(Integer userId);

    List<NotificationEntity> findByStatusAndNextAttemptAtLessThanEqual(String status, LocalDateTime time);

    List<NotificationEntity> findByUserIdAndReadAtIsNullOrderByCreatedAtDesc(Integer userId);

    List<NotificationEntity> findByUserIdOrderByCreatedAtDescIdDesc(Integer userId);

    long countByUserIdAndReadAtIsNull(Integer userId);

    Optional<NotificationEntity> findByIdAndUserId(Integer id, Integer userId);

    @org.springframework.data.jpa.repository.Query(value = """
        SELECT EXISTS (SELECT 1 FROM notifications
        WHERE id = :id AND user_id = :userId AND status = 'PENDING'
          AND processing_lease_until = :claimedLeaseUntil
          AND processing_lease_until >= (clock_timestamp() AT TIME ZONE 'UTC'))
        """, nativeQuery = true)
    boolean hasActiveDeliveryLease(
        @org.springframework.data.repository.query.Param("id") Integer id,
        @org.springframework.data.repository.query.Param("userId") Integer userId,
        @org.springframework.data.repository.query.Param("claimedLeaseUntil") LocalDateTime claimedLeaseUntil);

    @org.springframework.data.jpa.repository.Query(value = """
        SELECT id FROM notifications
        WHERE status = 'PENDING'
          AND (next_attempt_at IS NULL OR next_attempt_at <= (clock_timestamp() AT TIME ZONE 'UTC'))
          AND (processing_lease_until IS NULL OR processing_lease_until < (clock_timestamp() AT TIME ZONE 'UTC'))
        ORDER BY next_attempt_at ASC NULLS FIRST, id ASC
        LIMIT :limit
        FOR UPDATE SKIP LOCKED
        """, nativeQuery = true)
    List<Integer> findEligibleNotificationIdsForDelivery(@org.springframework.data.repository.query.Param("limit") int limit);

    @org.springframework.data.jpa.repository.Modifying(clearAutomatically = true, flushAutomatically = true)
    @org.springframework.data.jpa.repository.Query(value = """
        UPDATE notifications
        SET processing_lease_until = (clock_timestamp() AT TIME ZONE 'UTC') + (:leaseSeconds * INTERVAL '1 second'),
            attempt_count = attempt_count + 1,
            updated_at = (clock_timestamp() AT TIME ZONE 'UTC')
        WHERE id = :id
        """, nativeQuery = true)
    int claimNotificationForDelivery(
        @org.springframework.data.repository.query.Param("id") Integer id,
        @org.springframework.data.repository.query.Param("leaseSeconds") int leaseSeconds
    );

    @org.springframework.data.jpa.repository.Modifying(clearAutomatically = true, flushAutomatically = true)
    @org.springframework.data.jpa.repository.Query(value = """
        UPDATE notifications
        SET status = 'SENT',
            sent_at = (clock_timestamp() AT TIME ZONE 'UTC'),
            processing_lease_until = NULL,
            provider_message_id = :providerMessageId,
            last_error = NULL,
            updated_at = (clock_timestamp() AT TIME ZONE 'UTC')
        WHERE id = :id
          AND processing_lease_until = :claimedLeaseUntil
          AND processing_lease_until >= (clock_timestamp() AT TIME ZONE 'UTC')
        """, nativeQuery = true)
    int recordDeliverySuccess(
        @org.springframework.data.repository.query.Param("id") Integer id,
        @org.springframework.data.repository.query.Param("providerMessageId") String providerMessageId,
        @org.springframework.data.repository.query.Param("claimedLeaseUntil") LocalDateTime claimedLeaseUntil
    );

    @org.springframework.data.jpa.repository.Modifying(clearAutomatically = true, flushAutomatically = true)
    @org.springframework.data.jpa.repository.Query(value = """
        UPDATE notifications
        SET status = CASE
                WHEN attempt_count >= :maxAttempts THEN 'FAILED'
                ELSE 'PENDING'
            END,
            next_attempt_at = CASE
                WHEN attempt_count >= :maxAttempts THEN NULL
                ELSE (clock_timestamp() AT TIME ZONE 'UTC') + (:backoffSeconds * INTERVAL '1 second')
            END,
            processing_lease_until = NULL,
            last_error = :lastError,
            updated_at = (clock_timestamp() AT TIME ZONE 'UTC')
        WHERE id = :id
          AND processing_lease_until = :claimedLeaseUntil
          AND processing_lease_until >= (clock_timestamp() AT TIME ZONE 'UTC')
        """, nativeQuery = true)
    int recordDeliveryFailure(
        @org.springframework.data.repository.query.Param("id") Integer id,
        @org.springframework.data.repository.query.Param("maxAttempts") int maxAttempts,
        @org.springframework.data.repository.query.Param("backoffSeconds") long backoffSeconds,
        @org.springframework.data.repository.query.Param("lastError") String lastError,
        @org.springframework.data.repository.query.Param("claimedLeaseUntil") LocalDateTime claimedLeaseUntil
    );

    @org.springframework.data.jpa.repository.Modifying(clearAutomatically = true, flushAutomatically = true)
    @org.springframework.data.jpa.repository.Query(value = """
        UPDATE notifications
        SET status = 'FAILED',
            processing_lease_until = NULL,
            next_attempt_at = NULL,
            last_error = :lastError,
            updated_at = (clock_timestamp() AT TIME ZONE 'UTC')
        WHERE id = :id
          AND processing_lease_until = :claimedLeaseUntil
          AND processing_lease_until >= (clock_timestamp() AT TIME ZONE 'UTC')
        """, nativeQuery = true)
    int recordDeliveryTerminalFailure(
        @org.springframework.data.repository.query.Param("id") Integer id,
        @org.springframework.data.repository.query.Param("lastError") String lastError,
        @org.springframework.data.repository.query.Param("claimedLeaseUntil") LocalDateTime claimedLeaseUntil
    );

    @org.springframework.data.jpa.repository.Modifying(clearAutomatically = true, flushAutomatically = true)
    @org.springframework.data.jpa.repository.Query(value = """
        UPDATE notifications
        SET read_at = :readAt,
            updated_at = (clock_timestamp() AT TIME ZONE 'UTC')
        WHERE id = :id
          AND user_id = :userId
          AND read_at IS NULL
        """, nativeQuery = true)
    int markOneAsRead(
        @org.springframework.data.repository.query.Param("id") Integer id,
        @org.springframework.data.repository.query.Param("userId") Integer userId,
        @org.springframework.data.repository.query.Param("readAt") LocalDateTime readAt
    );

    @org.springframework.data.jpa.repository.Modifying(clearAutomatically = true, flushAutomatically = true)
    @org.springframework.data.jpa.repository.Query(value = """
        UPDATE notifications
        SET read_at = :readAt,
            updated_at = (clock_timestamp() AT TIME ZONE 'UTC')
        WHERE user_id = :userId
          AND read_at IS NULL
        """, nativeQuery = true)
    int markAllAsRead(
        @org.springframework.data.repository.query.Param("userId") Integer userId,
        @org.springframework.data.repository.query.Param("readAt") LocalDateTime readAt
    );
}

