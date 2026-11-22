package com.budgetbuddy.dto;

import java.util.List;

public class TripExpenseDto {
    private String id;
    private String tripId;
    private String title;
    private Long amount;
    private String category;
    private String payerUserId;
    private String payerName;
    private List<String> splitMembers;
    private String receiptImageBase64;
    private String date;

    public TripExpenseDto() {}

    public String getId() { return id; }
    public void setId(String id) { this.id = id; }
    public String getTripId() { return tripId; }
    public void setTripId(String tripId) { this.tripId = tripId; }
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
    public List<String> getSplitMembers() { return splitMembers; }
    public void setSplitMembers(List<String> splitMembers) { this.splitMembers = splitMembers; }
    public String getReceiptImageBase64() { return receiptImageBase64; }
    public void setReceiptImageBase64(String receiptImageBase64) { this.receiptImageBase64 = receiptImageBase64; }
    public String getDate() { return date; }
    public void setDate(String date) { this.date = date; }
}
