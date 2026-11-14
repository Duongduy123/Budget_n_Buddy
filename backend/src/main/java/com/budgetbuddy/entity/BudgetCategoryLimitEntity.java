package com.budgetbuddy.entity;

import jakarta.persistence.*;
import java.time.LocalDateTime;

/**
 * JPA entity representing association table budget_category_limits.
 *
 * Primary Key: Composite (budget_id, category_id) via @IdClass(BudgetCategoryLimitId.class).
 * Column: "limit" BIGINT NOT NULL (quoted for PostgreSQL 16 reserved keyword).
 * Constraints: "limit" > 0.
 */
@Entity
@Table(name = "budget_category_limits")
@IdClass(BudgetCategoryLimitId.class)
public class BudgetCategoryLimitEntity {

    @Id
    @Column(name = "budget_id", nullable = false)
    private Integer budgetId;

    @Id
    @Column(name = "category_id", nullable = false)
    private Integer categoryId;

    @Column(name = "\"limit\"", nullable = false)
    private Long limit;

    @Column(name = "created_at", insertable = false, updatable = false)
    private LocalDateTime createdAt;

    @Column(name = "updated_at", insertable = false, updatable = false)
    private LocalDateTime updatedAt;

    public BudgetCategoryLimitEntity() {}

    public BudgetCategoryLimitEntity(Integer budgetId, Integer categoryId, Long limit) {
        this.budgetId = budgetId;
        this.categoryId = categoryId;
        this.limit = limit;
    }

    public BudgetCategoryLimitEntity(Integer categoryId, Long limit) {
        this.categoryId = categoryId;
        this.limit = limit;
    }

    public Integer getBudgetId() {
        return budgetId;
    }

    public void setBudgetId(Integer budgetId) {
        this.budgetId = budgetId;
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

    // ── Backwards compatibility aliases with legacy DTOs/payloads ───────────
    public Long getLimitAmount() {
        return limit;
    }

    public void setLimitAmount(Long limitAmount) {
        this.limit = limitAmount;
    }

    public LocalDateTime getCreatedAt() {
        return createdAt;
    }

    public void setCreatedAt(LocalDateTime createdAt) {
        this.createdAt = createdAt;
    }

    public LocalDateTime getUpdatedAt() {
        return updatedAt;
    }

    public void setUpdatedAt(LocalDateTime updatedAt) {
        this.updatedAt = updatedAt;
    }
}

