package com.budgetbuddy.dto;

public class ParseExpenseRequest {
    private String text;

    public ParseExpenseRequest() {}

    public ParseExpenseRequest(String text) {
        this.text = text;
    }

    public String getText() {
        return text;
    }

    public void setText(String text) {
        this.text = text;
    }
}
