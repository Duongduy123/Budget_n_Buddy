package com.budgetbuddy.auth;

import jakarta.persistence.*;
import java.time.LocalDateTime;

/**
 * User JPA entity aligned with PostgreSQL 16 V1 schema (users table).
 *
 * Persistence Columns:
 * - id: INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY
 * - name: VARCHAR(255) NOT NULL
 * - email: VARCHAR(255) NOT NULL (Unique via DB index idx_users_email_unique)
 * - password_hash: VARCHAR(255) NOT NULL
 * - created_at: TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL (DB trigger authoritative)
 * - updated_at: TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL (DB trigger authoritative)
 *
 * Transient Compatibility Fields:
 * - currency, avatarUrl, notificationsEnabled, budgetAlertsEnabled are preserved
 *   in-memory as @Transient fields to maintain 100% API contract compatibility
 *   with the Flutter frontend and existing DTOs.
 */
@Entity
@org.hibernate.annotations.DynamicUpdate
@Table(name = "users")
public class UserEntity {
    @Column(name = "deleted_at")
    private LocalDateTime deletedAt;
    public LocalDateTime getDeletedAt() { return deletedAt; }
    public void setDeletedAt(LocalDateTime value) { deletedAt = value; }

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Integer id;

    @Column(name = "name", nullable = false)
    private String name;

    @Column(name = "email", nullable = false)
    private String email;

    @Column(name = "password_hash", nullable = false)
    private String passwordHash;

    @Column(name = "created_at", insertable = false, updatable = false)
    private LocalDateTime createdAt;

    @Column(name = "updated_at", insertable = false, updatable = false)
    private LocalDateTime updatedAt;

    // ── Profile preference columns (added in V7 migration) ───────────────────
    @Column(name = "currency", nullable = false)
    private String currency = "VND";

    @Column(name = "avatar_url")
    private String avatarUrl;

    /** Server-generated Cloudinary public id of the avatar uploaded through the avatar endpoint (V20). Never exposed in DTOs. */
    @Column(name = "avatar_public_id")
    private String avatarPublicId;

    @Column(name = "notifications_enabled", nullable = false)
    private boolean notificationsEnabled = true;

    @Column(name = "budget_alerts_enabled", nullable = false)
    private boolean budgetAlertsEnabled = true;

    public UserEntity() {}

    public UserEntity(String name, String email, String passwordHash) {
        this.name = name;
        this.email = email;
        this.passwordHash = passwordHash;
    }

    public UserEntity(Integer id, String name, String email, String passwordHash) {
        this.id = id;
        this.name = name;
        this.email = email;
        this.passwordHash = passwordHash;
    }

    public UserEntity(Integer id, String name, String email, String passwordHash, String currency, String avatarUrl, boolean notificationsEnabled, boolean budgetAlertsEnabled) {
        this.id = id;
        this.name = name;
        this.email = email;
        this.passwordHash = passwordHash;
        this.currency = currency != null ? currency : "VND";
        this.avatarUrl = avatarUrl;
        this.notificationsEnabled = notificationsEnabled;
        this.budgetAlertsEnabled = budgetAlertsEnabled;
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

    public String getEmail() {
        return email;
    }

    public void setEmail(String email) {
        this.email = email;
    }

    public String getPasswordHash() {
        return passwordHash;
    }

    public void setPasswordHash(String passwordHash) {
        this.passwordHash = passwordHash;
    }

    // Backwards-compatible alias for authentication services
    public String getPassword() {
        return passwordHash;
    }

    public void setPassword(String password) {
        this.passwordHash = password;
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

    public String getCurrency() {
        return currency;
    }

    public void setCurrency(String currency) {
        this.currency = currency;
    }

    public String getAvatarUrl() {
        return avatarUrl;
    }

    public void setAvatarUrl(String avatarUrl) {
        this.avatarUrl = avatarUrl;
    }

    public String getAvatarPublicId() {
        return avatarPublicId;
    }

    public void setAvatarPublicId(String avatarPublicId) {
        this.avatarPublicId = avatarPublicId;
    }

    public boolean isNotificationsEnabled() {
        return notificationsEnabled;
    }

    public void setNotificationsEnabled(boolean notificationsEnabled) {
        this.notificationsEnabled = notificationsEnabled;
    }

    public boolean isBudgetAlertsEnabled() {
        return budgetAlertsEnabled;
    }

    public void setBudgetAlertsEnabled(boolean budgetAlertsEnabled) {
        this.budgetAlertsEnabled = budgetAlertsEnabled;
    }
}
