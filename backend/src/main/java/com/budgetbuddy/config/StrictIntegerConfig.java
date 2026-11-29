package com.budgetbuddy.config;

import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.boot.autoconfigure.jackson.Jackson2ObjectMapperBuilderCustomizer;
import com.budgetbuddy.payment.WholeVndDeserializer;

/** Prevent monetary DTOs from silently coercing fractional or string JSON values. */
@Configuration
public class StrictIntegerConfig {
    @Bean
    public Jackson2ObjectMapperBuilderCustomizer strictLongInputs() {
        return builder -> {
            builder.deserializerByType(Long.class, new WholeVndDeserializer());
            builder.deserializerByType(long.class, new WholeVndDeserializer());
        };
    }
}
