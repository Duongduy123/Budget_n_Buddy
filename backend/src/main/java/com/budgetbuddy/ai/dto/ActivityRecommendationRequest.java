package com.budgetbuddy.ai.dto;

public class ActivityRecommendationRequest {
    private Integer userId;
    private Long budget; // Total budget in VND
    private Integer groupSize = 4;
    private String setting = "ANY"; // INDOOR, OUTDOOR, ANY
    private String preferences; // e.g., "games, food, bonding"

    public Integer getUserId() { return userId; }
    public void setUserId(Integer userId) { this.userId = userId; }

    public Long getBudget() { return budget; }
    public void setBudget(Long budget) { this.budget = budget; }

    public Integer getGroupSize() { return groupSize; }
    public void setGroupSize(Integer groupSize) { this.groupSize = groupSize; }

    public String getSetting() { return setting; }
    public void setSetting(String setting) { this.setting = setting; }

    public String getPreferences() { return preferences; }
    public void setPreferences(String preferences) { this.preferences = preferences; }
}

