package com.budgetbuddy.common.validation;

import java.math.BigInteger;

/** JSON integer values only: never truncate floating point values or coerce strings. */
public final class ExactNumbers {
    private ExactNumbers() {}

    public static long whole(Object value, String field, boolean allowZero) {
        long result;
        try {
            if (value instanceof BigInteger integer) result = integer.longValueExact();
            else if (value instanceof Byte || value instanceof Short || value instanceof Integer || value instanceof Long)
                result = ((Number) value).longValue();
            else throw new IllegalArgumentException(field + " must be a JSON integer");
        } catch (ArithmeticException ex) {
            throw new IllegalArgumentException(field + " is out of range");
        }
        if (result < 0 || (!allowZero && result == 0)) throw new IllegalArgumentException(field + " must be positive");
        return result;
    }

    public static int id(Object value, String field) {
        long result = whole(value, field, false);
        if (result > Integer.MAX_VALUE) throw new IllegalArgumentException(field + " is out of range");
        return (int) result;
    }
}
