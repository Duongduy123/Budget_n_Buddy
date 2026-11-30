package com.budgetbuddy.payment;

/** An obligation is completed by payments, offsets or a historical manual settlement. */
public record DebtBalance(
        int id, int transactionId, Integer eventId, int debtorUserId, int creditorUserId,
        long originalAmount, long paidAmount, long offsetAmount, long legacySettledAmount,
        long remainingAmount, int paymentCount, Integer receivingWalletId, long version, int groupBudgetId) {
    public DebtBalance {
        if (originalAmount <= 0 || paidAmount < 0 || offsetAmount < 0 || legacySettledAmount < 0
                || remainingAmount < 0 || paymentCount < 0 || paymentCount > 3
                || Math.addExact(Math.addExact(paidAmount, offsetAmount),
                    Math.addExact(legacySettledAmount, remainingAmount)) != originalAmount) {
            throw new IllegalStateException("Inconsistent debt balance; financial data requires review");
        }
    }

    public String status() {
        return remainingAmount == 0 ? "SETTLED"
                : remainingAmount == originalAmount ? "OPEN" : "PARTIALLY_SETTLED";
    }

    @com.fasterxml.jackson.annotation.JsonProperty("status")
    public String getStatus() { return status(); }
}
