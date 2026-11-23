package com.budgetbuddy.entity;

import jakarta.persistence.*;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;

/**
 * Budget JPA entity aligned with PostgreSQL 16 V1 schema (budgets table).
 *
 * Persistence Columns:
 * - id: INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY
 * - user_id: INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE
 * - month: DATE NOT NULL (First day of month only, e.g. 2026-11-01)
 * - total_limit: BIGINT NOT NULL (> 0)
 * - created_at: TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL (DB trigger authoritative)
 * - updated_at: TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL (DB trigger authoritative)
 *
 * Constraints:
 * - chk_budgets_month_first_day: EXTRACT(DAY FROM month) = 1
 * - chk_budgets_total_limit_positive: total_limit > 0
 * - uq_budgets_user_month: UNIQUE(user_id, month)
 */
@Entity
@Table(name = "budgets")
public class BudgetEntity {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Integer id;

    @Column(name = "user_id", nullable = false)
    private Integer userId;

    @Column(name = "month", nullable = false)
    private LocalDate month;

    @Column(name = "total_limit", nullable = false)
    private Long totalLimit;

    @OneToMany(cascade = CascadeType.ALL, orphanRemoval = true, fetch = FetchType.LAZY)
    @JoinColumn(name = "budget_id")
    private List<BudgetCategoryLimitEntity> categoryLimits = new ArrayList<>();

    @Column(name = "created_at", insertable = false, updatable = false)
    private LocalDateTime createdAt;

    @Column(name = "updated_at", insertable = false, updatable = false)
    private LocalDateTime updatedAt;

    public BudgetEntity() {}

    public BudgetEntity(Integer userId, LocalDate month, Long totalLimit) {
        this.userId = userId;
        this.month = normalizeToFirstDay(month);
        this.totalLimit = totalLimit;
    }

    public BudgetEntity(Integer userId, LocalDate month, Long totalLimit, List<BudgetCategoryLimitEntity> categoryLimits) {
        this.userId = userId;
        this.month = normalizeToFirstDay(month);
        this.totalLimit = totalLimit;
        if (categoryLimits != null) {
            this.categoryLimits = categoryLimits;
        }
    }

    /**
     * Helper to ensure the month date is strictly normalized to day 1 (EXTRACT(DAY FROM month) = 1).
     */
    private static LocalDate normalizeToFirstDay(LocalDate date) {
        if (date == null) return null;
        return date.withDayOfMonth(1);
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

    public LocalDate getMonth() {
        return month;
    }

    public void setMonth(LocalDate month) {
        this.month = normalizeToFirstDay(month);
    }

    public Long getTotalLimit() {
        return totalLimit;
    }

    public void setTotalLimit(Long totalLimit) {
        this.totalLimit = totalLimit;
    }

    public List<BudgetCategoryLimitEntity> getCategoryLimits() {
        return categoryLimits;
    }

    public void setCategoryLimits(List<BudgetCategoryLimitEntity> categoryLimits) {
        this.categoryLimits = categoryLimits != null ? categoryLimits : new ArrayList<>();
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

    // ── Helper methods for JSON/DTO compatibility (year/month extraction) ────
    public int getYear() {
        return month != null ? month.getYear() : 0;
    }

    public void setYear(int year) {
        if (year <= 0) return;
        int currentMonth = month != null ? month.getMonthValue() : 1;
        this.month = LocalDate.of(year, currentMonth, 1);
    }

    public int getMonthValue() {
        return month != null ? month.getMonthValue() : 0;
    }

    public void setMonthValue(int monthValue) {
        if (monthValue < 1 || monthValue > 12) return;
        int currentYear = month != null ? month.getYear() : LocalDate.now().getYear();
        this.month = LocalDate.of(currentYear, monthValue, 1);
    }
}
