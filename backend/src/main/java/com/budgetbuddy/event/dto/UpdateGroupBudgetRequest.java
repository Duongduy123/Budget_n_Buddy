package com.budgetbuddy.event.dto;

public class UpdateGroupBudgetRequest {

    private Long totalLimit;

    public UpdateGroupBudgetRequest() {}

    public UpdateGroupBudgetRequest(Long totalLimit) {
        this.totalLimit = totalLimit;
    }

    public Long getTotalLimit() {
        return totalLimit;
    }

    public void setTotalLimit(Long totalLimit) {
        this.totalLimit = totalLimit;
    }
}

