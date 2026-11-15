package com.budgetbuddy.service.alert;

import com.budgetbuddy.entity.BudgetAlertStateEntity;
import com.budgetbuddy.entity.NotificationEntity;

import java.util.ArrayList;
import java.util.Collections;
import java.util.List;

/**
 * Summary outcome of evaluating all eligible limits (total and category) for a Group Budget (Slice 4F.2).
 */
public class GroupAlertEvaluationResult {

    private final Integer groupBudgetId;
    private final boolean groupBudgetFound;
    private final List<BudgetAlertStateEntity> updatedStates;
    private final List<NotificationEntity> generatedNotifications;

    public GroupAlertEvaluationResult(
            Integer groupBudgetId,
            boolean groupBudgetFound,
            List<BudgetAlertStateEntity> updatedStates,
            List<NotificationEntity> generatedNotifications
    ) {
        this.groupBudgetId = groupBudgetId;
        this.groupBudgetFound = groupBudgetFound;
        this.updatedStates = updatedStates != null ? updatedStates : new ArrayList<>();
        this.generatedNotifications = generatedNotifications != null ? generatedNotifications : new ArrayList<>();
    }

    public static GroupAlertEvaluationResult notFound(Integer groupBudgetId) {
        return new GroupAlertEvaluationResult(groupBudgetId, false, Collections.emptyList(), Collections.emptyList());
    }

    public Integer getGroupBudgetId() {
        return groupBudgetId;
    }

    public boolean isGroupBudgetFound() {
        return groupBudgetFound;
    }

    public List<BudgetAlertStateEntity> getUpdatedStates() {
        return Collections.unmodifiableList(updatedStates);
    }

    public List<NotificationEntity> getGeneratedNotifications() {
        return Collections.unmodifiableList(generatedNotifications);
    }
}

