package com.budgetbuddy.group.dto;

public record GroupSummaryDto(Integer id, String name, Integer createdBy, String myRole, int memberCount, int eventCount) {}
