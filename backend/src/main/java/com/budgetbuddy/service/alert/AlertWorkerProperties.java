package com.budgetbuddy.service.alert;

import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.stereotype.Component;

/**
 * Configuration properties for the background durable alert evaluation worker.
 */
@Component
@ConfigurationProperties(prefix = "budgetbuddy.alert-worker")
public class AlertWorkerProperties {

    /**
     * Master switch to enable/disable background alert evaluation processing.
     */
    private boolean enabled = true;

    /**
     * Whether the background @Scheduled runner is active.
     */
    private boolean schedulerEnabled = true;

    /**
     * Polling interval in milliseconds between batch evaluation cycles.
     */
    private long pollIntervalMs = 1000;

    /**
     * Maximum number of jobs claimed and processed in a single batch.
     */
    private int batchSize = 10;

    /**
     * Duration of the claim lease in seconds.
     */
    private int leaseDurationSeconds = 30;

    /**
     * Maximum evaluation attempts before a job transitions to terminal FAILED.
     */
    private int maxAttempts = 3;

    /**
     * Initial retry backoff delay in seconds.
     */
    private long backoffInitialDelaySeconds = 2;

    /**
     * Multiplier applied for exponential backoff calculations.
     */
    private double backoffMultiplier = 2.0;

    /**
     * Maximum retry backoff delay cap in seconds.
     */
    private long backoffMaxDelaySeconds = 60;

    public boolean isEnabled() {
        return enabled;
    }

    public void setEnabled(boolean enabled) {
        this.enabled = enabled;
    }

    public boolean isSchedulerEnabled() {
        return schedulerEnabled;
    }

    public void setSchedulerEnabled(boolean schedulerEnabled) {
        this.schedulerEnabled = schedulerEnabled;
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
}

