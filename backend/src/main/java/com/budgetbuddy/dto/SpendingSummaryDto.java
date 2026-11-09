package com.budgetbuddy.dto;

import java.util.Map;

public class SpendingSummaryDto {
    private long totalSpending;
    private int transactionCount;
    private Map<String, Long> categorySpending;

    public SpendingSummaryDto() {}

    public SpendingSummaryDto(long totalSpending, int transactionCount, Map<String, Long> categorySpending) {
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

    public Map<String, Long> getCategorySpending() {
        return categorySpending;
    }

    public void setCategorySpending(Map<String, Long> categorySpending) {
        this.categorySpending = categorySpending;
    }
}
