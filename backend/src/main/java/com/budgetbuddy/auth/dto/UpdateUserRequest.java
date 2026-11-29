package com.budgetbuddy.auth.dto;

public class UpdateUserRequest {

    private String name;
    private String avatarUrl;
    private String currency;
    private Boolean notificationsEnabled;
    private Boolean budgetAlertsEnabled;

    public UpdateUserRequest() {}

    public UpdateUserRequest(String name, String avatarUrl, String currency, Boolean notificationsEnabled, Boolean budgetAlertsEnabled) {
        this.name = name;
        this.avatarUrl = avatarUrl;
        this.currency = currency;
        this.notificationsEnabled = notificationsEnabled;
        this.budgetAlertsEnabled = budgetAlertsEnabled;
    }

    public String getName() {
        return name;
    }

    public void setName(String name) {
        this.name = name;
    }

    public String getAvatarUrl() {
        return avatarUrl;
    }

    public void setAvatarUrl(String avatarUrl) {
        this.avatarUrl = avatarUrl;
    }

    public String getCurrency() {
        return currency;
    }

    public void setCurrency(String currency) {
        this.currency = currency;
    }

    public Boolean getNotificationsEnabled() {
        return notificationsEnabled;
    }

    public void setNotificationsEnabled(Boolean notificationsEnabled) {
        this.notificationsEnabled = notificationsEnabled;
    }

    public Boolean getBudgetAlertsEnabled() {
        return budgetAlertsEnabled;
    }

    public void setBudgetAlertsEnabled(Boolean budgetAlertsEnabled) {
        this.budgetAlertsEnabled = budgetAlertsEnabled;
    }
}

