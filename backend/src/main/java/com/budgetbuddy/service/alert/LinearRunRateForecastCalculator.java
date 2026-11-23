package com.budgetbuddy.service.alert;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.ZoneId;
import java.util.Objects;

/**
 * Deterministic Linear Run-Rate Forecast Calculator (Slice 4F.1).
 *
 * Implements approved business rules BR-F01 through BR-F04, BR-F06, and BR-F09:
 * - BR-F01: Linear Run-Rate: forecast = (observedSpent / elapsedDays) * totalDaysInMonth
 *           Precise whole-VND arithmetic via BigDecimal with RoundingMode.HALF_UP.
 * - BR-F02: Applies strictly to the current business calendar month. Returns null for past/future months.
 * - BR-F03: Evaluates using business timezone Asia/Ho_Chi_Minh.
 * - BR-F04: Minimum elapsed days = 5. Returns null when elapsedDays < 5.
 * - BR-F09: Deterministic and reproducible.
 */
public class LinearRunRateForecastCalculator implements ThresholdAlertEvaluationPolicy.ForecastCalculator {

    public static final ZoneId BUSINESS_ZONE = ZoneId.of("Asia/Ho_Chi_Minh");
    public static final int DEFAULT_MIN_ELAPSED_DAYS = 5;

    private final ZoneId zoneId;
    private final int minElapsedDays;

    public LinearRunRateForecastCalculator() {
        this(BUSINESS_ZONE, DEFAULT_MIN_ELAPSED_DAYS);
    }

    public LinearRunRateForecastCalculator(ZoneId zoneId, int minElapsedDays) {
        this.zoneId = Objects.requireNonNull(zoneId, "zoneId cannot be null");
        if (minElapsedDays < 1) {
            throw new IllegalArgumentException("minElapsedDays must be at least 1, got: " + minElapsedDays);
        }
        this.minElapsedDays = minElapsedDays;
    }

    public ZoneId getZoneId() {
        return zoneId;
    }

    public int getMinElapsedDays() {
        return minElapsedDays;
    }

    @Override
    public Long calculateForecast(long observedSpent, long limitAmount, LocalDate budgetMonth, LocalDateTime evaluationTime) {
        if (budgetMonth == null || evaluationTime == null) {
            return null;
        }

        LocalDate normalizedMonth = budgetMonth.withDayOfMonth(1);
        LocalDate evalDate = evaluationTime.toLocalDate();

        // BR-F02: Only current business calendar month is eligible for linear forecasting
        if (evalDate.getYear() != normalizedMonth.getYear() || evalDate.getMonth() != normalizedMonth.getMonth()) {
            return null;
        }

        // BR-F04: Minimum elapsed days rule (eligible starting Day 5)
        int elapsedDays = evalDate.getDayOfMonth();
        if (elapsedDays < minElapsedDays) {
            return null;
        }

        // If observed spent is zero or negative, projected spending is zero
        if (observedSpent <= 0) {
            return 0L;
        }

        // BR-F01: Linear Run-Rate formula using BigDecimal with RoundingMode.HALF_UP for whole-VND precision
        int totalDaysInMonth = normalizedMonth.lengthOfMonth();

        BigDecimal spent = BigDecimal.valueOf(observedSpent);
        BigDecimal daysInMonth = BigDecimal.valueOf(totalDaysInMonth);
        BigDecimal elapsed = BigDecimal.valueOf(elapsedDays);

        BigDecimal forecast = spent.multiply(daysInMonth).divide(elapsed, 0, RoundingMode.HALF_UP);
        return forecast.longValueExact();
    }

    @Override
    public boolean isForecastBreached(long observedSpent, long limitAmount, LocalDate budgetMonth, LocalDateTime evaluationTime) {
        if (budgetMonth == null || evaluationTime == null || limitAmount <= 0) {
            return false;
        }

        LocalDate normalizedMonth = budgetMonth.withDayOfMonth(1);
        LocalDate evalDate = evaluationTime.toLocalDate();

        // BR-F02: Only current business calendar month is eligible
        if (evalDate.getYear() != normalizedMonth.getYear() || evalDate.getMonth() != normalizedMonth.getMonth()) {
            return false;
        }

        // BR-F04: Minimum elapsed days rule (eligible starting Day 5)
        int elapsedDays = evalDate.getDayOfMonth();
        if (elapsedDays < minElapsedDays) {
            return false;
        }

        // If observed spent is zero or negative, no breach
        if (observedSpent <= 0) {
            return false;
        }

        // If observedSpent already breaches limit, actual overrun takes precedence (BR-F07)
        if (observedSpent >= limitAmount) {
            return false;
        }

        int totalDaysInMonth = normalizedMonth.lengthOfMonth();

        // Exact unrounded mathematical comparison (BR-F01, BR-F06):
        // observedSpent * totalDaysInMonth >= limitAmount * elapsedDays
        BigDecimal projectedWeight = BigDecimal.valueOf(observedSpent).multiply(BigDecimal.valueOf(totalDaysInMonth));
        BigDecimal thresholdWeight = BigDecimal.valueOf(limitAmount).multiply(BigDecimal.valueOf(elapsedDays));

        return projectedWeight.compareTo(thresholdWeight) >= 0;
    }
}

