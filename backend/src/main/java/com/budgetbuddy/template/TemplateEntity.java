package com.budgetbuddy.template;

import jakarta.persistence.*;
import java.time.LocalDateTime;

@Entity
@Table(name = "activity_templates")
public class TemplateEntity {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Integer id;

    @Column(name = "user_id")
    private Integer userId;

    @Column(name = "name", nullable = false, length = 100)
    private String name;

    @Column(name = "category_id", nullable = false)
    private Integer categoryId;

    @Column(name = "suggested_amount")
    private Long suggestedAmount;

    @Column(name = "description")
    private String description;

    @Column(name = "emoji", nullable = false, length = 10)
    private String emoji = "📝";

    @Column(name = "is_custom", nullable = false)
    private boolean isCustom = false;

    @Column(name = "created_at", insertable = false, updatable = false)
    private LocalDateTime createdAt;

    @Column(name = "updated_at", insertable = false, updatable = false)
    private LocalDateTime updatedAt;

    public TemplateEntity() {}

    public TemplateEntity(Integer userId, String name, Integer categoryId, Long suggestedAmount, String description, String emoji, boolean isCustom) {
        this.userId = userId;
        this.name = name;
        this.categoryId = categoryId;
        this.suggestedAmount = suggestedAmount;
        this.description = description;
        this.emoji = (emoji != null && !emoji.isBlank()) ? emoji : "📝";
        this.isCustom = isCustom;
    }

    public Integer getId() {
        return id;
    }

    public void setId(Integer id) {
        this.id = id;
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

    public LocalDateTime getCreatedAt() {
        return createdAt;
    }

    public LocalDateTime getUpdatedAt() {
        return updatedAt;
    }
}
