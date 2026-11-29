package com.budgetbuddy.category.dto;

import com.budgetbuddy.category.CategoryEntity;
import com.fasterxml.jackson.annotation.JsonProperty;

public class CategoryDto {
    private Integer id;
    private Integer userId;
    private String name;
    private boolean isActive;

    public CategoryDto() {}

    public CategoryDto(Integer id, Integer userId, String name, boolean isActive) {
        this.id = id;
        this.userId = userId;
        this.name = name;
        this.isActive = isActive;
    }

    public static CategoryDto fromEntity(CategoryEntity entity) {
        return new CategoryDto(
                entity.getId(),
                entity.getUserId(),
                entity.getName(),
                entity.isActive()
        );
    }

    public Integer getId() {
        return id;
    }

    public void setId(Integer id) {
        this.id = id;
    }

    @JsonProperty("userId")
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

    @JsonProperty("isActive")
    public boolean isActive() {
        return isActive;
    }

    public void setActive(boolean active) {
        isActive = active;
    }
}

