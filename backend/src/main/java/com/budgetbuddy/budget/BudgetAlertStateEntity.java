package com.budgetbuddy.budget;

import jakarta.persistence.*;
import java.time.LocalDateTime;

/**
 * JPA entity representing the budget_alert_states table in PostgreSQL 16 V1 schema.
 *
 * Persistence Columns:
 * - id: INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY
 * - user_id: INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE
 * - scope_type: VARCHAR(32) NOT NULL (CHECK: 'BUDGET', 'CATEGORY', 'GROUP')
 * - scope_key: VARCHAR(128) NOT NULL
 * - budget_id: INTEGER NULL REFERENCES budgets(id) ON DELETE CASCADE
 * - group_budget_id: INTEGER NULL REFERENCES group_budgets(id) ON DELETE CASCADE
 * - category_id: INTEGER NULL REFERENCES categories(id) ON DELETE CASCADE
 * - alert_type: VARCHAR(64) NOT NULL DEFAULT 'FORECAST_OVERRUN'
 * - is_breached: BOOLEAN NOT NULL DEFAULT FALSE
 * - breach_episode: INTEGER NOT NULL DEFAULT 0 (CHECK: >= 0)
 * - breached_since: TIMESTAMP(6) WITHOUT TIME ZONE NULL
 * - recovered_at: TIMESTAMP(6) WITHOUT TIME ZONE NULL
 * - last_evaluated_at: TIMESTAMP(6) WITHOUT TIME ZONE NULL
 * - created_at: TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL (DB trigger authoritative)
 * - updated_at: TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL (DB trigger authoritative)
 *
 * Database Constraints:
 * - chk_alert_scope_type: scope_type IN ('BUDGET', 'CATEGORY', 'GROUP')
 * - chk_alert_breach_episode: breach_episode >= 0
 * - chk_alert_scope_fk_shape:
 *     BUDGET: budget_id IS NOT NULL, category_id IS NULL, group_budget_id IS NULL
 *     CATEGORY: budget_id IS NOT NULL, category_id IS NOT NULL, group_budget_id IS NULL
 *     GROUP: budget_id IS NULL, category_id IS NULL, group_budget_id IS NOT NULL
 * - uq_alert_states_user_scope_type: UNIQUE (user_id, scope_key, alert_type)
 */
@Entity
@Table(
    name = "budget_alert_states",
    uniqueConstraints = {
        @UniqueConstraint(
            name = "uq_alert_states_user_scope_type",
            columnNames = {"user_id", "scope_key", "alert_type"}
        )
    }
)
public class BudgetAlertStateEntity {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Integer id;

    @Column(name = "user_id", nullable = false)
    private Integer userId;

    @Column(name = "scope_type", length = 32, nullable = false)
    private String scopeType;

    @Column(name = "scope_key", length = 128, nullable = false)
    private String scopeKey;

    @Column(name = "budget_id")
    private Integer budgetId;

    @Column(name = "group_budget_id")
    private Integer groupBudgetId;

    @Column(name = "category_id")
    private Integer categoryId;

    @Column(name = "alert_type", length = 64, nullable = false)
    private String alertType = "FORECAST_OVERRUN";

    @Column(name = "is_breached", nullable = false)
    private Boolean isBreached = false;

    @Column(name = "breach_episode", nullable = false)
    private Integer breachEpisode = 0;

    @Column(name = "breached_since")
    private LocalDateTime breachedSince;

    @Column(name = "recovered_at")
    private LocalDateTime recoveredAt;

    @Column(name = "last_evaluated_at")
    private LocalDateTime lastEvaluatedAt;

    @Column(name = "created_at", insertable = false, updatable = false)
    private LocalDateTime createdAt;

    @Column(name = "updated_at", insertable = false, updatable = false)
    private LocalDateTime updatedAt;

    public BudgetAlertStateEntity() {}

    public BudgetAlertStateEntity(
            Integer userId,
            String scopeType,
            String scopeKey,
            Integer budgetId,
            Integer groupBudgetId,
            Integer categoryId,
            String alertType) {
        this.userId = userId;
        this.scopeType = scopeType;
        this.scopeKey = scopeKey;
        this.budgetId = budgetId;
        this.groupBudgetId = groupBudgetId;
        this.categoryId = categoryId;
        this.alertType = alertType != null ? alertType : "FORECAST_OVERRUN";
        this.isBreached = false;
        this.breachEpisode = 0;
    }

    public Integer getId() {
        return id;
    }

    public Integer getUserId() {
        return userId;
    }

    public void setUserId(Integer userId) {
        this.userId = userId;
    }

    public String getScopeType() {
        return scopeType;
    }

    public void setScopeType(String scopeType) {
        this.scopeType = scopeType;
    }

    public String getScopeKey() {
        return scopeKey;
    }

    public void setScopeKey(String scopeKey) {
        this.scopeKey = scopeKey;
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

    public String getAlertType() {
        return alertType;
    }

    public void setAlertType(String alertType) {
        this.alertType = alertType;
    }

    public Boolean getIsBreached() {
        return isBreached;
    }

    public void setIsBreached(Boolean breached) {
        isBreached = breached;
    }

    public Integer getBreachEpisode() {
        return breachEpisode;
    }

    public void setBreachEpisode(Integer breachEpisode) {
        this.breachEpisode = breachEpisode;
    }

    public LocalDateTime getBreachedSince() {
        return breachedSince;
    }

    public void setBreachedSince(LocalDateTime breachedSince) {
        this.breachedSince = breachedSince;
    }

    public LocalDateTime getRecoveredAt() {
        return recoveredAt;
    }

    public void setRecoveredAt(LocalDateTime recoveredAt) {
        this.recoveredAt = recoveredAt;
    }

    public LocalDateTime getLastEvaluatedAt() {
        return lastEvaluatedAt;
    }

    public void setLastEvaluatedAt(LocalDateTime lastEvaluatedAt) {
        this.lastEvaluatedAt = lastEvaluatedAt;
    }

    public LocalDateTime getCreatedAt() {
        return createdAt;
    }

    public LocalDateTime getUpdatedAt() {
        return updatedAt;
    }
}

