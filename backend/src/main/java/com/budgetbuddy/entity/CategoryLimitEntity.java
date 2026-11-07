package com.budgetbuddy.entity;

import jakarta.persistence.*;

@Entity
@Table(name = "budget_category_limits")
public class CategoryLimitEntity {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(nullable = false)
    private String categoryId;

    @Column(nullable = false)
    private long limitAmount;

    public CategoryLimitEntity() {}

    public CategoryLimitEntity(String categoryId, long limitAmount) {
        this.categoryId = categoryId;
        this.limitAmount = limitAmount;
    }

    public Long getId() {
        return id;
    }

    public void setId(Long id) {
        this.id = id;
    }

    public String getCategoryId() {
        return categoryId;
    }

    public void setCategoryId(String categoryId) {
        this.categoryId = categoryId;
    }

    public long getLimitAmount() {
        return limitAmount;
    }

    public void setLimitAmount(long limitAmount) {
        this.limitAmount = limitAmount;
    }
}

