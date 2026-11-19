package com.budgetbuddy.dto;

import java.util.List;
import java.util.Map;

public class SplitSummaryDto {
    private Long totalSpent;
    private Map<String, Long> paidByUser;       // userId -> amount paid
    private Map<String, Long> shareByUser;      // userId -> amount owed for their share
    private Map<String, Long> netBalanceByUser; // userId -> positive (gets back), negative (owes)
    private List<DebtDto> settlementDebts;      // Simplified debts (A owes B amount)

    public static class DebtDto {
        private String fromUserId;
        private String fromUserName;
        private String toUserId;
        private String toUserName;
        private Long amount;

        public DebtDto() {}
        public DebtDto(String fromUserId, String fromUserName, String toUserId, String toUserName, Long amount) {
            this.fromUserId = fromUserId;
            this.fromUserName = fromUserName;
            this.toUserId = toUserId;
            this.toUserName = toUserName;
            this.amount = amount;
        }

        public String getFromUserId() { return fromUserId; }
        public void setFromUserId(String fromUserId) { this.fromUserId = fromUserId; }
        public String getFromUserName() { return fromUserName; }
        public void setFromUserName(String fromUserName) { this.fromUserName = fromUserName; }
        public String getToUserId() { return toUserId; }
        public void setToUserId(String toUserId) { this.toUserId = toUserId; }
        public String getToUserName() { return toUserName; }
        public void setToUserName(String toUserName) { this.toUserName = toUserName; }
        public Long getAmount() { return amount; }
        public void setAmount(Long amount) { this.amount = amount; }
    }

    public SplitSummaryDto() {}

    public Long getTotalSpent() { return totalSpent; }
    public void setTotalSpent(Long totalSpent) { this.totalSpent = totalSpent; }
    public Map<String, Long> getPaidByUser() { return paidByUser; }
    public void setPaidByUser(Map<String, Long> paidByUser) { this.paidByUser = paidByUser; }
    public Map<String, Long> getShareByUser() { return shareByUser; }
    public void setShareByUser(Map<String, Long> shareByUser) { this.shareByUser = shareByUser; }
    public Map<String, Long> getNetBalanceByUser() { return netBalanceByUser; }
    public void setNetBalanceByUser(Map<String, Long> netBalanceByUser) { this.netBalanceByUser = netBalanceByUser; }
    public List<DebtDto> getSettlementDebts() { return settlementDebts; }
    public void setSettlementDebts(List<DebtDto> settlementDebts) { this.settlementDebts = settlementDebts; }
}
