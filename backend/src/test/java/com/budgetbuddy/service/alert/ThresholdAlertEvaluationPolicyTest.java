package com.budgetbuddy.service.alert;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.List;

import static org.junit.jupiter.api.Assertions.*;

@DisplayName("ThresholdAlertEvaluationPolicy Precision Tests (Cases A - F)")
class ThresholdAlertEvaluationPolicyTest {

    private final LocalDate month = LocalDate.of(2026, 11, 1);
    private final LocalDateTime evalTime = LocalDateTime.of(2026, 11, 10, 10, 0);

    /**
     * Helper to create a test calculator with an exact fractional forecast value.
     */
    private ThresholdAlertEvaluationPolicy.ForecastCalculator createExactCalculator(BigDecimal exactForecast) {
        return new ThresholdAlertEvaluationPolicy.ForecastCalculator() {
            @Override
            public Long calculateForecast(long observedSpent, long limitAmount, LocalDate budgetMonth, LocalDateTime evaluationTime) {
                return exactForecast.setScale(0, RoundingMode.HALF_UP).longValueExact();
            }

            @Override
            public boolean isForecastBreached(long observedSpent, long limitAmount, LocalDate budgetMonth, LocalDateTime evaluationTime) {
                return exactForecast.compareTo(BigDecimal.valueOf(limitAmount)) >= 0;
            }
        };
    }

    // ── Case A: Exact forecast = 999999.4, Limit = 1000000 ─────────────────────
    @Test
    @DisplayName("Case A: Exact forecast = 999999.4, Limit = 1000000 -> Expected: no forecast breach")
    void testCaseA_ExactForecast999999_4_NoBreach() {
        long limit = 1_000_000L;
        long spent = 500_000L;
        BigDecimal exact = new BigDecimal("999999.4");

        ThresholdAlertEvaluationPolicy policy = new ThresholdAlertEvaluationPolicy(createExactCalculator(exact));
        List<AlertDecision> decisions = policy.evaluate("BUDGET", "budget:1", 1, null, spent, limit, month, evalTime);

        AlertDecision forecastDecision = decisions.stream()
                .filter(d -> ThresholdAlertEvaluationPolicy.ALERT_TYPE_FORECAST_OVERRUN.equals(d.alertType()))
                .findFirst().orElseThrow();

        assertFalse(forecastDecision.isBreached(), "Exact forecast 999,999.4 must NOT breach 1,000,000 limit");
    }

    // ── Case B: Exact forecast = 999999.6, Limit = 1000000 ─────────────────────
    @Test
    @DisplayName("Case B: Exact forecast = 999999.6, Limit = 1000000 -> Expected: no forecast breach (no false positive from HALF_UP)")
    void testCaseB_ExactForecast999999_6_NoBreach() {
        long limit = 1_000_000L;
        long spent = 500_000L;
        BigDecimal exact = new BigDecimal("999999.6");

        ThresholdAlertEvaluationPolicy policy = new ThresholdAlertEvaluationPolicy(createExactCalculator(exact));
        List<AlertDecision> decisions = policy.evaluate("BUDGET", "budget:1", 1, null, spent, limit, month, evalTime);

        AlertDecision forecastDecision = decisions.stream()
                .filter(d -> ThresholdAlertEvaluationPolicy.ALERT_TYPE_FORECAST_OVERRUN.equals(d.alertType()))
                .findFirst().orElseThrow();

        // Stored forecast amount is rounded to 1,000,000, BUT decision must NOT be breached!
        assertFalse(forecastDecision.isBreached(),
                "Exact forecast 999,999.6 must NOT breach 1,000,000 limit despite HALF_UP rounding to 1,000,000");
    }

    // ── Case C: Exact forecast = 1000000.0, Limit = 1000000 ───────────────────
    @Test
    @DisplayName("Case C: Exact forecast = 1000000.0, Limit = 1000000 -> Expected: forecast breach")
    void testCaseC_ExactForecast1000000_0_Breaches() {
        long limit = 1_000_000L;
        long spent = 500_000L;
        BigDecimal exact = new BigDecimal("1000000.0");

        ThresholdAlertEvaluationPolicy policy = new ThresholdAlertEvaluationPolicy(createExactCalculator(exact));
        List<AlertDecision> decisions = policy.evaluate("BUDGET", "budget:1", 1, null, spent, limit, month, evalTime);

        AlertDecision forecastDecision = decisions.stream()
                .filter(d -> ThresholdAlertEvaluationPolicy.ALERT_TYPE_FORECAST_OVERRUN.equals(d.alertType()))
                .findFirst().orElseThrow();

        assertTrue(forecastDecision.isBreached(), "Exact forecast 1,000,000.0 must breach 1,000,000 limit");
        assertEquals(1_000_000L, forecastDecision.forecastAmount());
    }

    // ── Case D: Exact forecast = 1000000.4, Limit = 1000000 ───────────────────
    @Test
    @DisplayName("Case D: Exact forecast = 1000000.4, Limit = 1000000 -> Expected: forecast breach")
    void testCaseD_ExactForecast1000000_4_Breaches() {
        long limit = 1_000_000L;
        long spent = 500_000L;
        BigDecimal exact = new BigDecimal("1000000.4");

        ThresholdAlertEvaluationPolicy policy = new ThresholdAlertEvaluationPolicy(createExactCalculator(exact));
        List<AlertDecision> decisions = policy.evaluate("BUDGET", "budget:1", 1, null, spent, limit, month, evalTime);

        AlertDecision forecastDecision = decisions.stream()
                .filter(d -> ThresholdAlertEvaluationPolicy.ALERT_TYPE_FORECAST_OVERRUN.equals(d.alertType()))
                .findFirst().orElseThrow();

        assertTrue(forecastDecision.isBreached(), "Exact forecast 1,000,000.4 must breach 1,000,000 limit");
        assertEquals(1_000_000L, forecastDecision.forecastAmount(), "Stored forecast is rounded HALF_UP to 1,000,000");
    }

    // ── Case E: Actual observedSpent >= limitAmount ───────────────────────────
    @Test
    @DisplayName("Case E: Actual observedSpent >= limitAmount -> Expected: OVERRUN takes precedence")
    void testCaseE_ActualOverrunTakesPrecedence() {
        long limit = 1_000_000L;
        long spent = 1_200_000L; // Already breached
        BigDecimal exact = new BigDecimal("2000000.0");

        ThresholdAlertEvaluationPolicy policy = new ThresholdAlertEvaluationPolicy(createExactCalculator(exact));
        List<AlertDecision> decisions = policy.evaluate("BUDGET", "budget:1", 1, null, spent, limit, month, evalTime);

        AlertDecision overrunDecision = decisions.stream()
                .filter(d -> ThresholdAlertEvaluationPolicy.ALERT_TYPE_OVERRUN.equals(d.alertType()))
                .findFirst().orElseThrow();
        assertTrue(overrunDecision.isBreached(), "Actual overrun must be breached");

        AlertDecision forecastDecision = decisions.stream()
                .filter(d -> ThresholdAlertEvaluationPolicy.ALERT_TYPE_FORECAST_OVERRUN.equals(d.alertType()))
                .findFirst().orElseThrow();
        assertFalse(forecastDecision.isBreached(), "Forecast warning must be safe when actual overrun takes precedence");
    }

    // ── Case F: Verify whole-VND HALF_UP output remains correct ──────────────
    @Test
    @DisplayName("Case F: Verify whole-VND HALF_UP output remains correct")
    void testCaseF_WholeVndHalfUpOutput() {
        long limit = 1_000_000L;
        long spent = 500_000L;

        // 1,234,567.5 -> rounds to 1,234,568
        ThresholdAlertEvaluationPolicy policyUp = new ThresholdAlertEvaluationPolicy(createExactCalculator(new BigDecimal("1234567.5")));
        List<AlertDecision> decisionsUp = policyUp.evaluate("BUDGET", "budget:1", 1, null, spent, limit, month, evalTime);
        assertTrue(decisionsUp.get(1).isBreached());
        assertEquals(1_234_568L, decisionsUp.get(1).forecastAmount());

        // 1,234,567.4 -> rounds to 1,234,567
        ThresholdAlertEvaluationPolicy policyDown = new ThresholdAlertEvaluationPolicy(createExactCalculator(new BigDecimal("1234567.4")));
        List<AlertDecision> decisionsDown = policyDown.evaluate("BUDGET", "budget:1", 1, null, spent, limit, month, evalTime);
        assertTrue(decisionsDown.get(1).isBreached());
        assertEquals(1_234_567L, decisionsDown.get(1).forecastAmount());
    }
}
