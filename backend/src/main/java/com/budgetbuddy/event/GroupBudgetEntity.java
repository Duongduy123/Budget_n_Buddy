package com.budgetbuddy.event;

import jakarta.persistence.*;
import java.time.LocalDateTime;

/**
 * JPA entity representing group_budgets table in PostgreSQL 16 V1 schema.
 *
 * Persistence Columns:
 * - id: INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY
 * - owner_id: INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE
 * - total_limit: BIGINT NULL (Constraint: total_limit IS NULL OR total_limit > 0)
 * - created_at: TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL (DB trigger authoritative)
 * - updated_at: TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL (DB trigger authoritative)
 *
 * Business semantics:
 * - total_limit == null represents tracking-only mode (no overrun forecast alerts).
 * - total_limit > 0 represents budgeted trip mode.
 */
@Entity
@org.hibernate.annotations.SQLRestriction("archived_at IS NULL")
@Table(name = "group_budgets")
public class GroupBudgetEntity {
    @Column(name = "archived_at")
    private java.time.LocalDateTime archivedAt;
    public void archive() { archivedAt = java.time.LocalDateTime.now(java.time.ZoneOffset.UTC); }

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Integer id;

    @Column(name = "owner_id", nullable = false)
    private Integer ownerId;

    @Column(nullable = false, length = 255)
    private String name;
    @Column(nullable = false, length = 32)
    private String tag;
    public String getName() { return name; }
    public void setName(String name) { this.name = validateName(name); }
    public String getTag() { return tag; }
    public void setTag(String tag) { this.tag = GroupBudgetTag.valueOf(tag).name(); }
    public static String validateName(String name) {
        if (name == null || name.trim().isEmpty() || name.trim().length() > 255)
            throw new IllegalArgumentException("Group name must contain 1..255 characters");
        return name.trim();
    }


    @Column(name = "total_limit")
    private Long totalLimit;

    @Column(name = "created_at", insertable = false, updatable = false)
    private LocalDateTime createdAt;

    @Column(name = "updated_at", insertable = false, updatable = false)
    private LocalDateTime updatedAt;

    public GroupBudgetEntity() {}

    public GroupBudgetEntity(Integer ownerId, Long totalLimit) {
        this.ownerId = ownerId;
        this.totalLimit = totalLimit;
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

    public LocalDateTime getUpdatedAt() {
        return updatedAt;
    }

    public boolean isTrackingOnly() {
        return totalLimit == null;
    }
}

