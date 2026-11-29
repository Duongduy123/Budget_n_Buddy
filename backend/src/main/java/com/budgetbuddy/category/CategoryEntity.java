package com.budgetbuddy.category;

import jakarta.persistence.*;
import java.time.LocalDateTime;

/**
 * Category JPA entity aligned with PostgreSQL 16 V1 schema (categories table).
 *
 * Persistence Columns:
 * - id: INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY
 * - user_id: INTEGER NULL (NULL = System default category; NOT NULL = User-owned category)
 * - name: VARCHAR(255) NOT NULL
 * - is_active: BOOLEAN NOT NULL DEFAULT TRUE
 * - created_at: TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL (DB trigger authoritative)
 * - updated_at: TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL (DB trigger authoritative)
 *
 * Transient Compatibility Fields:
 * - icon, color are kept as @Transient in-memory fields so existing code and UI mapping continue
 *   to function without violating the V1 schema.
 */
@Entity
@Table(name = "categories")
public class CategoryEntity {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Integer id;

    @Column(name = "user_id")
    private Integer userId;

    @Column(name = "name", nullable = false)
    private String name;

    @Column(name = "is_active", nullable = false)
    private boolean isActive = true;

    @Column(name = "created_at", insertable = false, updatable = false)
    private LocalDateTime createdAt;

    @Column(name = "updated_at", insertable = false, updatable = false)
    private LocalDateTime updatedAt;

    // ── Transient compatibility fields (NOT mapped to SQL columns) ───────────
    @Transient
    private String icon;

    @Transient
    private String color;

    public CategoryEntity() {}

    /**
     * Constructor for system-default category (userId = null)
     */
    public CategoryEntity(String name, boolean isActive) {
        this.name = name;
        this.isActive = isActive;
    }

    /**
     * Constructor for user-owned category
     */
    public CategoryEntity(Integer userId, String name, boolean isActive) {
        this.userId = userId;
        this.name = name;
        this.isActive = isActive;
    }

    /**
     * Legacy compatibility constructor (accepts icon/color as transient metadata)
     */
    public CategoryEntity(Integer id, Integer userId, String name, String icon, String color, boolean isActive) {
        this.id = id;
        this.userId = userId;
        this.name = name;
        this.icon = icon;
        this.color = color;
        this.isActive = isActive;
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

    public boolean isSystemDefault() {
        return this.userId == null;
    }

    public String getName() {
        return name;
    }

    public void setName(String name) {
        this.name = name;
    }

    public boolean isActive() {
        return isActive;
    }

    public void setActive(boolean active) {
        this.isActive = active;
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

    public String getIcon() {
        return icon;
    }

    public void setIcon(String icon) {
        this.icon = icon;
    }

    public String getColor() {
        return color;
    }

    public void setColor(String color) {
        this.color = color;
    }
}
