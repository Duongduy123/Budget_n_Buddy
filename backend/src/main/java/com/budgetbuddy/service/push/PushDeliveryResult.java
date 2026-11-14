package com.budgetbuddy.service.push;

public class PushDeliveryResult {

    private final boolean success;
    private final boolean permanentFailure; // Non-retryable failure for this notification delivery
    private final boolean shouldPruneRegistration; // Registration is confirmed dead/unregistered and must be deleted from DB
    private final int statusCode;
    private final String providerMessageId;
    private final String errorMessage;

    private PushDeliveryResult(boolean success, boolean permanentFailure, boolean shouldPruneRegistration, int statusCode, String providerMessageId, String errorMessage) {
        this.success = success;
        this.permanentFailure = permanentFailure;
        this.shouldPruneRegistration = shouldPruneRegistration;
        this.statusCode = statusCode;
        this.providerMessageId = providerMessageId;
        this.errorMessage = errorMessage;
    }

    public static PushDeliveryResult success(String providerMessageId) {
        return new PushDeliveryResult(true, false, false, 201, providerMessageId, null);
    }

    /**
     * Permanent delivery failure where the device registration is confirmed unregistered/dead and MUST be pruned.
     */
    public static PushDeliveryResult expiredRegistration(int statusCode, String errorMessage) {
        return new PushDeliveryResult(false, true, true, statusCode, null, errorMessage);
    }

    /**
     * Permanent delivery failure where the device registration is valid (or invalidity is not established),
     * so it MUST NOT be pruned (e.g. malformed payload, project sender ID mismatch, third-party auth error).
     */
    public static PushDeliveryResult permanentFailure(int statusCode, String errorMessage) {
        return new PushDeliveryResult(false, true, false, statusCode, null, errorMessage);
    }

    public static PushDeliveryResult permanentFailure(int statusCode, String errorMessage, boolean shouldPruneRegistration) {
        return new PushDeliveryResult(false, true, shouldPruneRegistration, statusCode, null, errorMessage);
    }

    /**
     * Transient delivery failure (retryable with backoff). Device registration MUST NOT be pruned.
     */
    public static PushDeliveryResult transientFailure(int statusCode, String errorMessage) {
        return new PushDeliveryResult(false, false, false, statusCode, null, errorMessage);
    }

    public boolean isSuccess() {
        return success;
    }

    public boolean isPermanentFailure() {
        return permanentFailure;
    }

    public boolean shouldPruneRegistration() {
        return shouldPruneRegistration;
    }

    public int getStatusCode() {
        return statusCode;
    }

    public String getProviderMessageId() {
        return providerMessageId;
    }

    public String getErrorMessage() {
        return errorMessage;
    }
}

