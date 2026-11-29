package com.budgetbuddy.wallet.dto;

import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;

public class WalletTransferRequest {

    @NotNull(message = "Source wallet ID is required")
    private Integer fromWalletId;

    @NotNull(message = "Destination wallet ID is required")
    private Integer toWalletId;

    @NotNull(message = "Transfer amount is required")
    @Positive(message = "Transfer amount must be positive")
    private Long amount;
    private String idempotencyKey;
    public String getIdempotencyKey() { return idempotencyKey; }
    public void setIdempotencyKey(String value) { this.idempotencyKey = value; }

    public Integer getFromWalletId() { return fromWalletId; }
    public void setFromWalletId(Integer fromWalletId) { this.fromWalletId = fromWalletId; }

    public Integer getToWalletId() { return toWalletId; }
    public void setToWalletId(Integer toWalletId) { this.toWalletId = toWalletId; }

    public Long getAmount() { return amount; }
    public void setAmount(Long amount) { this.amount = amount; }
}

