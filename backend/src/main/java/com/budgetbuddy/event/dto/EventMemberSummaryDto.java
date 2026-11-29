package com.budgetbuddy.event.dto;

public class EventMemberSummaryDto {
    private Integer userId;
    private String name;
    private String email;
    private String role;
    private long totalPaid;
    private long fairShare;
    private long netBalance; // positive = should receive, negative = owes
    private int transactionCount;
    private long outstandingPayable;
    private long outstandingReceivable;
    private long unallocatedAmount;
    private boolean active;

    public EventMemberSummaryDto() {}

    public EventMemberSummaryDto(Integer userId, String name, String email, String role,
                                 long totalPaid, long fairShare, long netBalance, int transactionCount) {
        this.userId = userId;
        this.name = name;
        this.email = email;
        this.role = role;
        this.totalPaid = totalPaid;
        this.fairShare = fairShare;
        this.netBalance = netBalance;
        this.transactionCount = transactionCount;
    }

    public Integer getUserId() { return userId; }
    public String getName() { return name; }
    public String getEmail() { return email; }
    public String getRole() { return role; }
    public long getTotalPaid() { return totalPaid; }
    public long getFairShare() { return fairShare; }
    public long getNetBalance() { return netBalance; }
    public int getTransactionCount() { return transactionCount; }
    public long getOutstandingPayable() { return outstandingPayable; }
    public void setOutstandingPayable(long value) { outstandingPayable = value; }
    public long getOutstandingReceivable() { return outstandingReceivable; }
    public void setOutstandingReceivable(long value) { outstandingReceivable = value; }
    public long getUnallocatedAmount() { return unallocatedAmount; }
    public void setUnallocatedAmount(long value) { unallocatedAmount = value; }
    public boolean isActive() { return active; }
    public void setActive(boolean value) { active = value; }
}

