package com.budgetbuddy.dto;

import com.budgetbuddy.entity.SavingsGoalEntity;

public class SavingsGoalDto {
    private Integer id;
    private Integer userId;
    private String name;
    private Long targetAmount;
    private Long currentAmount;
    private String targetDate;
    private String category;
    private String icon;
    private String color;
    private String createdAt;

    public SavingsGoalDto() {}

    public static SavingsGoalDto fromEntity(SavingsGoalEntity e) {
        if (e == null) return null;
        SavingsGoalDto dto = new SavingsGoalDto();
        dto.id = e.getId();
        dto.userId = e.getUserId();
        dto.name = e.getName();
        dto.targetAmount = e.getTargetAmount();
        dto.currentAmount = e.getCurrentAmount();
        dto.targetDate = e.getTargetDate() != null ? e.getTargetDate().toString() : null;
        dto.category = e.getCategory();
        dto.icon = e.getIcon();
        dto.color = e.getColor();
        dto.createdAt = e.getCreatedAt() != null ? e.getCreatedAt().toString() : null;
        return dto;
    }

    public Integer getId() { return id; }
    public void setId(Integer id) { this.id = id; }
    public Integer getUserId() { return userId; }
    public void setUserId(Integer userId) { this.userId = userId; }
    public String getName() { return name; }
    public void setName(String name) { this.name = name; }
    public Long getTargetAmount() { return targetAmount; }
    public void setTargetAmount(Long targetAmount) { this.targetAmount = targetAmount; }
    public Long getCurrentAmount() { return currentAmount; }
    public void setCurrentAmount(Long currentAmount) { this.currentAmount = currentAmount; }
    public String getTargetDate() { return targetDate; }
    public void setTargetDate(String targetDate) { this.targetDate = targetDate; }
    public String getCategory() { return category; }
    public void setCategory(String category) { this.category = category; }
    public String getIcon() { return icon; }
    public void setIcon(String icon) { this.icon = icon; }
    public String getColor() { return color; }
    public void setColor(String color) { this.color = color; }
    public String getCreatedAt() { return createdAt; }
    public void setCreatedAt(String createdAt) { this.createdAt = createdAt; }
}
