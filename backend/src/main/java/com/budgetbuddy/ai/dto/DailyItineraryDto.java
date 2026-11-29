package com.budgetbuddy.ai.dto;

import java.util.ArrayList;
import java.util.List;

public class DailyItineraryDto {
    private String title;
    private Long totalBudget;
    private Long totalAllocated;
    private List<DailyItineraryItemDto> items = new ArrayList<>();

    public DailyItineraryDto() {}

    public DailyItineraryDto(String title, Long totalBudget, Long totalAllocated, List<DailyItineraryItemDto> items) {
        this.title = title;
        this.totalBudget = totalBudget;
        this.totalAllocated = totalAllocated;
        this.items = items != null ? items : new ArrayList<>();
    }

    public String getTitle() { return title; }
    public void setTitle(String title) { this.title = title; }

    public Long getTotalBudget() { return totalBudget; }
    public void setTotalBudget(Long totalBudget) { this.totalBudget = totalBudget; }

    public Long getTotalAllocated() { return totalAllocated; }
    public void setTotalAllocated(Long totalAllocated) { this.totalAllocated = totalAllocated; }

    public List<DailyItineraryItemDto> getItems() { return items; }
    public void setItems(List<DailyItineraryItemDto> items) { this.items = items; }
}

