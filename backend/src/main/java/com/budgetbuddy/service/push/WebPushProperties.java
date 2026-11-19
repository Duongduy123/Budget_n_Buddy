package com.budgetbuddy.service.push;

import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.stereotype.Component;

@Component
@ConfigurationProperties(prefix = "budgetbuddy.push")
public class WebPushProperties {

    private boolean enabled = true;
    private boolean workerEnabled = true;
    private long pollIntervalMs = 1000L;
    private int batchSize = 10;
    private int leaseDurationSeconds = 30;
    private int maxAttempts = 5;
    private long backoffInitialDelaySeconds = 2L;
    private double backoffMultiplier = 2.0;
    private long backoffMaxDelaySeconds = 60L;

    // VAPID credentials (never hardcoded, injected from environment/config)
    private String vapidPublicKey;
    private String vapidPrivateKey;
    private String vapidSubject = "mailto:admin@budgetbuddy.vn";

    // Transport configuration
    private String transportMode = "simulated"; // "real" or "simulated"
    private boolean allowLocalEndpoints = false; // SSRF safety: reject internal/loopback IPs by default
    private int connectTimeoutSeconds = 10;
    private int requestTimeoutSeconds = 15;

    // FCM configuration
    private String fcmCredentialsPath;
    private String fcmCredentialsJson;
    private String fcmProjectId;

    public WebPushProperties() {
    }

    public String getFcmCredentialsPath() {
        return fcmCredentialsPath;
    }

    public void setFcmCredentialsPath(String fcmCredentialsPath) {
        this.fcmCredentialsPath = fcmCredentialsPath;
    }

    public String getFcmCredentialsJson() {
        return fcmCredentialsJson;
    }

    public void setFcmCredentialsJson(String fcmCredentialsJson) {
        this.fcmCredentialsJson = fcmCredentialsJson;
    }

    public String getFcmProjectId() {
        return fcmProjectId;
    }

    public void setFcmProjectId(String fcmProjectId) {
        this.fcmProjectId = fcmProjectId;
    }

    public String getTransportMode() {
        return transportMode;
    }

    public void setTransportMode(String transportMode) {
        this.transportMode = transportMode;
    }

    public boolean isSimulationMode() {
        return "simulated".equalsIgnoreCase(transportMode);
    }

    public boolean isAllowLocalEndpoints() {
        return allowLocalEndpoints;
    }

    public void setAllowLocalEndpoints(boolean allowLocalEndpoints) {
        this.allowLocalEndpoints = allowLocalEndpoints;
    }

    public int getConnectTimeoutSeconds() {
        return connectTimeoutSeconds;
    }

    public void setConnectTimeoutSeconds(int connectTimeoutSeconds) {
        this.connectTimeoutSeconds = connectTimeoutSeconds;
    }

    public int getRequestTimeoutSeconds() {
        return requestTimeoutSeconds;
    }

    public void setRequestTimeoutSeconds(int requestTimeoutSeconds) {
        this.requestTimeoutSeconds = requestTimeoutSeconds;
    }

    public boolean isEnabled() {
        return enabled;
    }

    public void setEnabled(boolean enabled) {
        this.enabled = enabled;
    }

    public boolean isWorkerEnabled() {
        return workerEnabled;
    }

    public void setWorkerEnabled(boolean workerEnabled) {
        this.workerEnabled = workerEnabled;
    }

    public long getPollIntervalMs() {
        return pollIntervalMs;
    }

    public void setPollIntervalMs(long pollIntervalMs) {
        this.pollIntervalMs = pollIntervalMs;
    }

    public int getBatchSize() {
        return batchSize;
    }

    public void setBatchSize(int batchSize) {
        this.batchSize = batchSize;
    }

    public int getLeaseDurationSeconds() {
        return leaseDurationSeconds;
    }

    public void setLeaseDurationSeconds(int leaseDurationSeconds) {
        this.leaseDurationSeconds = leaseDurationSeconds;
    }

    public int getMaxAttempts() {
        return maxAttempts;
    }

    public void setMaxAttempts(int maxAttempts) {
        this.maxAttempts = maxAttempts;
    }

    public long getBackoffInitialDelaySeconds() {
        return backoffInitialDelaySeconds;
    }

    public void setBackoffInitialDelaySeconds(long backoffInitialDelaySeconds) {
        this.backoffInitialDelaySeconds = backoffInitialDelaySeconds;
    }

    public double getBackoffMultiplier() {
        return backoffMultiplier;
    }

    public void setBackoffMultiplier(double backoffMultiplier) {
        this.backoffMultiplier = backoffMultiplier;
    }

    public long getBackoffMaxDelaySeconds() {
        return backoffMaxDelaySeconds;
    }

    public void setBackoffMaxDelaySeconds(long backoffMaxDelaySeconds) {
        this.backoffMaxDelaySeconds = backoffMaxDelaySeconds;
    }

    public String getVapidPublicKey() {
        return vapidPublicKey;
    }

    public void setVapidPublicKey(String vapidPublicKey) {
        this.vapidPublicKey = vapidPublicKey;
    }

    public String getVapidPrivateKey() {
        return vapidPrivateKey;
    }

    public void setVapidPrivateKey(String vapidPrivateKey) {
        this.vapidPrivateKey = vapidPrivateKey;
    }

    public String getVapidSubject() {
        return vapidSubject;
    }

    public void setVapidSubject(String vapidSubject) {
        this.vapidSubject = vapidSubject;
    }
}
