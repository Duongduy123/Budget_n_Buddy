package com.budgetbuddy.entity;

import java.io.Serializable;
import java.util.Objects;

/**
 * Composite Primary Key for budget_category_limits association table: (budget_id, category_id).
 */
public class BudgetCategoryLimitId implements Serializable {

    private Integer budgetId;
    private Integer categoryId;

    public BudgetCategoryLimitId() {}

    public BudgetCategoryLimitId(Integer budgetId, Integer categoryId) {
        this.budgetId = budgetId;
        this.categoryId = categoryId;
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

    @Override
    public boolean equals(Object o) {
        if (this == o) return true;
        if (o == null || getClass() != o.getClass()) return false;
        BudgetCategoryLimitId that = (BudgetCategoryLimitId) o;
        return Objects.equals(budgetId, that.budgetId) && Objects.equals(categoryId, that.categoryId);
    }

    @Override
    public int hashCode() {
        return Objects.hash(budgetId, categoryId);
    }
}

