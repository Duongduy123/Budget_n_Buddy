package com.budgetbuddy.service.push;

import com.budgetbuddy.entity.NotificationEntity;
import com.budgetbuddy.entity.PushSubscriptionEntity;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.context.annotation.Primary;
import org.springframework.stereotype.Component;

/**
 * Primary PushSender router that delegates to either FcmPushSender or SimulatedPushSender
 * based on configuration (budgetbuddy.push.transport-mode).
 * In production, uses FcmPushSender with Firebase Admin SDK.
 * In test or simulation mode, uses SimulatedPushSender.
 */
@Component
@Primary
public class DefaultPushSender implements PushSender {

    private static final Logger logger = LoggerFactory.getLogger(DefaultPushSender.class);

    private final WebPushProperties properties;
    private final FcmPushSender fcmSender;
    private final SimulatedPushSender simulatedSender;
    private PushSender delegate; // Explicit test override

    public DefaultPushSender(
            WebPushProperties properties,
            FcmPushSender fcmSender,
            SimulatedPushSender simulatedSender
    ) {
        this.properties = properties;
        this.fcmSender = fcmSender;
        this.simulatedSender = simulatedSender;
    }

    public void setDelegate(PushSender delegate) {
        this.delegate = delegate;
    }

    @Override
    public PushDeliveryResult send(PushSubscriptionEntity subscription, NotificationEntity notification) {
        if (delegate != null) {
            return delegate.send(subscription, notification);
        }

        if (properties != null && properties.isSimulationMode()) {
            logger.debug("[DefaultPushSender] Routing to SimulatedPushSender (transport-mode=simulated)");
            return simulatedSender.send(subscription, notification);
        }

        logger.debug("[DefaultPushSender] Routing to FcmPushSender (transport-mode=real)");
        return fcmSender.send(subscription, notification);
    }
}
