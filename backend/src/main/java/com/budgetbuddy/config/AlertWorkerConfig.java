package com.budgetbuddy.config;

import org.springframework.context.annotation.Configuration;
import org.springframework.scheduling.annotation.EnableScheduling;

/**
 * Spring configuration enabling scheduled background task processing for the Alert Worker.
 */
@Configuration
@EnableScheduling
public class AlertWorkerConfig {
}

