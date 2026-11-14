package com.budgetbuddy.entity;

import java.io.Serializable;
import java.util.Objects;

/**
 * Composite Primary Key for group_budget_category_limits association table: (group_budget_id, category_id).
 */
public class GroupBudgetCategoryLimitId implements Serializable {

    private Integer groupBudgetId;
    private Integer categoryId;

    public GroupBudgetCategoryLimitId() {}

    public GroupBudgetCategoryLimitId(Integer groupBudgetId, Integer categoryId) {
        this.groupBudgetId = groupBudgetId;
        this.categoryId = categoryId;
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

    @Override
    public boolean equals(Object o) {
        if (this == o) return true;
        if (o == null || getClass() != o.getClass()) return false;
        GroupBudgetCategoryLimitId that = (GroupBudgetCategoryLimitId) o;
        return Objects.equals(groupBudgetId, that.groupBudgetId) && Objects.equals(categoryId, that.categoryId);
    }

    @Override
    public int hashCode() {
        return Objects.hash(groupBudgetId, categoryId);
    }
}

