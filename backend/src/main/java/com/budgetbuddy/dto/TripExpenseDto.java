package com.budgetbuddy.dto;

import com.budgetbuddy.entity.TripExpenseEntity;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;

public class TripExpenseDto {
    private Integer id;
    private Integer tripId;
    private String title;
    private Long amount;
    private String category;
    private Integer payerUserId;
    private String payerName;
    private Integer createdBy;
    private List<Integer> splitMembers = new ArrayList<>();
    private String receiptImageBase64;
    /** ISO-8601 instant (UTC, with trailing Z). */
    private String date;

    public TripExpenseDto() {}

    public static TripExpenseDto fromEntity(TripExpenseEntity e, Map<Integer, String> userNames) {
        TripExpenseDto dto = new TripExpenseDto();
        dto.id = e.getId();
        dto.tripId = e.getTripId();
        dto.title = e.getTitle();
        dto.amount = e.getAmount();
        dto.category = e.getCategory();
        dto.payerUserId = e.getPayerUserId();
        dto.payerName = userNames != null ? userNames.get(e.getPayerUserId()) : null;
        dto.createdBy = e.getCreatedBy();
        dto.splitMembers = new ArrayList<>(e.getSplitMemberIds());
        dto.receiptImageBase64 = e.getReceiptImageBase64();
        dto.date = e.getExpenseDate() != null ? e.getExpenseDate().toString() + "Z" : null;
        return dto;
    }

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
    public String getPayerName() { return payerName; }
    public void setPayerName(String payerName) { this.payerName = payerName; }
    public Integer getCreatedBy() { return createdBy; }
    public void setCreatedBy(Integer createdBy) { this.createdBy = createdBy; }
    public List<Integer> getSplitMembers() { return splitMembers; }
    public void setSplitMembers(List<Integer> splitMembers) { this.splitMembers = splitMembers; }
    public String getReceiptImageBase64() { return receiptImageBase64; }
    public void setReceiptImageBase64(String receiptImageBase64) { this.receiptImageBase64 = receiptImageBase64; }
    public String getDate() { return date; }
    public void setDate(String date) { this.date = date; }
}
