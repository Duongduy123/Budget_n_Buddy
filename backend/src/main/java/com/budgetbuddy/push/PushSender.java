package com.budgetbuddy.push;

import com.budgetbuddy.notification.NotificationEntity;

/**
 * Transport contract for delivering push notifications to external Web Push providers.
 */
public interface PushSender {

    /**
     * Sends a push notification to the given subscription endpoint.
     */
    PushDeliveryResult send(PushSubscriptionEntity subscription, NotificationEntity notification);
}

