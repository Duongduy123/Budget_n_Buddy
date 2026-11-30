package com.budgetbuddy.event;

import jakarta.persistence.*;
import java.time.LocalDateTime;

@Entity
@Table(name = "event_expense_splits")
@org.hibernate.annotations.SQLRestriction("retired_at IS NULL")
public class EventExpenseSplitEntity {

    @Column(name = "retired_at")
    private LocalDateTime retiredAt;
    public void retire() { retiredAt = LocalDateTime.now(java.time.ZoneOffset.UTC); }

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Integer id;

    @Column(name = "transaction_id", nullable = false)
    private Integer transactionId;

    @Column(name = "trip_id")
    private Integer tripId;
    @Column(name="group_budget_id",nullable=false) private Integer groupBudgetId;
    public Integer getGroupBudgetId(){return groupBudgetId;}
    public void setGroupBudgetId(Integer id){groupBudgetId=id;}

    @Column(name = "user_id", nullable = false)
    private Integer userId;

    @Column(name = "share_amount", nullable = false)
    private Long shareAmount;

    @Column(name = "is_settled", nullable = false)
    private boolean settled = false;

    @Column(name = "legacy_settled", nullable = false)
    private boolean legacySettled;

    public boolean isLegacySettled() { return legacySettled; }
    public void setLegacySettled(boolean value) { legacySettled = value; }

    @Column(name = "settled_at")
    private LocalDateTime settledAt;

    @Column(name = "created_at", insertable = false, updatable = false)
    private LocalDateTime createdAt;

    @Column(name = "updated_at", insertable = false, updatable = false)
    private LocalDateTime updatedAt;

    public EventExpenseSplitEntity() {}

    public EventExpenseSplitEntity(Integer transactionId, Integer tripId, Integer userId, Long shareAmount) {
        this.transactionId = transactionId;
        this.tripId = tripId;
        this.userId = userId;
        this.shareAmount = shareAmount;
    }

    public Integer getId() { return id; }
    public void setId(Integer id) { this.id = id; }

    public Integer getTransactionId() { return transactionId; }
    public void setTransactionId(Integer transactionId) { this.transactionId = transactionId; }

    public Integer getTripId() { return tripId; }
    public void setTripId(Integer tripId) { this.tripId = tripId; }

    public Integer getUserId() { return userId; }
    public void setUserId(Integer userId) { this.userId = userId; }

    public Long getShareAmount() { return shareAmount; }
    public void setShareAmount(Long shareAmount) { this.shareAmount = shareAmount; }

    public boolean isSettled() { return settled; }
    public void setSettled(boolean settled) { this.settled = settled; }

    public LocalDateTime getSettledAt() { return settledAt; }
    public void setSettledAt(LocalDateTime settledAt) { this.settledAt = settledAt; }
}

