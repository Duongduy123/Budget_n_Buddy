package com.budgetbuddy.transaction.dto;

import com.budgetbuddy.transaction.TransactionEntity;

import java.time.LocalDateTime;

public class TransactionDto {

    private Integer id;
    private Integer userId;
    private Integer categoryId;
    private Long amount;
    private LocalDateTime date;
    private String note;
    private String inputSource;
    private Integer tripId;
    private Integer walletId;
    private Integer paidByUserId;
    private String title;
    private String paymentMethod;
    private LocalDateTime createdAt;
    private LocalDateTime updatedAt;

    public TransactionDto() {}

    public TransactionDto(Integer id, Integer userId, Integer categoryId, Long amount, LocalDateTime date, String note, String inputSource, Integer tripId, LocalDateTime createdAt, LocalDateTime updatedAt) {
        this(id, userId, categoryId, amount, date, note, inputSource, tripId, null, null, null, null, createdAt, updatedAt);
    }

    public TransactionDto(Integer id, Integer userId, Integer categoryId, Long amount, LocalDateTime date, String note, String inputSource, Integer tripId, Integer walletId, Integer paidByUserId, String title, String paymentMethod, LocalDateTime createdAt, LocalDateTime updatedAt) {
        this.id = id;
        this.userId = userId;
        this.categoryId = categoryId;
        this.amount = amount;
        this.date = date;
        this.note = note;
        this.inputSource = inputSource;
        this.tripId = tripId;
        this.walletId = walletId;
        this.paidByUserId = paidByUserId;
        this.title = title;
        this.paymentMethod = paymentMethod;
        this.createdAt = createdAt;
        this.updatedAt = updatedAt;
    }

    public static TransactionDto fromEntity(TransactionEntity entity) {
        if (entity == null) return null;
        TransactionDto dto = new TransactionDto(
                entity.getId(),
                entity.getUserId(),
                entity.getCategoryId(),
                entity.getAmount(),
                entity.getDate(),
                entity.getNote(),
                entity.getInputSource(),
                entity.getTripId(),
                entity.getWalletId(),
                entity.getPaidByUserId(),
                entity.getTitle(),
                entity.getPaymentMethod(),
                entity.getCreatedAt(),
                entity.getUpdatedAt()
        );
        dto.setGroupBudgetId(entity.getGroupBudgetId());
        return dto;
    }

    private Integer groupBudgetId;
    public Integer getGroupBudgetId(){return groupBudgetId;}
    public void setGroupBudgetId(Integer id){groupBudgetId=id;}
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
        this.inputSource = inputSource;
    }

    public Integer getTripId() {
        return tripId;
    }

    public void setTripId(Integer tripId) {
        this.tripId = tripId;
    }

    public Integer getWalletId() {
        return walletId;
    }

    public void setWalletId(Integer walletId) {
        this.walletId = walletId;
    }

    public Integer getPaidByUserId() {
        return paidByUserId;
    }

    public void setPaidByUserId(Integer paidByUserId) {
        this.paidByUserId = paidByUserId;
    }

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
}

