package com.budgetbuddy.push;

import com.budgetbuddy.notification.NotificationEntity;
import com.budgetbuddy.notification.NotificationRepository;
import com.budgetbuddy.alert.TransactionRunner;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;

import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Objects;

@Service
public class PushDeliveryWorkerService {

    private static final Logger logger = LoggerFactory.getLogger(PushDeliveryWorkerService.class);

    private final NotificationRepository notificationRepository;
    private final PushSubscriptionRepository pushSubscriptionRepository;
    private final PushSender pushSender;
    private final WebPushProperties properties;
    private final TransactionRunner transactionRunner;

    public PushDeliveryWorkerService(
            NotificationRepository notificationRepository,
            PushSubscriptionRepository pushSubscriptionRepository,
            PushSender pushSender,
            WebPushProperties properties
    ) {
        this(notificationRepository, pushSubscriptionRepository, pushSender, properties, TransactionRunner.NOOP);
    }

    @Autowired
    public PushDeliveryWorkerService(
            NotificationRepository notificationRepository,
            PushSubscriptionRepository pushSubscriptionRepository,
            PushSender pushSender,
            WebPushProperties properties,
            TransactionRunner transactionRunner
    ) {
        this.notificationRepository = Objects.requireNonNull(notificationRepository, "notificationRepository cannot be null");
        this.pushSubscriptionRepository = Objects.requireNonNull(pushSubscriptionRepository, "pushSubscriptionRepository cannot be null");
        this.pushSender = Objects.requireNonNull(pushSender, "pushSender cannot be null");
        this.properties = Objects.requireNonNull(properties, "properties cannot be null");
        this.transactionRunner = transactionRunner != null ? transactionRunner : TransactionRunner.NOOP;
    }

    public WebPushProperties getProperties() {
        return properties;
    }

    public PushSender getPushSender() {
        return pushSender;
    }

    /**
     * Polls and processes one batch of eligible pending notifications.
     *
     * @return count of successfully delivered/processed notifications.
     */
    public int processNextBatch() {
        if (!properties.isEnabled() || !properties.isWorkerEnabled()) {
            return 0;
        }

        List<ClaimedNotification> claimedBatch = claimEligibleNotifications(
                properties.getBatchSize(),
                properties.getLeaseDurationSeconds()
        );

        if (claimedBatch.isEmpty()) {
            return 0;
        }

        int successCount = 0;
        for (ClaimedNotification claimed : claimedBatch) {
            boolean success = processSingleNotification(claimed);
            if (success) {
                successCount++;
            }
        }

        return successCount;
    }

    /**
     * Atomically claims a batch of pending notifications using FOR UPDATE SKIP LOCKED
     * and sets processing_lease_until.
     */
    public List<ClaimedNotification> claimEligibleNotifications(int limit, int leaseSeconds) {
        if (limit <= 0) {
            return Collections.emptyList();
        }

        return transactionRunner.runInTransaction(() -> {
            List<Integer> candidateIds = notificationRepository.findEligibleNotificationIdsForDelivery(limit);
            if (candidateIds.isEmpty()) {
                return Collections.emptyList();
            }

            List<ClaimedNotification> claimed = new ArrayList<>(candidateIds.size());
            for (Integer id : candidateIds) {
                notificationRepository.claimNotificationForDelivery(id, leaseSeconds);
                NotificationEntity refreshed = notificationRepository.findById(id).orElseThrow();
                claimed.add(new ClaimedNotification(
                        refreshed.getId(),
                        refreshed.getUserId(),
                        refreshed.getAttemptCount(),
                        refreshed.getProcessingLeaseUntil()
                ));
            }

            notificationRepository.flush();
            return claimed;
        });
    }

    /**
     * Processes push delivery for a single claimed notification.
     * Idempotent, lease-fenced, prunes expired subscriptions, and tracks backoff retry or terminal failure.
     */
    public boolean processSingleNotification(ClaimedNotification claimed) {
        Objects.requireNonNull(claimed, "claimed cannot be null");

        try {
            return transactionRunner.runInTransaction(() -> {
                requireActiveLease(claimed);
                NotificationEntity notification = notificationRepository.findById(claimed.id())
                        .orElseThrow(() -> new IllegalStateException("Claimed notification not found: " + claimed.id()));

                List<PushSubscriptionEntity> subscriptions = pushSubscriptionRepository.findByUserId(claimed.userId());

                // Case 1: User has 0 push subscriptions registered
                if (subscriptions.isEmpty()) {
                    logger.info("Notification {} has no registered push subscriptions. Marking delivery as FAILED (NO_ACTIVE_SUBSCRIPTIONS).", claimed.id());
                    int updated = notificationRepository.recordDeliveryTerminalFailure(
                            claimed.id(),
                            "NO_ACTIVE_SUBSCRIPTIONS",
                            claimed.processingLeaseUntil()
                    );
                    requireAcknowledgement(updated);
                    return true;
                }

                // Case 2: Deliver to all registered subscriptions
                int successCount = 0;
                int permanentFailCount = 0;
                int prunedCount = 0;
                String firstMessageId = null;
                String lastError = null;

                for (PushSubscriptionEntity sub : subscriptions) {
                    requireActiveLease(claimed);
                    try {
                        PushDeliveryResult result = pushSender.send(sub, notification);
                        if (result.isSuccess()) {
                            successCount++;
                            if (firstMessageId == null) {
                                firstMessageId = result.getProviderMessageId();
                            }
                            sub.setLastSuccessAt(LocalDateTime.now(ZoneOffset.UTC));
                            pushSubscriptionRepository.save(sub);
                        } else {
                            if (result.isPermanentFailure()) {
                                permanentFailCount++;
                            }
                            lastError = result.getErrorMessage();

                            if (result.shouldPruneRegistration()) {
                                prunedCount++;
                                logger.info("Pruning expired/unregistered push subscription ID {}", sub.getId());
                                pushSubscriptionRepository.delete(sub);
                            } else {
                                logger.debug("Preserving push subscription ID {} despite failure (permanent={}, status={})",
                                        sub.getId(), result.isPermanentFailure(), result.getStatusCode());
                            }
                        }
                    } catch (Exception ex) {
                        logger.warn("Exception sending push to subscription ID {}: {}", sub.getId(), ex.getMessage());
                        lastError = ex.getMessage();
                    }
                }

                // Delivery evaluation:
                if (successCount > 0) {
                    // At least one device successfully accepted the push payload
                    int updated = notificationRepository.recordDeliverySuccess(
                            claimed.id(),
                            firstMessageId != null ? firstMessageId : "multicast-delivery",
                            claimed.processingLeaseUntil()
                    );
                    requireAcknowledgement(updated);
                    return true;
                } else if (subscriptions.size() == prunedCount) {
                    // All previously registered endpoints were dead/unregistered and have now been pruned
                    logger.info("All subscriptions for user {} were expired/unregistered (404/410) and pruned. Marking notification {} delivery as FAILED (ALL_SUBSCRIPTIONS_EXPIRED).",
                            claimed.userId(), claimed.id());
                    int updated = notificationRepository.recordDeliveryTerminalFailure(
                            claimed.id(),
                            "ALL_SUBSCRIPTIONS_EXPIRED",
                            claimed.processingLeaseUntil()
                    );
                    requireAcknowledgement(updated);
                    return true;
                } else if (subscriptions.size() == permanentFailCount) {
                    // All endpoints experienced non-retryable errors (e.g. invalid payload or project mismatch),
                    // but valid subscriptions are preserved. Mark delivery FAILED without endless retry loops.
                    logger.info("All subscriptions for user {} encountered non-retryable delivery failures. Marking notification {} as FAILED.",
                            claimed.userId(), claimed.id());
                    String err = lastError != null ? lastError : "Non-retryable delivery failure on all endpoints";
                    int updated = notificationRepository.recordDeliveryTerminalFailure(
                            claimed.id(),
                            err,
                            claimed.processingLeaseUntil()
                    );
                    requireAcknowledgement(updated);
                    return true;
                } else {
                    // All remaining active subscriptions failed with transient error: schedule retry with backoff
                    long backoff = computeBackoffSeconds(claimed.attemptCount());
                    String err = lastError != null ? lastError : "Transient delivery failure on all endpoints";
                    int updated = notificationRepository.recordDeliveryFailure(
                            claimed.id(),
                            properties.getMaxAttempts(),
                            backoff,
                            err,
                            claimed.processingLeaseUntil()
                    );
                    requireAcknowledgement(updated);
                    return false;
                }
            });
        } catch (LeaseLostException ex) {
            logger.info("Push delivery lease lost for notification {}. Database changes rolled back.", claimed.id());
            return false;
        } catch (Exception ex) {
            logger.error("Unexpected error processing push delivery for notification {}: {}", claimed.id(), ex.getMessage(), ex);
            return false;
        }
    }

    private void requireActiveLease(ClaimedNotification claimed) {
        if (!notificationRepository.hasActiveDeliveryLease(claimed.id(), claimed.userId(), claimed.processingLeaseUntil())) {
            throw new LeaseLostException();
        }
    }

    private void requireAcknowledgement(int updated) {
        if (updated != 1) throw new LeaseLostException();
    }

    private static final class LeaseLostException extends RuntimeException {}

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

