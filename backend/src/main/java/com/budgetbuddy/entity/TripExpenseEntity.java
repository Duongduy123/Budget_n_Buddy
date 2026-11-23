package com.budgetbuddy.entity;

import jakarta.persistence.*;
import java.time.LocalDateTime;
import java.util.LinkedHashSet;
import java.util.Set;

/**
 * A shared expense inside a trip (table trip_expenses, Flyway V7).
 * - payerUserId: member who actually paid.
 * - splitMemberIds: members who share the cost (table trip_expense_splits); empty = everyone.
 * - receiptImageBase64: optional receipt photo (base64 text).
 * expenseDate is stored UTC-normalized like every other timestamp in the schema.
 */
@Entity
@Table(name = "trip_expenses")
public class TripExpenseEntity {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Integer id;

    @Column(name = "trip_id", nullable = false)
    private Integer tripId;

    @Column(name = "title", nullable = false)
    private String title;

    @Column(name = "amount", nullable = false)
    private Long amount;

    @Column(name = "category", nullable = false)
    private String category = "other";

    @Column(name = "payer_user_id", nullable = false)
    private Integer payerUserId;

    @Column(name = "created_by", nullable = false)
    private Integer createdBy;

    @Column(name = "expense_date", nullable = false)
    private LocalDateTime expenseDate;

    @Column(name = "receipt_image_base64", columnDefinition = "TEXT")
    private String receiptImageBase64;

    @ElementCollection(fetch = FetchType.EAGER)
    @CollectionTable(name = "trip_expense_splits", joinColumns = @JoinColumn(name = "expense_id"))
    @Column(name = "user_id", nullable = false)
    private Set<Integer> splitMemberIds = new LinkedHashSet<>();

    @Column(name = "created_at", insertable = false, updatable = false)
    private LocalDateTime createdAt;

    @Column(name = "updated_at", insertable = false, updatable = false)
    private LocalDateTime updatedAt;

    public TripExpenseEntity() {}

    public Integer getId() { return id; }
    public void setId(Integer id) { this.id = id; }
    public Integer getTripId() { return tripId; }
    public void setTripId(Integer tripId) { this.tripId = tripId; }
    public String getTitle() { return title; }
    public void setTitle(String title) { this.title = title; }
    public Long getAmount() { return amount; }
    public void setAmount(Long amount) { this.amount = amount; }
    public String getCategory() { return category; }
    public void setCategory(String category) { this.category = category; }
    public Integer getPayerUserId() { return payerUserId; }
    public void setPayerUserId(Integer payerUserId) { this.payerUserId = payerUserId; }
    public Integer getCreatedBy() { return createdBy; }
    public void setCreatedBy(Integer createdBy) { this.createdBy = createdBy; }
    public LocalDateTime getExpenseDate() { return expenseDate; }
    public void setExpenseDate(LocalDateTime expenseDate) { this.expenseDate = expenseDate; }
    public String getReceiptImageBase64() { return receiptImageBase64; }
    public void setReceiptImageBase64(String receiptImageBase64) { this.receiptImageBase64 = receiptImageBase64; }
    public Set<Integer> getSplitMemberIds() { return splitMemberIds; }
    public void setSplitMemberIds(Set<Integer> splitMemberIds) { this.splitMemberIds = splitMemberIds; }
    public LocalDateTime getCreatedAt() { return createdAt; }
    public LocalDateTime getUpdatedAt() { return updatedAt; }
}
