package com.budgetbuddy.event.dto;

import jakarta.validation.constraints.NotNull;

public class SetGroupCategoryLimitRequest {

    @NotNull(message = "limit cannot be null")
    private Long limit;

    public SetGroupCategoryLimitRequest() {}

    public SetGroupCategoryLimitRequest(Long limit) {
        this.limit = limit;
    }

    public Long getLimit() {
        return limit;
    }

    public void setLimit(Long limit) {
        this.limit = limit;
    }
}

