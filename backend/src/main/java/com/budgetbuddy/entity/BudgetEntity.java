package com.budgetbuddy.entity;

import jakarta.persistence.*;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;

@Entity
@Table(name = "budgets")
public class BudgetEntity {

    @Id
    private String id;

    @Column(nullable = false)
    private String userId;

    @Column(nullable = false)
    @Column(name = "budget_year", nullable = false)
    private int year;

    @Column(nullable = false)
    @Column(name = "budget_month", nullable = false)
    private int month;

    @Column(nullable = false)
    private long totalLimit;

    @OneToMany(cascade = CascadeType.ALL, orphanRemoval = true, fetch = FetchType.EAGER)
    @JoinColumn(name = "budget_id")
    private List<CategoryLimitEntity> categoryLimits = new ArrayList<>();

    private LocalDateTime createdAt = LocalDateTime.now();

    private LocalDateTime updatedAt;

    public BudgetEntity() {}

    public BudgetEntity(String id, String userId, int year, int month, long totalLimit, List<CategoryLimitEntity> categoryLimits, LocalDateTime createdAt, LocalDateTime updatedAt) {
        this.id = id;
        this.userId = userId;
        this.year = year;
        this.month = month;
        this.totalLimit = totalLimit;
        if (categoryLimits != null) {
            this.categoryLimits = categoryLimits;
        }
        this.createdAt = createdAt != null ? createdAt : LocalDateTime.now();
        this.updatedAt = updatedAt;
    }

    public String getId() {
        return id;
    }

    public void setId(String id) {
        this.id = id;
    }

    public String getUserId() {
        return userId;
    }

    public void setUserId(String userId) {
        this.userId = userId;
    }

    public int getYear() {
        return year;
    }

    public void setYear(int year) {
        this.year = year;
    }

    public int getMonth() {
        return month;
    }

    public void setMonth(int month) {
        this.month = month;
    }

    public long getTotalLimit() {
        return totalLimit;
    }

    public void setTotalLimit(long totalLimit) {
        this.totalLimit = totalLimit;
    }

    public List<CategoryLimitEntity> getCategoryLimits() {
        return categoryLimits;
    }

    public void setCategoryLimits(List<CategoryLimitEntity> categoryLimits) {
        this.categoryLimits = categoryLimits;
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
