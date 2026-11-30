package com.budgetbuddy.transaction;
/** Recognized phase restriction; not a malformed JSON error. */
public class GroupFinanceDisabledException extends IllegalArgumentException {
    public GroupFinanceDisabledException() { super("Standalone group finance is not enabled"); }
}
