package com.budgetbuddy.event.dto;

import com.budgetbuddy.event.TripEntity;
import com.fasterxml.jackson.annotation.JsonFormat;

import java.time.LocalDate;
import java.time.LocalDateTime;

public class TripDto {

    private Integer id;
    private String name;
    private Integer createdBy;

    @JsonFormat(pattern = "yyyy-MM-dd")
    private LocalDate startDate;

    @JsonFormat(pattern = "yyyy-MM-dd")
    private LocalDate endDate;

    private Integer groupBudgetId;
    private Integer groupId;

    public Integer getGroupId() { return groupId; }
    public void setGroupId(Integer groupId) { this.groupId = groupId; }
    private Long totalLimit;
    private java.util.List<TripMemberDto> members;
    private LocalDateTime createdAt;
    private LocalDateTime updatedAt;

    public TripDto() {}

    public TripDto(Integer id, String name, Integer createdBy, LocalDate startDate, LocalDate endDate, Integer groupBudgetId, LocalDateTime createdAt, LocalDateTime updatedAt) {
        this.id = id;
        this.name = name;
        this.createdBy = createdBy;
        this.startDate = startDate;
        this.endDate = endDate;
        this.groupBudgetId = groupBudgetId;
        this.createdAt = createdAt;
        this.updatedAt = updatedAt;
    }

    public TripDto(Integer id, String name, Integer createdBy, LocalDate startDate, LocalDate endDate, Integer groupBudgetId, Long totalLimit, java.util.List<TripMemberDto> members, LocalDateTime createdAt, LocalDateTime updatedAt) {
        this.id = id;
        this.name = name;
        this.createdBy = createdBy;
        this.startDate = startDate;
        this.endDate = endDate;
        this.groupBudgetId = groupBudgetId;
        this.totalLimit = totalLimit;
        this.members = members;
        this.createdAt = createdAt;
        this.updatedAt = updatedAt;
    }

    public static TripDto fromEntity(TripEntity entity) {
        if (entity == null) return null;
        TripDto dto = new TripDto(
                entity.getId(),
                entity.getName(),
                entity.getCreatedBy(),
                entity.getStartDate(),
                entity.getEndDate(),
                entity.getGroupBudgetId(),
                entity.getCreatedAt(),
                entity.getUpdatedAt()
        );
        dto.setGroupId(entity.getFriendGroupId());
        return dto;
    }

    public Long getTotalLimit() {
        return totalLimit;
    }

    public void setTotalLimit(Long totalLimit) {
        this.totalLimit = totalLimit;
    }

    public java.util.List<TripMemberDto> getMembers() {
        return members;
    }

    public void setMembers(java.util.List<TripMemberDto> members) {
        this.members = members;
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

    public Integer getCreatedBy() {
        return createdBy;
    }

    public void setCreatedBy(Integer createdBy) {
        this.createdBy = createdBy;
    }

    public LocalDate getStartDate() {
        return startDate;
    }

    public void setStartDate(LocalDate startDate) {
        this.startDate = startDate;
    }

    public LocalDate getEndDate() {
        return endDate;
    }

    public void setEndDate(LocalDate endDate) {
        this.endDate = endDate;
    }

    public Integer getGroupBudgetId() {
        return groupBudgetId;
    }

    public void setGroupBudgetId(Integer groupBudgetId) {
        this.groupBudgetId = groupBudgetId;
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

