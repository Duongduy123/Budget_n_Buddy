package com.budgetbuddy.dto;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * Result of the split-bill computation for a trip.
 * Map keys are user ids (serialized as JSON object keys, i.e. strings).
 * netBalanceByUser: positive = should receive money, negative = owes money; the values always sum to 0.
 */
public class SplitSummaryDto {
    private Long totalSpent = 0L;
    private Map<Integer, Long> paidByUser = new LinkedHashMap<>();
    private Map<Integer, Long> shareByUser = new LinkedHashMap<>();
    private Map<Integer, Long> netBalanceByUser = new LinkedHashMap<>();
    private List<DebtDto> settlementDebts = new ArrayList<>();

    public SplitSummaryDto() {}

    public static class DebtDto {
        private Integer fromUserId;
        private String fromUserName;
        private Integer toUserId;
        private String toUserName;
        private Long amount;

        public DebtDto() {}

        public DebtDto(Integer fromUserId, String fromUserName, Integer toUserId, String toUserName, Long amount) {
            this.fromUserId = fromUserId;
            this.fromUserName = fromUserName;
            this.toUserId = toUserId;
            this.toUserName = toUserName;
            this.amount = amount;
        }

        public Integer getFromUserId() { return fromUserId; }
        public void setFromUserId(Integer fromUserId) { this.fromUserId = fromUserId; }
        public String getFromUserName() { return fromUserName; }
        public void setFromUserName(String fromUserName) { this.fromUserName = fromUserName; }
        public Integer getToUserId() { return toUserId; }
        public void setToUserId(Integer toUserId) { this.toUserId = toUserId; }
        public String getToUserName() { return toUserName; }
        public void setToUserName(String toUserName) { this.toUserName = toUserName; }
        public Long getAmount() { return amount; }
        public void setAmount(Long amount) { this.amount = amount; }
    }

    public Long getTotalSpent() { return totalSpent; }
    public void setTotalSpent(Long totalSpent) { this.totalSpent = totalSpent; }
    public Map<Integer, Long> getPaidByUser() { return paidByUser; }
    public void setPaidByUser(Map<Integer, Long> paidByUser) { this.paidByUser = paidByUser; }
    public Map<Integer, Long> getShareByUser() { return shareByUser; }
    public void setShareByUser(Map<Integer, Long> shareByUser) { this.shareByUser = shareByUser; }
    public Map<Integer, Long> getNetBalanceByUser() { return netBalanceByUser; }
    public void setNetBalanceByUser(Map<Integer, Long> netBalanceByUser) { this.netBalanceByUser = netBalanceByUser; }
    public List<DebtDto> getSettlementDebts() { return settlementDebts; }
    public void setSettlementDebts(List<DebtDto> settlementDebts) { this.settlementDebts = settlementDebts; }
}
