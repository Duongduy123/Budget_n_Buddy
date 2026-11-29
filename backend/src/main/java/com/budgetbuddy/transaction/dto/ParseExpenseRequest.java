package com.budgetbuddy.transaction.dto;

import jakarta.validation.constraints.NotBlank;

public class ParseExpenseRequest {

    @NotBlank(message = "Nội dung cần trích xuất không được để trống")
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
