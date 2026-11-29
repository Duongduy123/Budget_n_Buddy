package com.budgetbuddy.ai.dto;

import java.util.Map;

public class ExecuteActionRequest {
    private Integer userId;
    private String actionType; // "CREATE_TRANSACTION", "SET_BUDGET", "SAVE_PLAN"
    private Map<String, Object> payload;

    public ExecuteActionRequest() {}

    public ExecuteActionRequest(Integer userId, String actionType, Map<String, Object> payload) {
        this.userId = userId;
        this.actionType = actionType;
        this.payload = payload;
    }

    public Integer getUserId() { return userId; }
    public void setUserId(Integer userId) { this.userId = userId; }

    public String getActionType() { return actionType; }
    public void setActionType(String actionType) { this.actionType = actionType; }

    public Map<String, Object> getPayload() { return payload; }
    public void setPayload(Map<String, Object> payload) { this.payload = payload; }
}

