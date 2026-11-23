package com.budgetbuddy.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;

/** Create / update payload for a savings goal. The owner always comes from the authenticated session. */
public class SavingsGoalRequest {

    @NotBlank(message = "Goal name cannot be blank")
    private String name;

    @NotNull(message = "Target amount is required")
    @Positive(message = "Target amount must be positive")
    private Long targetAmount;

    /** ISO date (yyyy-MM-dd) or full ISO timestamp; only the first 10 characters are used. */
    private String targetDate;

    private String category;
    private String icon;
    private String color;

    public SavingsGoalRequest() {}

    public String getName() { return name; }
    public void setName(String name) { this.name = name; }
    public Long getTargetAmount() { return targetAmount; }
    public void setTargetAmount(Long targetAmount) { this.targetAmount = targetAmount; }
    public String getTargetDate() { return targetDate; }
    public void setTargetDate(String targetDate) { this.targetDate = targetDate; }
    public String getCategory() { return category; }
    public void setCategory(String category) { this.category = category; }
    public String getIcon() { return icon; }
    public void setIcon(String icon) { this.icon = icon; }
    public String getColor() { return color; }
    public void setColor(String color) { this.color = color; }
}
