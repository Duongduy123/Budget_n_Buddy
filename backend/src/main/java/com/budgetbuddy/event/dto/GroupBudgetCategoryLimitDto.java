package com.budgetbuddy.event.dto;

import com.budgetbuddy.event.GroupBudgetCategoryLimitEntity;

import java.time.LocalDateTime;

public class GroupBudgetCategoryLimitDto {

    private Integer groupBudgetId;
    private Integer categoryId;
    private Long limit;
    private LocalDateTime createdAt;
    private LocalDateTime updatedAt;

    public GroupBudgetCategoryLimitDto() {}

    public GroupBudgetCategoryLimitDto(Integer groupBudgetId, Integer categoryId, Long limit, LocalDateTime createdAt, LocalDateTime updatedAt) {
        this.groupBudgetId = groupBudgetId;
        this.categoryId = categoryId;
        this.limit = limit;
        this.createdAt = createdAt;
        this.updatedAt = updatedAt;
    }

    public static GroupBudgetCategoryLimitDto fromEntity(GroupBudgetCategoryLimitEntity entity) {
        if (entity == null) return null;
        return new GroupBudgetCategoryLimitDto(
                entity.getGroupBudgetId(),
                entity.getCategoryId(),
                entity.getLimit(),
                entity.getCreatedAt(),
                entity.getUpdatedAt()
        );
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

