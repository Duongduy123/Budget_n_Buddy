package com.budgetbuddy.notification;

import jakarta.persistence.*;
import java.time.LocalDateTime;

/**
 * JPA entity representing the notifications table in PostgreSQL 16 V1 schema.
 *
 * Persistence Columns:
 * - id: INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY
 * - user_id: INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE
 * - alert_state_id: INTEGER NOT NULL REFERENCES budget_alert_states(id) ON DELETE CASCADE
 * - breach_episode: INTEGER NOT NULL (CHECK: breach_episode >= 0)
 * - notification_type: VARCHAR(64) NOT NULL
 * - title: VARCHAR(255) NOT NULL
 * - message: TEXT NOT NULL
 * - channel: VARCHAR(32) NOT NULL DEFAULT 'PUSH'
 * - status: VARCHAR(32) NOT NULL DEFAULT 'PENDING' (CHECK: IN ('PENDING', 'SENT', 'FAILED'))
 * - attempt_count: INTEGER NOT NULL DEFAULT 0 (CHECK: >= 0 AND <= max_attempts)
 * - max_attempts: INTEGER NOT NULL DEFAULT 5 (CHECK: > 0 AND <= 5)
 * - next_attempt_at: TIMESTAMP(6) WITHOUT TIME ZONE NULL
 * - processing_lease_until: TIMESTAMP(6) WITHOUT TIME ZONE NULL
 * - budget_id: INTEGER NULL REFERENCES budgets(id) ON DELETE SET NULL
 * - group_budget_id: INTEGER NULL REFERENCES group_budgets(id) ON DELETE SET NULL
 * - category_id: INTEGER NULL REFERENCES categories(id) ON DELETE SET NULL
 * - source_transaction_id: INTEGER NULL REFERENCES transactions(id) ON DELETE SET NULL
 * - observed_amount: BIGINT NULL
 * - threshold_amount: BIGINT NULL
 * - forecast_amount: BIGINT NULL
 * - provider_message_id: VARCHAR(255) NULL
 * - last_error: TEXT NULL
 * - created_at: TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL (DB trigger authoritative)
 * - updated_at: TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL (DB trigger authoritative)
 * - sent_at: TIMESTAMP(6) WITHOUT TIME ZONE NULL
 * - read_at: TIMESTAMP(6) WITHOUT TIME ZONE NULL
 *
 * Database Constraints:
 * - chk_notifications_breach_episode: breach_episode >= 0
 * - chk_notifications_status: status IN ('PENDING', 'SENT', 'FAILED')
 * - chk_notifications_attempts: attempt_count >= 0 AND max_attempts > 0
 * - chk_notification_max_attempts_cap: max_attempts <= 5
 * - chk_notification_attempt_limit: attempt_count <= max_attempts
 * - uq_notifications_state_episode: UNIQUE (alert_state_id, breach_episode)
 */
@Entity
@Table(
    name = "notifications",
    uniqueConstraints = {
        @UniqueConstraint(
            name = "uq_notifications_state_episode",
            columnNames = {"alert_state_id", "breach_episode"}
        )
    }
)
public class NotificationEntity {

    @Column(name = "payment_id")
    private Integer paymentId;
    @Column(name = "offset_proposal_id")
    private Integer offsetProposalId;
    @Column(name = "financial_event_key")
    private String financialEventKey;
    public Integer getPaymentId() { return paymentId; }
    public Integer getOffsetProposalId() { return offsetProposalId; }
    public String getFinancialEventKey() { return financialEventKey; }

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Integer id;

    @Column(name = "user_id", nullable = false)
    private Integer userId;

    @Column(name = "alert_state_id")
    private Integer alertStateId;

    @Column(name = "breach_episode")
    private Integer breachEpisode;

    @Column(name = "notification_type", length = 64, nullable = false)
    private String notificationType;

    @Column(name = "title", nullable = false)
    private String title;

    @Column(name = "message", nullable = false, columnDefinition = "TEXT")
    private String message;

    @Column(name = "channel", length = 32, nullable = false)
    private String channel = "PUSH";

    @Column(name = "status", length = 32, nullable = false)
    private String status = "PENDING";

    @Column(name = "attempt_count", nullable = false)
    private Integer attemptCount = 0;

    @Column(name = "max_attempts", nullable = false)
    private Integer maxAttempts = 5;

    @Column(name = "next_attempt_at")
    private LocalDateTime nextAttemptAt;

    @Column(name = "processing_lease_until")
    private LocalDateTime processingLeaseUntil;

    @Column(name = "budget_id")
    private Integer budgetId;

    @Column(name = "group_budget_id")
    private Integer groupBudgetId;

    @Column(name = "category_id")
    private Integer categoryId;

    @Column(name = "source_transaction_id")
    private Integer sourceTransactionId;

    @Column(name = "observed_amount")
    private Long observedAmount;

    @Column(name = "threshold_amount")
    private Long thresholdAmount;

    @Column(name = "forecast_amount")
    private Long forecastAmount;

    @Column(name = "provider_message_id")
    private String providerMessageId;

    @Column(name = "last_error", columnDefinition = "TEXT")
    private String lastError;

    @Column(name = "created_at", insertable = false, updatable = false)
    private LocalDateTime createdAt;

    @Column(name = "updated_at", insertable = false, updatable = false)
    private LocalDateTime updatedAt;

    @Column(name = "sent_at")
    private LocalDateTime sentAt;

    @Column(name = "read_at")
    private LocalDateTime readAt;

    public NotificationEntity() {}

    public NotificationEntity(
            Integer userId,
            Integer alertStateId,
            Integer breachEpisode,
            String notificationType,
            String title,
            String message) {
        this.userId = userId;
        this.alertStateId = alertStateId;
        this.breachEpisode = breachEpisode;
        this.notificationType = notificationType;
        this.title = title;
        this.message = message;
        this.channel = "PUSH";
        this.status = "PENDING";
        this.attemptCount = 0;
        this.maxAttempts = 5;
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

    public Integer getAlertStateId() {
        return alertStateId;
    }

    public void setAlertStateId(Integer alertStateId) {
        this.alertStateId = alertStateId;
    }

    public Integer getBreachEpisode() {
        return breachEpisode;
    }

    public void setBreachEpisode(Integer breachEpisode) {
        this.breachEpisode = breachEpisode;
    }

    public String getNotificationType() {
        return notificationType;
    }

    public void setNotificationType(String notificationType) {
        this.notificationType = notificationType;
    }

    public String getTitle() {
        return title;
    }

    public void setTitle(String title) {
        this.title = title;
    }

    public String getMessage() {
        return message;
    }

    public void setMessage(String message) {
        this.message = message;
    }

    public String getChannel() {
        return channel;
    }

    public void setChannel(String channel) {
        this.channel = channel;
    }

    public String getStatus() {
        return status;
    }

    public void setStatus(String status) {
        this.status = status;
    }

    public Integer getAttemptCount() {
        return attemptCount;
    }

    public void setAttemptCount(Integer attemptCount) {
        this.attemptCount = attemptCount;
    }

    public Integer getMaxAttempts() {
        return maxAttempts;
    }

    public void setMaxAttempts(Integer maxAttempts) {
        this.maxAttempts = maxAttempts;
    }

    public LocalDateTime getNextAttemptAt() {
        return nextAttemptAt;
    }

    public void setNextAttemptAt(LocalDateTime nextAttemptAt) {
        this.nextAttemptAt = nextAttemptAt;
    }

    public LocalDateTime getProcessingLeaseUntil() {
        return processingLeaseUntil;
    }

    public void setProcessingLeaseUntil(LocalDateTime processingLeaseUntil) {
        this.processingLeaseUntil = processingLeaseUntil;
    }

    public Integer getBudgetId() {
        return budgetId;
    }

    public void setBudgetId(Integer budgetId) {
        this.budgetId = budgetId;
    }

    public Integer getGroupBudgetId() {
        return groupBudgetId;
    }

    public void setGroupBudgetId(Integer groupBudgetId) {
        this.groupBudgetId = groupBudgetId;
    }

    public Integer getCategoryId() {
        return categoryId;
    }

    public void setCategoryId(Integer categoryId) {
        this.categoryId = categoryId;
    }

    public Integer getSourceTransactionId() {
        return sourceTransactionId;
    }

    public void setSourceTransactionId(Integer sourceTransactionId) {
        this.sourceTransactionId = sourceTransactionId;
    }

    public Long getObservedAmount() {
        return observedAmount;
    }

    public void setObservedAmount(Long observedAmount) {
        this.observedAmount = observedAmount;
    }

    public Long getThresholdAmount() {
        return thresholdAmount;
    }

    public void setThresholdAmount(Long thresholdAmount) {
        this.thresholdAmount = thresholdAmount;
    }

    public Long getForecastAmount() {
        return forecastAmount;
    }

    public void setForecastAmount(Long forecastAmount) {
        this.forecastAmount = forecastAmount;
    }

    public String getProviderMessageId() {
        return providerMessageId;
    }

    public void setProviderMessageId(String providerMessageId) {
        this.providerMessageId = providerMessageId;
    }

    public String getLastError() {
        return lastError;
    }

    public void setLastError(String lastError) {
        this.lastError = lastError;
    }

    public LocalDateTime getCreatedAt() {
        return createdAt;
    }

    public LocalDateTime getUpdatedAt() {
        return updatedAt;
    }

    public LocalDateTime getSentAt() {
        return sentAt;
    }

    public void setSentAt(LocalDateTime sentAt) {
        this.sentAt = sentAt;
    }

    public LocalDateTime getReadAt() {
        return readAt;
    }

    public void setReadAt(LocalDateTime readAt) {
        this.readAt = readAt;
    }
}

