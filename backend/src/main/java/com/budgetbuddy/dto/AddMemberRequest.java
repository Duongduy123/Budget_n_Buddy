package com.budgetbuddy.dto;

public class AddMemberRequest {

    /** One of userId, email (existing account) or name (guest without account) must be provided. */
    private Integer userId;

    private String email;

    /** Display name; required when the person has no account (guest member). */
    private String name;

    public AddMemberRequest() {}

    public AddMemberRequest(Integer userId) {
        this.userId = userId;
    }

    public Integer getUserId() {
        return userId;
    }

    public void setUserId(Integer userId) {
        this.userId = userId;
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
}

