package com.budgetbuddy.transaction.dto;

import java.util.Map;

public class SpendingSummaryDto {
    private long totalSpending;
    private int transactionCount;
    private Map<Integer, Long> categorySpending;

    public SpendingSummaryDto() {}

    public SpendingSummaryDto(long totalSpending, int transactionCount, Map<Integer, Long> categorySpending) {
        this.totalSpending = totalSpending;
        this.transactionCount = transactionCount;
        this.categorySpending = categorySpending;
    }

    public long getTotalSpending() {
        return totalSpending;
    }

    public void setTotalSpending(long totalSpending) {
        this.totalSpending = totalSpending;
    }

    public int getTransactionCount() {
        return transactionCount;
    }

    public void setTransactionCount(int transactionCount) {
        this.transactionCount = transactionCount;
    }

    public Map<Integer, Long> getCategorySpending() {
        return categorySpending;
    }

    public void setCategorySpending(Map<Integer, Long> categorySpending) {
        this.categorySpending = categorySpending;
    }
}
