package com.budgetbuddy.ai.dto;

import java.util.Map;

public class ProposedActionDto {
    private String actionType; // "CREATE_TRANSACTION", "SET_BUDGET", "SAVE_PLAN"
    private String description;
    private Map<String, Object> payload;

    public ProposedActionDto() {}

    public ProposedActionDto(String actionType, String description, Map<String, Object> payload) {
        this.actionType = actionType;
        this.description = description;
        this.payload = payload;
    }

    public String getActionType() { return actionType; }
    public void setActionType(String actionType) { this.actionType = actionType; }

    public String getDescription() { return description; }
    public void setDescription(String description) { this.description = description; }

    public Map<String, Object> getPayload() { return payload; }
    public void setPayload(Map<String, Object> payload) { this.payload = payload; }
}

