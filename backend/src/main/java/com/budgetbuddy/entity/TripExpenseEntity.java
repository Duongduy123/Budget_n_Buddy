package com.budgetbuddy.entity;

import jakarta.persistence.*;
import java.time.LocalDateTime;

@Entity
@Table(name = "trip_expenses")
public class TripExpenseEntity {

    @Id
    private String id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "trip_id", nullable = false)
    private TripEntity trip;

    @Column(nullable = false)
    private String title;

    @Column(nullable = false)
    private Long amount; // in VND

    @Column(nullable = false)
    private String payerUserId;

    @Column(nullable = false)
    private String payerName;

    @Column(length = 2000)
    private String splitMembersJson; // JSON array of userIds who share this expense

    @Column(nullable = false)
    private LocalDateTime date;

    public TripExpenseEntity() {}

    public TripExpenseEntity(String id, TripEntity trip, String title, Long amount, String payerUserId, String payerName, String splitMembersJson, LocalDateTime date) {
        this.id = id;
        this.trip = trip;
        this.title = title;
        this.amount = amount;
        this.payerUserId = payerUserId;
        this.payerName = payerName;
        this.splitMembersJson = splitMembersJson;
        this.date = date;
    }

    public String getId() { return id; }
    public void setId(String id) { this.id = id; }

    public TripEntity getTrip() { return trip; }
    public void setTrip(TripEntity trip) { this.trip = trip; }

    public String getTitle() { return title; }
    public void setTitle(String title) { this.title = title; }

    public Long getAmount() { return amount; }
    public void setAmount(Long amount) { this.amount = amount; }

    public String getPayerUserId() { return payerUserId; }
    public void setPayerUserId(String payerUserId) { this.payerUserId = payerUserId; }

    public String getPayerName() { return payerName; }
    public void setPayerName(String payerName) { this.payerName = payerName; }

    public String getSplitMembersJson() { return splitMembersJson; }
    public void setSplitMembersJson(String splitMembersJson) { this.splitMembersJson = splitMembersJson; }

    public LocalDateTime getDate() { return date; }
    public void setDate(LocalDateTime date) { this.date = date; }
}
