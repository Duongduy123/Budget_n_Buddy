package com.budgetbuddy.template.dto;

import com.budgetbuddy.template.TemplateEntity;

public class TemplateDto {

    private Integer id;
    private String name;
    private Integer categoryId;
    private Long suggestedAmount;
    private String description;
    private String emoji;
    private boolean isCustom;

    public TemplateDto() {}

    public TemplateDto(Integer id, String name, Integer categoryId, Long suggestedAmount, String description, String emoji, boolean isCustom) {
        this.id = id;
        this.name = name;
        this.categoryId = categoryId;
        this.suggestedAmount = suggestedAmount;
        this.description = description;
        this.emoji = emoji;
        this.isCustom = isCustom;
    }

    public static TemplateDto fromEntity(TemplateEntity entity) {
        if (entity == null) return null;
        return new TemplateDto(
                entity.getId(),
                entity.getName(),
                entity.getCategoryId(),
                entity.getSuggestedAmount(),
                entity.getDescription(),
                entity.getEmoji(),
                entity.isCustom()
        );
    }

    public Integer getId() {
        return id;
    }

    public void setId(Integer id) {
        this.id = id;
    }

    public String getName() {
        return name;
    }

    public void setName(String name) {
        this.name = name;
    }

    public Integer getCategoryId() {
        return categoryId;
    }

    public void setCategoryId(Integer categoryId) {
        this.categoryId = categoryId;
    }

    public Long getSuggestedAmount() {
        return suggestedAmount;
    }

    public void setSuggestedAmount(Long suggestedAmount) {
        this.suggestedAmount = suggestedAmount;
    }

    public String getDescription() {
        return description;
    }

    public void setDescription(String description) {
        this.description = description;
    }

    public String getEmoji() {
        return emoji;
    }

    public void setEmoji(String emoji) {
        this.emoji = emoji;
    }

    public boolean isCustom() {
        return isCustom;
    }

    public void setCustom(boolean custom) {
        isCustom = custom;
    }
}
