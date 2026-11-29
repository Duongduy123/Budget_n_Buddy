package com.budgetbuddy.ai;

public class PlanConflictException extends RuntimeException {
    private final String code;
    public PlanConflictException(String code, String message) { super(message); this.code = code; }
    public String code() { return code; }
}
