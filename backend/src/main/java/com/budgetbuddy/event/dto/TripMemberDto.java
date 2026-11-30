package com.budgetbuddy.event.dto;

import com.budgetbuddy.event.GroupBudgetMemberEntity;
import com.budgetbuddy.auth.UserEntity;

import java.time.LocalDateTime;

public class TripMemberDto {

    private Integer groupBudgetId;
    private Integer userId;
    private String name;
    private String email;
    private String role;
    private LocalDateTime joinedAt;

    public TripMemberDto() {}

    public TripMemberDto(Integer groupBudgetId, Integer userId, String name, String email, String role, boolean isOwner, LocalDateTime joinedAt) {
        this.groupBudgetId = groupBudgetId;
        this.userId = userId;
        this.name = name;
        this.email = email;
        this.role = role;
        this.joinedAt = joinedAt;
    }

    public static TripMemberDto fromEntity(GroupBudgetMemberEntity entity) {
        if (entity == null) return null;
        boolean owner = "OWNER".equalsIgnoreCase(entity.getRole());
        return new TripMemberDto(
                entity.getGroupBudgetId(),
                entity.getUserId(),
                null,
                null,
                entity.getRole(),
                owner,
                entity.getJoinedAt()
        );
    }

    public static TripMemberDto fromEntity(GroupBudgetMemberEntity entity, UserEntity user) {
        if (entity == null) return null;
        boolean owner = "OWNER".equalsIgnoreCase(entity.getRole());
        return new TripMemberDto(
                entity.getGroupBudgetId(),
                entity.getUserId(),
                user != null ? user.getName() : null,
                user != null ? user.getEmail() : null,
                entity.getRole(),
                owner,
                entity.getJoinedAt()
        );
    }

    public Integer getGroupBudgetId() {
        return groupBudgetId;
    }

    public void setGroupBudgetId(Integer groupBudgetId) {
        this.groupBudgetId = groupBudgetId;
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

    public String getEmail() {
        return email;
    }

    public void setEmail(String email) {
        this.email = email;
    }

    public String getRole() {
        return role;
    }

    public void setRole(String role) {
        this.role = role;
    }

    public boolean isOwner() {
        return "OWNER".equals(role);
    }

    /** Explicit alias for clients reading isOwner; retain legacy JSON owner. */
    @com.fasterxml.jackson.annotation.JsonProperty("isOwner")
    public boolean getIsOwner() {
        return isOwner();
    }

    public void setOwner(boolean owner) {
        // Compatibility setter: ownership is derived exclusively from membership role.
    }

    public LocalDateTime getJoinedAt() {
        return joinedAt;
    }

    public void setJoinedAt(LocalDateTime joinedAt) {
        this.joinedAt = joinedAt;
    }
}

