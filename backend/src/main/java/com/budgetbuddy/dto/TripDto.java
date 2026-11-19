package com.budgetbuddy.dto;

import java.util.List;

public class TripDto {
    private String id;
    private String name;
    private String ownerId;
    private String startDate;
    private String endDate;
    private Long budgetLimit;
    private String description;
    private String createdAt;
    private List<MemberDto> members;

    public static class MemberDto {
        private String userId;
        private String name;
        private String email;
        private boolean isOwner;

        public MemberDto() {}
        public MemberDto(String userId, String name, String email, boolean isOwner) {
            this.userId = userId;
            this.name = name;
            this.email = email;
            this.isOwner = isOwner;
        }

        public String getUserId() { return userId; }
        public void setUserId(String userId) { this.userId = userId; }
        public String getName() { return name; }
        public void setName(String name) { this.name = name; }
        public String getEmail() { return email; }
        public void setEmail(String email) { this.email = email; }
        public boolean isOwner() { return isOwner; }
        public void setOwner(boolean owner) { isOwner = owner; }
    }

    public TripDto() {}

    public String getId() { return id; }
    public void setId(String id) { this.id = id; }
    public String getName() { return name; }
    public void setName(String name) { this.name = name; }
    public String getOwnerId() { return ownerId; }
    public void setOwnerId(String ownerId) { this.ownerId = ownerId; }
    public String getStartDate() { return startDate; }
    public void setStartDate(String startDate) { this.startDate = startDate; }
    public String getEndDate() { return endDate; }
    public void setEndDate(String endDate) { this.endDate = endDate; }
    public Long getBudgetLimit() { return budgetLimit; }
    public void setBudgetLimit(Long budgetLimit) { this.budgetLimit = budgetLimit; }
    public String getDescription() { return description; }
    public void setDescription(String description) { this.description = description; }
    public String getCreatedAt() { return createdAt; }
    public void setCreatedAt(String createdAt) { this.createdAt = createdAt; }
    public List<MemberDto> getMembers() { return members; }
    public void setMembers(List<MemberDto> members) { this.members = members; }
}
