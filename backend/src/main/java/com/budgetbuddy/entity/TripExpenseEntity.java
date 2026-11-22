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

    private String category; // e.g., 'dining', 'hotel', 'transport', 'activity', 'shopping', 'other'

    @Column(nullable = false)
    private String payerUserId;

    @Column(nullable = false)
    private String payerName;

    @Column(length = 2000)
    private String splitMembersJson; // JSON array of userIds who share this expense

    @Lob
    @Column(name = "receipt_image_base64")
    private String receiptImageBase64; // base64 string or image url

    @Column(nullable = false)
    private LocalDateTime date;

    public TripExpenseEntity() {}

    public TripExpenseEntity(String id, TripEntity trip, String title, Long amount, String category, String payerUserId, String payerName, String splitMembersJson, String receiptImageBase64, LocalDateTime date) {
        this.id = id;
        this.trip = trip;
        this.title = title;
        this.amount = amount;
        this.category = category;
        this.payerUserId = payerUserId;
        this.payerName = payerName;
        this.splitMembersJson = splitMembersJson;
        this.receiptImageBase64 = receiptImageBase64;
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

    public String getCategory() { return category; }
    public void setCategory(String category) { this.category = category; }

    public String getPayerUserId() { return payerUserId; }
    public void setPayerUserId(String payerUserId) { this.payerUserId = payerUserId; }

    public String getPayerName() { return payerName; }
    public void setPayerName(String payerName) { this.payerName = payerName; }

    public String getSplitMembersJson() { return splitMembersJson; }
    public void setSplitMembersJson(String splitMembersJson) { this.splitMembersJson = splitMembersJson; }

    public String getReceiptImageBase64() { return receiptImageBase64; }
    public void setReceiptImageBase64(String receiptImageBase64) { this.receiptImageBase64 = receiptImageBase64; }

    public LocalDateTime getDate() { return date; }
    public void setDate(LocalDateTime date) { this.date = date; }
}
