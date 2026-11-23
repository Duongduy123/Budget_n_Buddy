package com.budgetbuddy.entity;

import jakarta.persistence.*;
import java.time.LocalDateTime;

/**
 * JPA entity representing the push_subscriptions table evolved in Flyway V2 for FCM.
 *
 * Persistence Columns:
 * - id: INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY
 * - user_id: INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE
 * - fcm_token: TEXT NOT NULL (UNIQUE)
 * - device_type: VARCHAR(32) NOT NULL DEFAULT 'WEB' (CHECK in 'WEB', 'ANDROID', 'IOS')
 * - user_agent: VARCHAR(512) NULL
 * - last_success_at: TIMESTAMP(6) WITHOUT TIME ZONE NULL
 * - created_at: TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL (DB trigger authoritative)
 * - updated_at: TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL (DB trigger authoritative)
 *
 * Security Requirements:
 * - Treat fcm_token as sensitive device credential.
 * - Do not expose full token in toString() or application logs.
 */
@Entity
@Table(
    name = "push_subscriptions",
    uniqueConstraints = {
        @UniqueConstraint(
            name = "uq_push_subscriptions_fcm_token",
            columnNames = {"fcm_token"}
        )
    }
)
public class PushSubscriptionEntity {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Integer id;

    @Column(name = "user_id", nullable = false)
    private Integer userId;

    @Column(name = "fcm_token", nullable = false, columnDefinition = "TEXT")
    private String fcmToken;

    @Column(name = "device_type", nullable = false, length = 32)
    private String deviceType = "WEB";

    @Column(name = "user_agent", length = 512)
    private String userAgent;

    @Column(name = "last_success_at")
    private LocalDateTime lastSuccessAt;

    @Column(name = "created_at", insertable = false, updatable = false)
    private LocalDateTime createdAt;

    @Column(name = "updated_at", insertable = false, updatable = false)
    private LocalDateTime updatedAt;

    public PushSubscriptionEntity() {}

    public PushSubscriptionEntity(Integer userId, String fcmToken, String deviceType, String userAgent) {
        this.userId = userId;
        this.fcmToken = fcmToken;
        this.deviceType = (deviceType != null && !deviceType.isBlank()) ? deviceType.trim().toUpperCase() : "WEB";
        this.userAgent = userAgent;
    }

    public PushSubscriptionEntity(Integer userId, String fcmToken, String userAgent) {
        this(userId, fcmToken, "WEB", userAgent);
    }

    public Integer getId() {
        return id;
    }

    public void setId(Integer id) {
        this.id = id;
    }

    public Integer getUserId() {
        return userId;
    }

    public void setUserId(Integer userId) {
        this.userId = userId;
    }

    public String getFcmToken() {
        return fcmToken;
    }

    public void setFcmToken(String fcmToken) {
        this.fcmToken = fcmToken;
    }

    // Compatibility alias for worker & legacy callers
    public String getEndpoint() {
        return fcmToken;
    }

    public void setEndpoint(String endpoint) {
        this.fcmToken = endpoint;
    }

    public String getDeviceType() {
        return deviceType;
    }

    public void setDeviceType(String deviceType) {
        this.deviceType = (deviceType != null && !deviceType.isBlank()) ? deviceType.trim().toUpperCase() : "WEB";
    }

    public String getUserAgent() {
        return userAgent;
    }

    public void setUserAgent(String userAgent) {
        this.userAgent = userAgent;
    }

    public LocalDateTime getLastSuccessAt() {
        return lastSuccessAt;
    }

    public void setLastSuccessAt(LocalDateTime lastSuccessAt) {
        this.lastSuccessAt = lastSuccessAt;
    }

    public LocalDateTime getCreatedAt() {
        return createdAt;
    }

    public LocalDateTime getUpdatedAt() {
        return updatedAt;
    }

    @Override
    public String toString() {
        return "PushSubscriptionEntity{" +
                "id=" + id +
                ", userId=" + userId +
                ", deviceType='" + deviceType + '\'' +
                ", fcmToken=[REDACTED]" +
                ", userAgent='" + userAgent + '\'' +
                ", lastSuccessAt=" + lastSuccessAt +
                ", createdAt=" + createdAt +
                ", updatedAt=" + updatedAt +
                '}';
    }
}
