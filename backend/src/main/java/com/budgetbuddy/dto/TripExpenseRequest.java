package com.budgetbuddy.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;

import java.util.List;

/**
 * Create / update payload for a trip expense. The acting user always comes from the session/token.
 * - payerUserId omitted -> the acting user is the payer.
 * - splitMembers omitted/empty -> split among all active trip members.
 */
public class TripExpenseRequest {

    @NotBlank(message = "Expense title cannot be blank")
    private String title;

    @NotNull(message = "Amount is required")
    @Positive(message = "Amount must be positive")
    private Long amount;

    private String category;
    private Integer payerUserId;
    private List<Integer> splitMembers;
    private String receiptImageBase64;
    private String date;

    public TripExpenseRequest() {}

    public String getTitle() { return title; }
    public void setTitle(String title) { this.title = title; }
    public Long getAmount() { return amount; }
    public void setAmount(Long amount) { this.amount = amount; }
    public String getCategory() { return category; }
    public void setCategory(String category) { this.category = category; }
    public Integer getPayerUserId() { return payerUserId; }
    public void setPayerUserId(Integer payerUserId) { this.payerUserId = payerUserId; }
    public List<Integer> getSplitMembers() { return splitMembers; }
    public void setSplitMembers(List<Integer> splitMembers) { this.splitMembers = splitMembers; }
    public String getReceiptImageBase64() { return receiptImageBase64; }
    public void setReceiptImageBase64(String receiptImageBase64) { this.receiptImageBase64 = receiptImageBase64; }
    public String getDate() { return date; }
    public void setDate(String date) { this.date = date; }
}
