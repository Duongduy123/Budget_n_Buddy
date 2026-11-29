package com.budgetbuddy.ai.dto;

import java.util.List;

public class AiBuddyChatRequest {
    private Integer userId;
    private String message;
    private List<AiChatMessageDto> history;
    private Long dailyBudget;
    private String selectedPlan;
    private String selectedSubOption;
    private String currentStep; // "ASK_BUDGET", "ASK_PLAN", "ASK_DETAILS", "SUGGEST_ITINERARY", "FREE_CHAT"
    private String imageBase64;
    private String imageMimeType; // e.g. "image/jpeg", "image/png"
    private String replyToText;
    private Integer groupSize;
    private String activitySetting; // "INDOOR", "OUTDOOR", "ANY"

    public AiBuddyChatRequest() {}

    public Integer getUserId() { return userId; }
    public void setUserId(Integer userId) { this.userId = userId; }

    public String getMessage() { return message; }
    public void setMessage(String message) { this.message = message; }

    public List<AiChatMessageDto> getHistory() { return history; }
    public void setHistory(List<AiChatMessageDto> history) { this.history = history; }

    public Long getDailyBudget() { return dailyBudget; }
    public void setDailyBudget(Long dailyBudget) { this.dailyBudget = dailyBudget; }

    public String getSelectedPlan() { return selectedPlan; }
    public void setSelectedPlan(String selectedPlan) { this.selectedPlan = selectedPlan; }

    public String getSelectedSubOption() { return selectedSubOption; }
    public void setSelectedSubOption(String selectedSubOption) { this.selectedSubOption = selectedSubOption; }

    public String getCurrentStep() { return currentStep; }
    public void setCurrentStep(String currentStep) { this.currentStep = currentStep; }

    public String getImageBase64() { return imageBase64; }
    public void setImageBase64(String imageBase64) { this.imageBase64 = imageBase64; }

    public String getImageMimeType() { return imageMimeType != null ? imageMimeType : "image/jpeg"; }
    public void setImageMimeType(String imageMimeType) { this.imageMimeType = imageMimeType; }

    public String getReplyToText() { return replyToText; }
    public void setReplyToText(String replyToText) { this.replyToText = replyToText; }

    public Integer getGroupSize() { return groupSize; }
    public void setGroupSize(Integer groupSize) { this.groupSize = groupSize; }

    public String getActivitySetting() { return activitySetting; }
    public void setActivitySetting(String activitySetting) { this.activitySetting = activitySetting; }
}

