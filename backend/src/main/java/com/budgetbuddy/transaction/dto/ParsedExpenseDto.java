package com.budgetbuddy.transaction.dto;

import java.time.LocalDateTime;

public class ParsedExpenseDto {
    private String title;
    private long amount;
    private Integer categoryId;
    private LocalDateTime date;
    private String rawSnippet;

    public ParsedExpenseDto() {}

    public ParsedExpenseDto(String title, long amount, Integer categoryId, LocalDateTime date, String rawSnippet) {
        this.title = title;
        this.amount = amount;
        this.categoryId = categoryId;
        this.date = date;
        this.rawSnippet = rawSnippet;
    }

    public String getTitle() {
        return title;
    }

    public void setTitle(String title) {
        this.title = title;
    }

    public long getAmount() {
        return amount;
    }

    public void setAmount(long amount) {
        this.amount = amount;
    }

    public Integer getCategoryId() {
        return categoryId;
    }

    public void setCategoryId(Integer categoryId) {
        this.categoryId = categoryId;
    }

    public LocalDateTime getDate() {
        return date;
    }

    public void setDate(LocalDateTime date) {
        this.date = date;
    }

    public String getRawSnippet() {
        return rawSnippet;
    }

    public void setRawSnippet(String rawSnippet) {
        this.rawSnippet = rawSnippet;
    }
}
