package com.budgetbuddy.transaction;

public class ExpenseImageException extends RuntimeException {
    private final int status;
    private final String code;
    private final boolean retryable;
    public ExpenseImageException(int status, String code, String message, boolean retryable) {
        super(message);
        this.status = status;
        this.code = code;
        this.retryable = retryable;
    }
    public int status() { return status; }
    public String code() { return code; }
    public boolean retryable() { return retryable; }
}
