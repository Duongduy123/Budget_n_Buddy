package com.budgetbuddy.entity;

import java.io.Serializable;
import java.util.Objects;

/**
 * Composite Primary Key for group_budget_members association table: (group_budget_id, user_id).
 */
public class GroupBudgetMemberId implements Serializable {

    private Integer groupBudgetId;
    private Integer userId;

    public GroupBudgetMemberId() {}

    public GroupBudgetMemberId(Integer groupBudgetId, Integer userId) {
        this.groupBudgetId = groupBudgetId;
        this.userId = userId;
    }

    public Integer getGroupBudgetId() {
        return groupBudgetId;
    }

    public void setGroupBudgetId(Integer groupBudgetId) {
        this.groupBudgetId = groupBudgetId;
    }

    public Integer getUserId() {
        return userId;
    }

    public void setUserId(Integer userId) {
        this.userId = userId;
    }

    @Override
    public boolean equals(Object o) {
        if (this == o) return true;
        if (o == null || getClass() != o.getClass()) return false;
        GroupBudgetMemberId that = (GroupBudgetMemberId) o;
        return Objects.equals(groupBudgetId, that.groupBudgetId) && Objects.equals(userId, that.userId);
    }

    @Override
    public int hashCode() {
        return Objects.hash(groupBudgetId, userId);
    }
}

