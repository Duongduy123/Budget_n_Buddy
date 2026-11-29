package com.budgetbuddy.event.dto;

import com.budgetbuddy.event.GroupBudgetEntity;

import java.time.LocalDateTime;

public class GroupBudgetDto {

    private Integer id;
    private Integer ownerId;
    private Long totalLimit;
    private LocalDateTime createdAt;
    private LocalDateTime updatedAt;

    public GroupBudgetDto() {}

    public GroupBudgetDto(Integer id, Integer ownerId, Long totalLimit, LocalDateTime createdAt, LocalDateTime updatedAt) {
        this.id = id;
        this.ownerId = ownerId;
        this.totalLimit = totalLimit;
        this.createdAt = createdAt;
        this.updatedAt = updatedAt;
    }

    public static GroupBudgetDto fromEntity(GroupBudgetEntity entity) {
        if (entity == null) return null;
        return new GroupBudgetDto(
                entity.getId(),
                entity.getOwnerId(),
                entity.getTotalLimit(),
                entity.getCreatedAt(),
                entity.getUpdatedAt()
        );
    }

    public Integer getId() {
        return id;
    }

    public void setId(Integer id) {
        this.id = id;
    }

    public Integer getOwnerId() {
        return ownerId;
    }

    public void setOwnerId(Integer ownerId) {
        this.ownerId = ownerId;
    }

    public Long getTotalLimit() {
        return totalLimit;
    }

    public void setTotalLimit(Long totalLimit) {
        this.totalLimit = totalLimit;
    }

    public LocalDateTime getCreatedAt() {
        return createdAt;
    }

    public void setCreatedAt(LocalDateTime createdAt) {
        this.createdAt = createdAt;
    }

    public LocalDateTime getUpdatedAt() {
        return updatedAt;
    }

    public void setUpdatedAt(LocalDateTime updatedAt) {
        this.updatedAt = updatedAt;
    }
}

