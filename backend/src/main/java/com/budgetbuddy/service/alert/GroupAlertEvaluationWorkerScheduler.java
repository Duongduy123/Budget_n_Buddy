package com.budgetbuddy.service.alert;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * Scheduled background runner for GroupAlertEvaluationWorkerService (Slice 4F.2).
 */
@Component
@ConditionalOnProperty(name = "budgetbuddy.alert-worker.scheduler-enabled", havingValue = "true", matchIfMissing = true)
public class GroupAlertEvaluationWorkerScheduler {

    private static final Logger logger = LoggerFactory.getLogger(GroupAlertEvaluationWorkerScheduler.class);

    private final GroupAlertEvaluationWorkerService workerService;

    @Autowired
    public GroupAlertEvaluationWorkerScheduler(GroupAlertEvaluationWorkerService workerService) {
        this.workerService = workerService;
    }

    @Scheduled(fixedDelayString = "${budgetbuddy.alert-worker.poll-interval-ms:1000}")
    public void runWorkerLoop() {
        try {
            int processed = workerService.processNextBatch();
            if (processed > 0) {
                logger.info("Group alert worker processed {} job(s)", processed);
            }
        } catch (Exception e) {
            logger.error("Error in group alert worker scheduler execution: {}", e.getMessage(), e);
        }
    }
}

