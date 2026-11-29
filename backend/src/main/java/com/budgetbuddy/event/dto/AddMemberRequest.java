package com.budgetbuddy.event.dto;

public class AddMemberRequest {

    private Integer userId;
    private String email;

    public AddMemberRequest() {}

    public AddMemberRequest(Integer userId) {
        this.userId = userId;
    }

    public AddMemberRequest(Integer userId, String email) {
        this.userId = userId;
        this.email = email;
    }

    public Integer getUserId() {
        return userId;
    }

    public void setUserId(Integer userId) {
        this.userId = userId;
    }

    public String getEmail() {
        return email;
    }

    public void setEmail(String email) {
        this.email = email;
    }
}
