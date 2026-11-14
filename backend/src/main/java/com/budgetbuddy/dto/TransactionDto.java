package com.budgetbuddy.dto;

import com.budgetbuddy.entity.TransactionEntity;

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
    private LocalDateTime createdAt;
    private LocalDateTime updatedAt;

    public TransactionDto() {}

    public TransactionDto(Integer id, Integer userId, Integer categoryId, Long amount, LocalDateTime date, String note, String inputSource, Integer tripId, LocalDateTime createdAt, LocalDateTime updatedAt) {
        this.id = id;
        this.userId = userId;
        this.categoryId = categoryId;
        this.amount = amount;
        this.date = date;
        this.note = note;
        this.inputSource = inputSource;
        this.tripId = tripId;
        this.createdAt = createdAt;
        this.updatedAt = updatedAt;
    }

    public static TransactionDto fromEntity(TransactionEntity entity) {
        if (entity == null) return null;
        return new TransactionDto(
                entity.getId(),
                entity.getUserId(),
                entity.getCategoryId(),
                entity.getAmount(),
                entity.getDate(),
                entity.getNote(),
                entity.getInputSource(),
                entity.getTripId(),
                entity.getCreatedAt(),
                entity.getUpdatedAt()
        );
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
        this.inputSource = inputSource;
    }

    public Integer getTripId() {
        return tripId;
    }

    public void setTripId(Integer tripId) {
        this.tripId = tripId;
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

