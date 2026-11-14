package com.budgetbuddy.entity;

import jakarta.persistence.*;
import java.time.LocalDateTime;

/**
 * JPA entity representing association table group_budget_members in PostgreSQL 16 V1 schema.
 *
 * Primary Key: Composite (group_budget_id, user_id) via @IdClass(GroupBudgetMemberId.class).
 * Columns:
 * - group_budget_id: INTEGER NOT NULL REFERENCES group_budgets(id) ON DELETE CASCADE
 * - user_id: INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE
 * - role: VARCHAR(32) NOT NULL (Constraint: role IN ('OWNER', 'MEMBER'))
 * - joined_at: TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL
 * - left_at: TIMESTAMP(6) WITHOUT TIME ZONE NULL
 * - created_at: TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL (DB trigger authoritative)
 * - updated_at: TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL (DB trigger authoritative)
 *
 * Index:
 * - uq_gbm_single_owner UNIQUE (group_budget_id) WHERE (role = 'OWNER')
 */
@Entity
@Table(name = "group_budget_members")
@IdClass(GroupBudgetMemberId.class)
public class GroupBudgetMemberEntity {

    @Id
    @Column(name = "group_budget_id", nullable = false)
    private Integer groupBudgetId;

    @Id
    @Column(name = "user_id", nullable = false)
    private Integer userId;

    @Column(name = "role", nullable = false)
    private String role;

    @Column(name = "joined_at", nullable = false)
    private LocalDateTime joinedAt;

    @Column(name = "left_at")
    private LocalDateTime leftAt;

    @Column(name = "created_at", insertable = false, updatable = false)
    private LocalDateTime createdAt;

    @Column(name = "updated_at", insertable = false, updatable = false)
    private LocalDateTime updatedAt;

    public GroupBudgetMemberEntity() {}

    public GroupBudgetMemberEntity(Integer groupBudgetId, Integer userId, String role, LocalDateTime joinedAt) {
        this.groupBudgetId = groupBudgetId;
        this.userId = userId;
        this.role = role;
        this.joinedAt = joinedAt;
    }

    public GroupBudgetMemberEntity(Integer groupBudgetId, Integer userId, String role, LocalDateTime joinedAt, LocalDateTime leftAt) {
        this.groupBudgetId = groupBudgetId;
        this.userId = userId;
        this.role = role;
        this.joinedAt = joinedAt;
        this.leftAt = leftAt;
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

    public String getRole() {
        return role;
    }

    public void setRole(String role) {
        this.role = role;
    }

    public LocalDateTime getJoinedAt() {
        return joinedAt;
    }

    public void setJoinedAt(LocalDateTime joinedAt) {
        this.joinedAt = joinedAt;
    }

    public LocalDateTime getLeftAt() {
        return leftAt;
    }

    public void setLeftAt(LocalDateTime leftAt) {
        this.leftAt = leftAt;
    }

    public LocalDateTime getCreatedAt() {
        return createdAt;
    }

    public LocalDateTime getUpdatedAt() {
        return updatedAt;
    }

    public boolean isOwner() {
        return "OWNER".equalsIgnoreCase(role);
    }

    public boolean isActiveMember() {
        return leftAt == null;
    }
}

