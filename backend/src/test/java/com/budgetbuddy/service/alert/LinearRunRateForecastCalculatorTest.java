package com.budgetbuddy.service.alert;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.ZoneId;

import static org.junit.jupiter.api.Assertions.*;

@DisplayName("LinearRunRateForecastCalculator Unit Tests")
class LinearRunRateForecastCalculatorTest {

    private final LinearRunRateForecastCalculator calculator = new LinearRunRateForecastCalculator();

    // ── 1. Day 1–4: Forecast not eligible (returns null) ─────────────────────
    @Test
    @DisplayName("1. Day 1–4 returns null (ineligible before day 5)")
    void testDay1To4ReturnsNull() {
        LocalDate month = LocalDate.of(2026, 11, 1);

        for (int day = 1; day <= 4; day++) {
            LocalDateTime evalTime = LocalDateTime.of(2026, 11, day, 12, 0);
            Long forecast = calculator.calculateForecast(2_000_000L, 5_000_000L, month, evalTime);
            assertNull(forecast, "Day " + day + " must return null (ineligible)");
        }
    }

    // ── 2. Day 5: Forecast becomes eligible ──────────────────────────────────
    @Test
    @DisplayName("2. Day 5 becomes eligible and calculates linear run-rate")
    void testDay5BecomesEligible() {
        LocalDate month = LocalDate.of(2026, 11, 1);
        LocalDateTime evalTime = LocalDateTime.of(2026, 11, 5, 10, 0);

        // November has 30 days. Day 5: (2,000,000 / 5) * 30 = 12,000,000
        Long forecast = calculator.calculateForecast(2_000_000L, 5_000_000L, month, evalTime);
        assertNotNull(forecast);
        assertEquals(12_000_000L, forecast);
    }

    // ── 10. Month boundary: Past and future months return null ───────────────
    @Test
    @DisplayName("10. Past and future months return null (BR-F02)")
    void testPastAndFutureMonthsReturnNull() {
        LocalDateTime evalTime = LocalDateTime.of(2026, 11, 15, 10, 0);

        // Past month: October 2026
        LocalDate pastMonth = LocalDate.of(2026, 10, 1);
        assertNull(calculator.calculateForecast(5_000_000L, 10_000_000L, pastMonth, evalTime),
                "Past month must return null");

        // Future month: December 2026
        LocalDate futureMonth = LocalDate.of(2026, 12, 1);
        assertNull(calculator.calculateForecast(5_000_000L, 10_000_000L, futureMonth, evalTime),
                "Future month must return null");

        // Different year: November 2025
        LocalDate pastYear = LocalDate.of(2025, 11, 1);
        assertNull(calculator.calculateForecast(5_000_000L, 10_000_000L, pastYear, evalTime),
                "Past year must return null");
    }

    // ── 11. February and leap-year month lengths ─────────────────────────────
    @Test
    @DisplayName("11. February leap-year (29 days) and non-leap year (28 days)")
    void testFebruaryMonthLengths() {
        // Leap year 2024: 29 days. Day 10: (1,000,000 / 10) * 29 = 2,900,000
        LocalDate leapFeb = LocalDate.of(2024, 2, 1);
        LocalDateTime leapEvalTime = LocalDateTime.of(2024, 2, 10, 14, 0);
        Long leapForecast = calculator.calculateForecast(1_000_000L, 5_000_000L, leapFeb, leapEvalTime);
        assertNotNull(leapForecast);
        assertEquals(2_900_000L, leapForecast);

        // Non-leap year 2025: 28 days. Day 14: (1,400,000 / 14) * 28 = 2,800,000
        LocalDate nonLeapFeb = LocalDate.of(2025, 2, 1);
        LocalDateTime nonLeapEvalTime = LocalDateTime.of(2025, 2, 14, 14, 0);
        Long nonLeapForecast = calculator.calculateForecast(1_400_000L, 5_000_000L, nonLeapFeb, nonLeapEvalTime);
        assertNotNull(nonLeapForecast);
        assertEquals(2_800_000L, nonLeapForecast);
    }

    // ── 12. Whole-VND precision and rounding boundaries (HALF_UP) ────────────
    @Test
    @DisplayName("12. Whole-VND precision and rounding boundaries")
    void testPrecisionAndRoundingBoundaries() {
        LocalDate month = LocalDate.of(2026, 1, 1); // 31 days
        LocalDateTime evalTime = LocalDateTime.of(2026, 1, 7, 10, 0); // Day 7

        // 100,001 * 31 / 7 = 3,100,031 / 7 = 442,861.5714... -> HALF_UP rounds to 442,862
        Long forecast = calculator.calculateForecast(100_001L, 1_000_000L, month, evalTime);
        assertNotNull(forecast);
        assertEquals(442_862L, forecast);

        // 100,000 * 31 / 7 = 3,100,000 / 7 = 442,857.1428... -> HALF_UP rounds to 442,857
        Long forecastDown = calculator.calculateForecast(100_000L, 1_000_000L, month, evalTime);
        assertNotNull(forecastDown);
        assertEquals(442_857L, forecastDown);

        // Exact half: 1 * 31 / 2 on day 2 (using minElapsedDays=1 for test)
        LinearRunRateForecastCalculator exactHalfCalc = new LinearRunRateForecastCalculator(ZoneId.of("Asia/Ho_Chi_Minh"), 1);
        LocalDateTime day2 = LocalDateTime.of(2026, 1, 2, 10, 0);
        // 1 * 31 / 2 = 15.5 -> HALF_UP rounds to 16
        Long halfUpForecast = exactHalfCalc.calculateForecast(1L, 100L, month, day2);
        assertNotNull(halfUpForecast);
        assertEquals(16L, halfUpForecast);
    }

    // ── Zero and negative observed spent ─────────────────────────────────────
    @Test
    @DisplayName("Zero or negative observed spent returns zero")
    void testZeroOrNegativeObservedSpent() {
        LocalDate month = LocalDate.of(2026, 11, 1);
        LocalDateTime evalTime = LocalDateTime.of(2026, 11, 10, 10, 0);

        assertEquals(0L, calculator.calculateForecast(0L, 5_000_000L, month, evalTime));
        assertEquals(0L, calculator.calculateForecast(-100_000L, 5_000_000L, month, evalTime));
    }

    // ── Null parameters return null ──────────────────────────────────────────
    @Test
    @DisplayName("Null budgetMonth or evaluationTime returns null")
    void testNullParametersReturnNull() {
        assertNull(calculator.calculateForecast(1_000_000L, 5_000_000L, null, LocalDateTime.now()));
        assertNull(calculator.calculateForecast(1_000_000L, 5_000_000L, LocalDate.now(), null));
    }

    // ── isForecastBreached exact threshold comparison ────────────────────────
    @Test
    @DisplayName("isForecastBreached uses exact cross-multiplication comparison without rounding distortion")
    void testIsForecastBreachedExactCrossMultiplication() {
        LocalDate month = LocalDate.of(2026, 11, 1); // 30 days
        LocalDateTime evalTime = LocalDateTime.of(2026, 11, 10, 10, 0); // 10 days
        long limit = 1_000_000L;

        // thresholdWeight = 1,000,000 * 10 = 10,000,000
        // If observedSpent = 333,333 -> 333,333 * 30 = 9,999,990 < 10,000,000
        assertFalse(calculator.isForecastBreached(333_333L, limit, month, evalTime));

        // If observedSpent = 333,334 -> 333,334 * 30 = 10,000,020 >= 10,000,000
        assertTrue(calculator.isForecastBreached(333_334L, limit, month, evalTime));

        // If observedSpent >= limit (e.g. 1,000,000), actual overrun takes precedence, so forecast breach returns false
        assertFalse(calculator.isForecastBreached(1_000_000L, limit, month, evalTime));
        assertFalse(calculator.isForecastBreached(1_200_000L, limit, month, evalTime));
    }
}

