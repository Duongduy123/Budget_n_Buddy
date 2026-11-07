package com.budgetbuddy.dto;

import com.budgetbuddy.entity.UserEntity;

public class AuthResponse {
    private String token;
    private UserDto user;

    public AuthResponse() {}

    public AuthResponse(String token, UserEntity userEntity) {
        this.token = token;
        this.user = new UserDto(
                userEntity.getId(),
                userEntity.getName(),
                userEntity.getEmail(),
                userEntity.getCurrency(),
                userEntity.isNotificationsEnabled(),
                userEntity.isBudgetAlertsEnabled()
        );
    }

    public String getToken() {
        return token;
    }

    public void setToken(String token) {
        this.token = token;
    }

    public UserDto getUser() {
        return user;
    }

    public void setUser(UserDto user) {
        this.user = user;
    }

    public static class UserDto {
        private String id;
        private String name;
        private String email;
        private String currency;
        private boolean notificationsEnabled;
        private boolean budgetAlertsEnabled;

        public UserDto() {}

        public UserDto(String id, String name, String email, String currency, boolean notificationsEnabled, boolean budgetAlertsEnabled) {
            this.id = id;
            this.name = name;
            this.email = email;
            this.currency = currency;
            this.notificationsEnabled = notificationsEnabled;
            this.budgetAlertsEnabled = budgetAlertsEnabled;
        }

        public String getId() {
            return id;
        }

        public void setId(String id) {
            this.id = id;
        }

        public String getName() {
            return name;
        }

        public void setName(String name) {
            this.name = name;
        }

        public String getEmail() {
            return email;
        }

        public void setEmail(String email) {
            this.email = email;
        }

        public String getCurrency() {
            return currency;
        }

        public void setCurrency(String currency) {
            this.currency = currency;
        }

        public boolean isNotificationsEnabled() {
            return notificationsEnabled;
        }

        public void setNotificationsEnabled(boolean notificationsEnabled) {
            this.notificationsEnabled = notificationsEnabled;
        }

        public boolean isBudgetAlertsEnabled() {
            return budgetAlertsEnabled;
        }

        public void setBudgetAlertsEnabled(boolean budgetAlertsEnabled) {
            this.budgetAlertsEnabled = budgetAlertsEnabled;
        }
    }
}
