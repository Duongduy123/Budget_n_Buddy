package com.budgetbuddy.push;

import com.budgetbuddy.notification.NotificationEntity;
import com.google.firebase.messaging.*;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Component;

import java.util.HashMap;
import java.util.Map;

/**
 * Production PushSender implementation dispatching push notifications via Firebase Cloud Messaging (FCM).
 */
@Component
public class FcmPushSender implements PushSender {

    private static final Logger logger = LoggerFactory.getLogger(FcmPushSender.class);

    private final FcmClient fcmClient;

    public FcmPushSender(FcmClient fcmClient) {
        this.fcmClient = fcmClient;
    }

    @Override
    public PushDeliveryResult send(PushSubscriptionEntity subscription, NotificationEntity notification) {
        if (subscription == null || subscription.getFcmToken() == null || subscription.getFcmToken().isBlank()) {
            return PushDeliveryResult.expiredRegistration(400, "Device token must not be blank");
        }
        if (notification == null) {
            return PushDeliveryResult.permanentFailure(400, "Notification must not be null");
        }

        String token = subscription.getFcmToken().trim();

        try {
            Message message = buildFcmMessage(token, subscription.getDeviceType(), notification);
            String messageId = fcmClient.send(message);
            logger.debug("Successfully dispatched FCM message for subscription ID {}: {}", subscription.getId(), messageId);
            return PushDeliveryResult.success(messageId != null ? messageId : "fcm-" + notification.getId());
        } catch (FirebaseMessagingException ex) {
            return mapFirebaseMessagingException(ex, token);
        } catch (Exception ex) {
            logger.warn("Unexpected exception during FCM delivery for subscription ID {}: {}", subscription.getId(), ex.getMessage());
            return PushDeliveryResult.transientFailure(500, "FCM delivery error: " + ex.getMessage());
        }
    }

    public Message buildFcmMessage(String token, String deviceType, NotificationEntity notification) {
        // 1. Data payload (all values must be non-null Strings)
        Map<String, String> data = new HashMap<>();
        data.put("id", String.valueOf(notification.getId()));
        data.put("title", notification.getTitle() != null ? notification.getTitle() : "Budget Alert");
        data.put("body", notification.getMessage() != null ? notification.getMessage() : "");
        data.put("notificationType", notification.getNotificationType() != null ? notification.getNotificationType() : "BUDGET_EXCEEDED");
        data.put("channel", notification.getChannel() != null ? notification.getChannel() : "PUSH");
        if (notification.getCreatedAt() != null) {
            data.put("createdAt", notification.getCreatedAt().toString());
        }
        if (notification.getBudgetId() != null) {
            data.put("budgetId", String.valueOf(notification.getBudgetId()));
        }
        if (notification.getGroupBudgetId() != null) {
            data.put("groupBudgetId", String.valueOf(notification.getGroupBudgetId()));
        }
        if (notification.getCategoryId() != null) {
            data.put("categoryId", String.valueOf(notification.getCategoryId()));
        }
        // Payment / settlement targets (device tap routes to the receipt or the offset proposal).
        if (notification.getPaymentId() != null) {
            data.put("paymentId", String.valueOf(notification.getPaymentId()));
        }
        if (notification.getOffsetProposalId() != null) {
            data.put("offsetProposalId", String.valueOf(notification.getOffsetProposalId()));
        }
        if (notification.getObservedAmount() != null) {
            data.put("observedAmount", String.valueOf(notification.getObservedAmount()));
        }
        if (notification.getThresholdAmount() != null) {
            data.put("thresholdAmount", String.valueOf(notification.getThresholdAmount()));
        }
        if (notification.getSourceTransactionId() != null) {
            data.put("sourceTransactionId", String.valueOf(notification.getSourceTransactionId()));
        }

        // 2. Standard system notification tray payload
        Notification fcmNotification = Notification.builder()
                .setTitle(notification.getTitle() != null ? notification.getTitle() : "Budget Alert")
                .setBody(notification.getMessage() != null ? notification.getMessage() : "")
                .build();

        Message.Builder builder = Message.builder()
                .setToken(token)
                .setNotification(fcmNotification)
                .putAllData(data);

        // Platform-specific configurations
        builder.setWebpushConfig(WebpushConfig.builder()
                .setNotification(WebpushNotification.builder()
                        .setIcon("/favicon.png")
                        .build())
                .build());

        builder.setAndroidConfig(AndroidConfig.builder()
                .setPriority(AndroidConfig.Priority.HIGH)
                .build());

        builder.setApnsConfig(ApnsConfig.builder()
                .setAps(Aps.builder()
                        .setContentAvailable(true)
                        .build())
                .build());

        return builder.build();
    }

    public PushDeliveryResult mapFirebaseMessagingException(FirebaseMessagingException ex, String token) {
        MessagingErrorCode messagingErrorCode = ex.getMessagingErrorCode();
        String errorDesc = ex.getMessage();

        logger.warn("FCM dispatch failed (errorCode={}, messagingErrorCode={}): {}",
                ex.getErrorCode(), messagingErrorCode, errorDesc);

        if (messagingErrorCode == null) {
            return PushDeliveryResult.transientFailure(500, "FCM delivery error: " + errorDesc);
        }

        return switch (messagingErrorCode) {
            case UNREGISTERED ->
                // Token is uninstalled, expired, or invalid -> prune subscription from DB
                PushDeliveryResult.expiredRegistration(410, "FCM registration token is unregistered or expired");
            case INVALID_ARGUMENT ->
                // Malformed payload or parameter -> permanent delivery failure, but preserve registration
                PushDeliveryResult.permanentFailure(400, "Invalid FCM registration argument: " + errorDesc);
            case SENDER_ID_MISMATCH ->
                // Sender ID mismatch -> server/project configuration issue, preserve registration
                PushDeliveryResult.permanentFailure(403, "FCM sender ID mismatch: " + errorDesc);
            case THIRD_PARTY_AUTH_ERROR ->
                // APNs / third party auth failure -> configuration failure, preserve registration
                PushDeliveryResult.permanentFailure(401, "FCM third-party authentication error: " + errorDesc);
            case UNAVAILABLE, INTERNAL ->
                // Google service temporary outage or network error -> retry with backoff
                PushDeliveryResult.transientFailure(503, "FCM service temporarily unavailable: " + errorDesc);
            case QUOTA_EXCEEDED ->
                // Rate limited / quota exceeded -> retry with backoff
                PushDeliveryResult.transientFailure(429, "FCM quota exceeded: " + errorDesc);
            default ->
                PushDeliveryResult.transientFailure(500, "FCM delivery failure: " + errorDesc);
        };
    }
}
