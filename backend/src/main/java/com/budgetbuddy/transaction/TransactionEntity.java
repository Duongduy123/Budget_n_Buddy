package com.budgetbuddy.transaction;

import jakarta.persistence.*;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Map;
import com.fasterxml.jackson.annotation.JsonIgnore;

/**
 * Transaction JPA entity aligned with PostgreSQL 16 V1 schema (transactions table).
 *
 * Persistence Columns:
 * - id: INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY
 * - user_id: INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE
 * - category_id: INTEGER NOT NULL REFERENCES categories(id) ON DELETE RESTRICT
 * - amount: BIGINT NOT NULL (Constraint: amount > 0)
 * - date: TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL (Occurred-at time)
 * - note: TEXT NULL
 * - input_source: VARCHAR(32) NOT NULL DEFAULT 'MANUAL' (Constraint: MANUAL or AI)
 * - trip_id: INTEGER NULL REFERENCES trips(id) ON DELETE SET NULL
 * - created_at: TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL (DB trigger authoritative)
 * - updated_at: TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL (DB trigger authoritative)
 *
 * Transient Compatibility Fields:
 * - title, paymentMethod: Kept as @Transient in-memory fields so existing frontend
 *   JSON payloads and DTOs continue to be received and returned without schema error.
 */
@Entity
@org.hibernate.annotations.SQLRestriction("deleted_at IS NULL")
@Table(name = "transactions")
public class TransactionEntity {
    @Column(name = "deleted_at")
    private LocalDateTime deletedAt;
    @Column(name = "deleted_by_user_id")
    private Integer deletedByUserId;
    @Column(name = "deletion_reason")
    private String deletionReason;
    public void markDeleted(int actor) {
        deletedAt = LocalDateTime.now(java.time.ZoneOffset.UTC);
        deletedByUserId = actor;
        deletionReason = "USER_CANCELLED";
    }

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Integer id;

    @Column(name = "user_id", nullable = false)
    private Integer userId;

    @Column(name = "category_id", nullable = false)
    private Integer categoryId;

    @Column(name = "amount", nullable = false)
    private Long amount;

    @Column(name = "date", nullable = false)
    private LocalDateTime date;

    @Column(name = "note")
    private String note;

    @Column(name = "input_source", nullable = false)
    private String inputSource = "MANUAL";

    @Column(name = "trip_id")
    private Integer tripId;

    @Column(name = "wallet_id")
    private Integer walletId;

    @Column(name = "paid_by_user_id")
    private Integer paidByUserId;

    @Column(name = "title")
    private String title;

    @Column(name = "payment_method")
    private String paymentMethod;

    @Column(name = "created_at", insertable = false, updatable = false)
    private LocalDateTime createdAt;

    @Column(name = "updated_at", insertable = false, updatable = false)
    private LocalDateTime updatedAt;

    @Transient private String splitMode;
    @Transient private List<Integer> participantUserIds;
    @Transient private Map<Integer, Long> splitAmounts;
    @Transient private boolean walletSpecified;
    @Transient private boolean tripSpecified;

    public String getSplitMode() { return splitMode; }
    public void setSplitMode(String value) { splitMode = value; }
    public List<Integer> getParticipantUserIds() { return participantUserIds; }
    public void setParticipantUserIds(List<Integer> value) { participantUserIds = value; }
    public Map<Integer, Long> getSplitAmounts() { return splitAmounts; }
    public void setSplitAmounts(Map<Integer, Long> value) { splitAmounts = value; }
    @JsonIgnore public boolean isWalletSpecified() { return walletSpecified; }
    @JsonIgnore public boolean isTripSpecified() { return tripSpecified; }

    public TransactionEntity() {}

    public TransactionEntity(Integer userId, Integer categoryId, Long amount, LocalDateTime date) {
        if (userId == null) {
            throw new IllegalArgumentException("userId cannot be null");
        }
        if (categoryId == null) {
            throw new IllegalArgumentException("categoryId cannot be null");
        }
        this.userId = userId;
        this.categoryId = categoryId;
        this.amount = amount;
        this.date = date != null ? date : java.time.Instant.now().atZone(java.time.ZoneOffset.UTC).toLocalDateTime();
        this.inputSource = "MANUAL";
    }

    public TransactionEntity(Integer userId, Integer categoryId, Long amount, LocalDateTime date, String note, String inputSource, Integer tripId) {
        if (userId == null) {
            throw new IllegalArgumentException("userId cannot be null");
        }
        if (categoryId == null) {
            throw new IllegalArgumentException("categoryId cannot be null");
        }
        this.userId = userId;
        this.categoryId = categoryId;
        this.amount = amount;
        this.date = date != null ? date : java.time.Instant.now().atZone(java.time.ZoneOffset.UTC).toLocalDateTime();
        this.note = note;
        this.inputSource = inputSource != null ? inputSource : "MANUAL";
        this.tripId = tripId;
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

    public Integer getCategoryId() {
        return categoryId;
    }

    public void setCategoryId(Integer categoryId) {
        this.categoryId = categoryId;
    }

    public Long getAmount() {
        return amount;
    }

    public void setAmount(Long amount) {
        this.amount = amount;
    }

    public LocalDateTime getDate() {
        return date;
    }

    public void setDate(LocalDateTime date) {
        this.date = date;
    }

    public String getNote() {
        return note;
    }

    public void setNote(String note) {
        this.note = note;
    }

    public String getInputSource() {
        return inputSource;
    }

    public void setInputSource(String inputSource) {
        this.inputSource = inputSource != null ? inputSource : "MANUAL";
    }

    public Integer getTripId() {
        return tripId;
    }

    public void setTripId(Integer tripId) {
        this.tripId = tripId;
        this.tripSpecified = true;
    }

    public Integer getWalletId() {
        return walletId;
    }

    public void setWalletId(Integer walletId) {
        this.walletId = walletId;
        this.walletSpecified = true;
    }

    public Integer getPaidByUserId() {
        return paidByUserId;
    }

    public void setPaidByUserId(Integer paidByUserId) {
        this.paidByUserId = paidByUserId;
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

    @Column(name = "group_budget_id")
    private Integer groupBudgetId;
    @Transient
    @com.fasterxml.jackson.annotation.JsonIgnore
    private boolean groupBudgetSpecified;
    public Integer getGroupBudgetId() { return groupBudgetId; }
    public void setGroupBudgetId(Integer id) { groupBudgetId=id; groupBudgetSpecified=true; }
    @com.fasterxml.jackson.annotation.JsonIgnore
    public boolean isGroupBudgetSpecified() { return groupBudgetSpecified; }

    public String getTitle() {
        return title;
    }

    public void setTitle(String title) {
        this.title = title;
    }

    public String getPaymentMethod() {
        return paymentMethod;
    }

    public void setPaymentMethod(String paymentMethod) {
        this.paymentMethod = paymentMethod;
    }
}
