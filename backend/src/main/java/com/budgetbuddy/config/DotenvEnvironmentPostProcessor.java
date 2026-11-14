package com.budgetbuddy.config;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.context.config.ConfigDataEnvironmentPostProcessor;
import org.springframework.boot.env.EnvironmentPostProcessor;
import org.springframework.core.Ordered;
import org.springframework.core.env.ConfigurableEnvironment;
import org.springframework.core.env.MapPropertySource;
import org.springframework.core.env.StandardEnvironment;
import org.springframework.core.env.SystemEnvironmentPropertySource;

import java.util.Map;

/**
 * Spring Boot EnvironmentPostProcessor that automatically loads backend/.env or .env
 * into the Spring Environment.
 *
 * Effective Precedence:
 * 1. Command-line arguments
 * 2. JVM System Properties
 * 3. OS Environment Variables (systemEnvironment)
 * 4. Local .env properties (dotenvProperties)
 * 5. application.properties defaults (applicationConfig)
 */
public class DotenvEnvironmentPostProcessor implements EnvironmentPostProcessor, Ordered {

    public static final String PROPERTY_SOURCE_NAME = "dotenvProperties";

    @Override
    public void postProcessEnvironment(ConfigurableEnvironment environment, SpringApplication application) {
        Map<String, Object> envProperties = DotenvLoader.load();
        if (!envProperties.isEmpty()) {
            java.util.Map<String, Object> combined = new java.util.LinkedHashMap<>(envProperties);
            for (Map.Entry<String, Object> entry : envProperties.entrySet()) {
                String k = entry.getKey();
                String dotKey = k.toLowerCase().replace('_', '.');
                combined.putIfAbsent(dotKey, entry.getValue());
                if (dotKey.startsWith("budgetbuddy.push.")) {
                    String pushKey = dotKey.replace("budgetbuddy.push.fcm.credentials.path", "budgetbuddy.push.fcm-credentials-path")
                                           .replace("budgetbuddy.push.fcm.credentials.json", "budgetbuddy.push.fcm-credentials-json")
                                           .replace("budgetbuddy.push.fcm.project.id", "budgetbuddy.push.fcm-project-id");
                    combined.putIfAbsent(pushKey, entry.getValue());
                }
            }

            if (environment.getPropertySources().contains(StandardEnvironment.SYSTEM_ENVIRONMENT_PROPERTY_SOURCE_NAME)) {
                environment.getPropertySources().addAfter(
                        StandardEnvironment.SYSTEM_ENVIRONMENT_PROPERTY_SOURCE_NAME,
                        new SystemEnvironmentPropertySource(PROPERTY_SOURCE_NAME, combined)
                );
            } else {
                environment.getPropertySources().addLast(new SystemEnvironmentPropertySource(PROPERTY_SOURCE_NAME, combined));
            }
        }
    }

    @Override
    public int getOrder() {
        // Run immediately after ConfigDataEnvironmentPostProcessor to ensure it positions
        // above applicationConfig while remaining subordinate to systemEnvironment
        return ConfigDataEnvironmentPostProcessor.ORDER + 1;
    }
}
