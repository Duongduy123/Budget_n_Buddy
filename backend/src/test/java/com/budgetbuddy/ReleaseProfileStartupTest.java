package com.budgetbuddy;

import org.junit.jupiter.api.Test;
import org.springframework.boot.builder.SpringApplicationBuilder;
import org.springframework.context.ConfigurableApplicationContext;

import java.util.ArrayList;
import java.util.List;

import static org.junit.jupiter.api.Assertions.*;

/**
 * GB-05S.1: real application-context startup under profile {@code postgres,release} with command-line overrides.
 * These are startup-property assertions only; they are not browser or deployment evidence.
 */
class ReleaseProfileStartupTest {
    private static final String OK_ORIGIN = "https://app.release.example";

    /** Returns null when the context started (and is closed again), else the root-cause message. */
    private String start(String... overrides) {
        String url = System.getenv("BB_TEST_DB_URL");
        assertNotNull(url, "BB_TEST_DB_URL must point at a disposable database");
        List<String> args = new ArrayList<>(List.of("--spring.datasource.url=" + url, "--spring.datasource.username=bb_test",
                "--spring.datasource.password=bb_local_acceptance", "--server.port=0", "--budgetbuddy.alert-worker.scheduler-enabled=false",
                "--budgetbuddy.push.worker-enabled=false", "--budgetbuddy.push.transport-mode=simulated", "--budgetbuddy.ai.mode=simulated"));
        // Repeated command-line keys are comma-joined by Spring, so the default origin is added only when not overridden.
        boolean originOverridden = false;
        for (String o : overrides) { args.add("--" + o); originOverridden |= o.startsWith("budgetbuddy.security.allowed-origins="); }
        if (!originOverridden) args.add("--budgetbuddy.security.allowed-origins=" + OK_ORIGIN);
        try (ConfigurableApplicationContext ctx = new SpringApplicationBuilder(BudgetBuddyApplication.class)
                .profiles("postgres", "release").run(args.toArray(new String[0]))) {
            return null;
        } catch (Exception e) {
            Throwable root = e;
            while (root.getCause() != null) root = root.getCause();
            return String.valueOf(root.getMessage());
        }
    }

    private void assertRefused(String expectedKey, String... overrides) {
        String message = start(overrides);
        assertNotNull(message, "startup must be refused for " + String.join(",", overrides));
        assertTrue(message.contains("Release profile is not release-safe") && message.contains(expectedKey), message);
    }

    @Test void explicitHttpsConfigurationStarts() {
        assertNull(start());
        assertNull(start("budgetbuddy.security.allowed-origins=https://app.release.example:8443,https://admin.release.example"));
    }

    @Test void unsafeOriginsRefuseStartup() {
        String key = "budgetbuddy.security.allowed-origins";
        for (String origin : List.of("http://app.release.example", "https://exa mple.com", "https://localhost", "https://LOCALHOST:8443",
                "https://127.0.0.1", "https://[::1]", "*", "https://*.release.example", "   ", "https://user:pw@app.release.example",
                "https://app.release.example/path"))
            assertRefused(key, key + "=" + origin);
    }

    @Test void unsafeSecurityAndSchemaOverridesRefuseStartup() {
        assertRefused("spring.h2.console.enabled", "spring.h2.console.enabled=true");
        assertRefused("budgetbuddy.security.secure-cookie", "budgetbuddy.security.secure-cookie=false");
        assertRefused("budgetbuddy.security.docs-public", "budgetbuddy.security.docs-public=true");
        assertRefused("springdoc.api-docs.enabled", "springdoc.api-docs.enabled=true");
        assertRefused("springdoc.swagger-ui.enabled", "springdoc.swagger-ui.enabled=true");
        assertRefused("spring.jpa.hibernate.ddl-auto", "spring.jpa.hibernate.ddl-auto=update");
        assertRefused("spring.flyway.enabled", "spring.flyway.enabled=false");
    }
}
