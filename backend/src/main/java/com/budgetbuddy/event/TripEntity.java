package com.budgetbuddy.event;

import jakarta.persistence.*;
import java.time.LocalDate;
import java.time.LocalDateTime;

/**
 * JPA entity representing trips table in PostgreSQL 16 V1 schema.
 *
 * Persistence Columns:
 * - id: INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY
 * - name: VARCHAR(255) NOT NULL (Constraint: TRIM(name) <> '')
 * - created_by: INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE
 * - start_date: DATE NOT NULL
 * - end_date: DATE NOT NULL (Constraint: end_date >= start_date)
 * - group_budget_id: INTEGER NOT NULL UNIQUE REFERENCES group_budgets(id) ON DELETE CASCADE
 * - created_at: TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL (DB trigger authoritative)
 * - updated_at: TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL (DB trigger authoritative)
 */
@Entity
@org.hibernate.annotations.SQLRestriction("archived_at IS NULL")
@Table(name = "trips")
public class TripEntity {
    @Column(name = "archived_at")
    private LocalDateTime archivedAt;
    public void archive() { archivedAt = LocalDateTime.now(java.time.ZoneOffset.UTC); }

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Integer id;

    @Column(name = "name", nullable = false)
    private String name;

    @Column(name = "created_by", nullable = false)
    private Integer createdBy;

    @Column(name = "start_date", nullable = false)
    private LocalDate startDate;

    @Column(name = "end_date", nullable = false)
    private LocalDate endDate;

    @Column(name = "group_budget_id", nullable = false, unique = true)
    private Integer groupBudgetId;

    /** Optional parent friend group (friend_groups.id). Null for events that belong to no group. */
    @Column(name = "friend_group_id")
    private Integer friendGroupId;

    public Integer getFriendGroupId() { return friendGroupId; }
    public void setFriendGroupId(Integer friendGroupId) { this.friendGroupId = friendGroupId; }

    @Column(name = "created_at", insertable = false, updatable = false)
    private LocalDateTime createdAt;

    @Column(name = "updated_at", insertable = false, updatable = false)
    private LocalDateTime updatedAt;

    public TripEntity() {}

    public TripEntity(String name, Integer createdBy, LocalDate startDate, LocalDate endDate, Integer groupBudgetId) {
        this.name = name;
        this.createdBy = createdBy;
        this.startDate = startDate;
        this.endDate = endDate;
        this.groupBudgetId = groupBudgetId;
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

    public Integer getCreatedBy() {
        return createdBy;
    }

    public void setCreatedBy(Integer createdBy) {
        this.createdBy = createdBy;
    }

    public LocalDate getStartDate() {
        return startDate;
    }

    public void setStartDate(LocalDate startDate) {
        this.startDate = startDate;
    }

    public LocalDate getEndDate() {
        return endDate;
    }

    public void setEndDate(LocalDate endDate) {
        this.endDate = endDate;
    }

    public Integer getGroupBudgetId() {
        return groupBudgetId;
    }

    public void setGroupBudgetId(Integer groupBudgetId) {
        this.groupBudgetId = groupBudgetId;
    }

    public LocalDateTime getCreatedAt() {
        return createdAt;
    }

    public LocalDateTime getUpdatedAt() {
        return updatedAt;
    }
}

