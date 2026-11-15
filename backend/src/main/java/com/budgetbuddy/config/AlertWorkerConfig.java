package com.budgetbuddy.config;

import com.budgetbuddy.service.alert.AlertEvaluationPolicy;
import com.budgetbuddy.service.alert.LinearRunRateForecastCalculator;
import com.budgetbuddy.service.alert.ThresholdAlertEvaluationPolicy;
import org.springframework.boot.autoconfigure.condition.ConditionalOnMissingBean;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.scheduling.annotation.EnableScheduling;

/**
 * Spring configuration enabling scheduled background task processing and
 * configuring the deterministic Alert Evaluation Policy with Linear Run-Rate forecasting (Slice 4F.1).
 */
@Configuration
@EnableScheduling
public class AlertWorkerConfig {

    @Bean
    @ConditionalOnMissingBean
    public ThresholdAlertEvaluationPolicy.ForecastCalculator forecastCalculator() {
        return new LinearRunRateForecastCalculator();
    }

    @Bean
    @ConditionalOnMissingBean
    public AlertEvaluationPolicy alertEvaluationPolicy(ThresholdAlertEvaluationPolicy.ForecastCalculator forecastCalculator) {
        return new ThresholdAlertEvaluationPolicy(forecastCalculator);
    }
}
