package com.budgetbuddy.entity;

import jakarta.persistence.*;
import java.time.LocalDateTime;

/**
 * JPA entity representing the group_alert_evaluation_jobs table in PostgreSQL 16 V3 schema (Slice 4F.2).
 *
 * Persistence Columns:
 * - id: INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY
 * - group_budget_id: INTEGER NOT NULL REFERENCES group_budgets(id) ON DELETE CASCADE
 * - requested_version: INTEGER NOT NULL DEFAULT 1 (CHECK: >= 1)
 * - processed_version: INTEGER NOT NULL DEFAULT 0 (CHECK: >= 0 AND <= requested_version)
 * - status: VARCHAR(32) NOT NULL DEFAULT 'PENDING'
 * - attempt_count: INTEGER NOT NULL DEFAULT 0 (CHECK: >= 0)
 * - available_at: TIMESTAMP(6) WITHOUT TIME ZONE NULL
 * - locked_until: TIMESTAMP(6) WITHOUT TIME ZONE NULL
 * - last_error: TEXT NULL
 * - created_at: TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL (DB trigger authoritative)
 * - updated_at: TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL (DB trigger authoritative)
 *
 * Database Constraints:
 * - chk_gaej_requested_version: requested_version >= 1
 * - chk_gaej_processed_version: processed_version >= 0 AND processed_version <= requested_version
 * - chk_gaej_attempt_count: attempt_count >= 0
 * - uq_group_alert_jobs_group: UNIQUE (group_budget_id)
 */
@Entity
@Table(
    name = "group_alert_evaluation_jobs",
    uniqueConstraints = {
        @UniqueConstraint(
            name = "uq_group_alert_jobs_group",
            columnNames = {"group_budget_id"}
        )
    }
)
public class GroupAlertEvaluationJobEntity {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Integer id;

    @Column(name = "group_budget_id", nullable = false)
    private Integer groupBudgetId;

    @Column(name = "requested_version", nullable = false)
    private Integer requestedVersion = 1;

    @Column(name = "processed_version", nullable = false)
    private Integer processedVersion = 0;

    @Column(name = "status", length = 32, nullable = false)
    private String status = "PENDING";

    @Column(name = "attempt_count", nullable = false)
    private Integer attemptCount = 0;

    @Column(name = "available_at")
    private LocalDateTime availableAt;

    @Column(name = "locked_until")
    private LocalDateTime lockedUntil;

    @Column(name = "last_error", columnDefinition = "TEXT")
    private String lastError;

    @Column(name = "created_at", insertable = false, updatable = false)
    private LocalDateTime createdAt;

    @Column(name = "updated_at", insertable = false, updatable = false)
    private LocalDateTime updatedAt;

    public GroupAlertEvaluationJobEntity() {}

    public GroupAlertEvaluationJobEntity(Integer groupBudgetId) {
        this.groupBudgetId = groupBudgetId;
        this.requestedVersion = 1;
        this.processedVersion = 0;
        this.status = "PENDING";
        this.attemptCount = 0;
    }

    public Integer getId() {
        return id;
    }

    public void setId(Integer id) {
        this.id = id;
    }

    public Integer getGroupBudgetId() {
        return groupBudgetId;
    }

    public void setGroupBudgetId(Integer groupBudgetId) {
        this.groupBudgetId = groupBudgetId;
    }

    public Integer getRequestedVersion() {
        return requestedVersion;
    }

    public void setRequestedVersion(Integer requestedVersion) {
        this.requestedVersion = requestedVersion;
    }

    public Integer getProcessedVersion() {
        return processedVersion;
    }

    public void setProcessedVersion(Integer processedVersion) {
        this.processedVersion = processedVersion;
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

    public LocalDateTime getAvailableAt() {
        return availableAt;
    }

    public void setAvailableAt(LocalDateTime availableAt) {
        this.availableAt = availableAt;
    }

    public LocalDateTime getLockedUntil() {
        return lockedUntil;
    }

    public void setLockedUntil(LocalDateTime lockedUntil) {
        this.lockedUntil = lockedUntil;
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
}

