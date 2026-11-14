package com.budgetbuddy.service.push;

import com.budgetbuddy.entity.NotificationEntity;
import com.budgetbuddy.entity.PushSubscriptionEntity;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Component;

import java.util.UUID;

/**
 * Deterministic simulated PushSender implementation for testing and development.
 * Does not make external network requests.
 * Uses endpoint substring markers to simulate push service responses.
 */
@Component
public class SimulatedPushSender implements PushSender {

    private static final Logger logger = LoggerFactory.getLogger(SimulatedPushSender.class);

    @Override
    public PushDeliveryResult send(PushSubscriptionEntity subscription, NotificationEntity notification) {
        if (subscription == null || subscription.getEndpoint() == null || subscription.getEndpoint().isBlank()) {
            return PushDeliveryResult.expiredRegistration(400, "Invalid subscription endpoint: blank");
        }

        String endpoint = subscription.getEndpoint();

        if (endpoint.contains("expired-410") || endpoint.contains("gone")) {
            return PushDeliveryResult.expiredRegistration(410, "Subscription has expired or been unsubscribed");
        }
        if (endpoint.contains("invalid-404") || endpoint.contains("not-found")) {
            return PushDeliveryResult.expiredRegistration(404, "Subscription endpoint not found on push provider");
        }
        if (endpoint.contains("invalid-argument-400")) {
            return PushDeliveryResult.permanentFailure(400, "Invalid payload or message argument");
        }
        if (endpoint.contains("sender-id-mismatch-403")) {
            return PushDeliveryResult.permanentFailure(403, "Sender ID mismatch (server configuration mismatch)");
        }
        if (endpoint.contains("third-party-auth-401")) {
            return PushDeliveryResult.permanentFailure(401, "Third-party authentication error");
        }
        if (endpoint.contains("transient-503") || endpoint.contains("service-unavailable")) {
            return PushDeliveryResult.transientFailure(503, "Push service temporarily unavailable");
        }
        if (endpoint.contains("quota-exceeded-429")) {
            return PushDeliveryResult.transientFailure(429, "Push quota exceeded");
        }
        if (endpoint.contains("timeout")) {
            return PushDeliveryResult.transientFailure(504, "Simulated request timeout");
        }

        logger.info("[SIMULATION] Delivering simulated push to subscription ID {} for notification {}",
                subscription.getId(), notification.getId());

        String messageId = "wp-sim-" + UUID.randomUUID();
        return PushDeliveryResult.success(messageId);
    }
}
