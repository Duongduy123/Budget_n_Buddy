package com.budgetbuddy.entity;

import jakarta.persistence.*;
import java.time.LocalDateTime;

/**
 * JPA entity representing association table group_budget_category_limits in PostgreSQL 16 V1 schema.
 *
 * Primary Key: Composite (group_budget_id, category_id) via @IdClass(GroupBudgetCategoryLimitId.class).
 * Columns:
 * - group_budget_id: INTEGER NOT NULL REFERENCES group_budgets(id) ON DELETE CASCADE
 * - category_id: INTEGER NOT NULL REFERENCES categories(id) ON DELETE RESTRICT
 * - "limit": BIGINT NOT NULL (Constraint: "limit" > 0, quoted for PostgreSQL 16 reserved keyword)
 * - created_at: TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL (DB trigger authoritative)
 * - updated_at: TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL (DB trigger authoritative)
 */
@Entity
@Table(name = "group_budget_category_limits")
@IdClass(GroupBudgetCategoryLimitId.class)
public class GroupBudgetCategoryLimitEntity {

    @Id
    @Column(name = "group_budget_id", nullable = false)
    private Integer groupBudgetId;

    @Id
    @Column(name = "category_id", nullable = false)
    private Integer categoryId;

    @Column(name = "\"limit\"", nullable = false)
    private Long limit;

    @Column(name = "created_at", insertable = false, updatable = false)
    private LocalDateTime createdAt;

    @Column(name = "updated_at", insertable = false, updatable = false)
    private LocalDateTime updatedAt;

    public GroupBudgetCategoryLimitEntity() {}

    public GroupBudgetCategoryLimitEntity(Integer groupBudgetId, Integer categoryId, Long limit) {
        this.groupBudgetId = groupBudgetId;
        this.categoryId = categoryId;
        this.limit = limit;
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

    public Long getLimit() {
        return limit;
    }

    public void setLimit(Long limit) {
        this.limit = limit;
    }

    public LocalDateTime getCreatedAt() {
        return createdAt;
    }

    public LocalDateTime getUpdatedAt() {
        return updatedAt;
    }
}

