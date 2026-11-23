package com.budgetbuddy.service.alert;

import com.budgetbuddy.entity.BudgetAlertStateEntity;
import com.budgetbuddy.entity.NotificationEntity;

import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;

/**
 * Summary outcome of evaluating all eligible budget and category scopes for a user and month.
 */
public class AlertEvaluationResult {

    private final Integer userId;
    private final LocalDate budgetMonth;
    private final boolean budgetFound;
    private final List<BudgetAlertStateEntity> updatedStates;
    private final List<NotificationEntity> generatedNotifications;

    public AlertEvaluationResult(
            Integer userId,
            LocalDate budgetMonth,
            boolean budgetFound,
            List<BudgetAlertStateEntity> updatedStates,
            List<NotificationEntity> generatedNotifications
    ) {
        this.userId = userId;
        this.budgetMonth = budgetMonth;
        this.budgetFound = budgetFound;
        this.updatedStates = updatedStates != null ? updatedStates : new ArrayList<>();
        this.generatedNotifications = generatedNotifications != null ? generatedNotifications : new ArrayList<>();
    }

    public static AlertEvaluationResult noBudget(Integer userId, LocalDate budgetMonth) {
        return new AlertEvaluationResult(userId, budgetMonth, false, Collections.emptyList(), Collections.emptyList());
    }

    public Integer getUserId() {
        return userId;
    }

    public LocalDate getBudgetMonth() {
        return budgetMonth;
    }

    public boolean isBudgetFound() {
        return budgetFound;
    }

    public List<BudgetAlertStateEntity> getUpdatedStates() {
        return Collections.unmodifiableList(updatedStates);
    }

    public List<NotificationEntity> getGeneratedNotifications() {
        return Collections.unmodifiableList(generatedNotifications);
    }

    public int getEvaluatedScopesCount() {
        return updatedStates.size();
    }

    public int getBreachedScopesCount() {
        return (int) updatedStates.stream().filter(BudgetAlertStateEntity::getIsBreached).count();
    }

    public int getNewEpisodesCount() {
        return generatedNotifications.size();
    }
}

