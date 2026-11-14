package com.budgetbuddy.service.push;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * Background scheduler periodically polling and dispatching pending push notifications.
 */
@Component
@ConditionalOnProperty(name = "budgetbuddy.push.worker-enabled", havingValue = "true", matchIfMissing = true)
public class PushDeliveryScheduler {

    private static final Logger logger = LoggerFactory.getLogger(PushDeliveryScheduler.class);

    private final PushDeliveryWorkerService workerService;

    public PushDeliveryScheduler(PushDeliveryWorkerService workerService) {
        this.workerService = workerService;
    }

    @Scheduled(fixedDelayString = "${budgetbuddy.push.poll-interval-ms:1000}")
    public void runPushDeliveryBatch() {
        try {
            int delivered = workerService.processNextBatch();
            if (delivered > 0) {
                logger.debug("Push delivery batch completed: delivered {} notifications", delivered);
            }
        } catch (Exception ex) {
            logger.error("Error in scheduled push delivery loop: {}", ex.getMessage(), ex);
        }
    }
}

