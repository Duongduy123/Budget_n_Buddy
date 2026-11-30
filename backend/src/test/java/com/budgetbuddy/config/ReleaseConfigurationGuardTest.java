package com.budgetbuddy.config;

import org.junit.jupiter.api.Test;
import org.springframework.mock.env.MockEnvironment;

import java.util.List;

import static org.junit.jupiter.api.Assertions.*;

/** GB-05S.1: structural origin and effective-property policy (pure unit level; startup behavior is in ReleaseProfileStartupTest). */
class ReleaseConfigurationGuardTest {
    private MockEnvironment safe() {
        return new MockEnvironment().withProperty("budgetbuddy.security.secure-cookie", "true")
                .withProperty("budgetbuddy.security.docs-public", "false")
                .withProperty("springdoc.api-docs.enabled", "false").withProperty("springdoc.swagger-ui.enabled", "false")
                .withProperty("spring.jpa.hibernate.ddl-auto", "none").withProperty("spring.flyway.enabled", "true")
                .withProperty("spring.h2.console.enabled", "false")
                .withProperty("budgetbuddy.security.allowed-origins", "https://app.release.example");
    }

    @Test void validExplicitHttpsOriginsIncludingPortsAndCaseAreAccepted() {
        for (String ok : List.of("https://app.release.example", "https://app.release.example:8443", "HTTPS://App.Release.Example",
                "https://a.example, https://b.example:444", "https://10.20.30.40:8443", "https://[2001:db8::1]:8443"))
            assertEquals(List.of(), ReleaseConfigurationGuard.originProblems(ok), ok);
        assertEquals(List.of(), ReleaseConfigurationGuard.problems(safe()));
    }

    @Test void prohibitedOriginsAreRejectedStructurally() {
        for (String bad : List.of("http://app.release.example", "app.release.example", "ftp://app.release.example", "https://",
                "https://exa mple.com", "https://app_example", "*", "https://*.example.com", "https://app.example/*",
                "https://user:pw@app.example", "https://app.example/app", "https://app.example/", "https://app.example?x=1",
                "https://app.example#frag", "https://app.example:0", "https://app.example:99999",
                "https://localhost", "https://LOCALHOST:8443", "https://localhost.", "https://foo.localhost", "https://printer.local",
                "https://127.0.0.1", "https://127.1.2.3", "https://0.0.0.0", "https://169.254.169.254", "https://999.1.1.1",
                "https://2130706433", "https://0x7f.0.0.1", "https://[::1]", "https://[::]", "https://[::ffff:127.0.0.1]"))
            assertFalse(ReleaseConfigurationGuard.originProblems(bad).isEmpty(), "must reject: " + bad);
        for (String blank : new String[]{"", "   ", " , ,", null})
            assertFalse(ReleaseConfigurationGuard.originProblems(blank).isEmpty(), "blank list must be rejected");
        // One bad entry among good ones is still a failure, and the report names the entry without echoing the value.
        var mixed = ReleaseConfigurationGuard.originProblems("https://ok.example, http://bad.example");
        assertEquals(1, mixed.size());
        assertTrue(mixed.get(0).contains("entry #2") && !mixed.get(0).contains("bad.example"));
    }

    @Test void everyEffectiveSettingIsChecked() {
        String[][] overrides = {{"budgetbuddy.security.secure-cookie", "false"}, {"budgetbuddy.security.docs-public", "true"},
                {"springdoc.api-docs.enabled", "true"}, {"springdoc.swagger-ui.enabled", "true"}, {"spring.h2.console.enabled", "true"},
                {"spring.jpa.hibernate.ddl-auto", "update"}, {"spring.jpa.hibernate.ddl-auto", "validate"}, {"spring.flyway.enabled", "false"}};
        for (String[] o : overrides) {
            var env = safe().withProperty(o[0], o[1]);
            var problems = ReleaseConfigurationGuard.problems(env);
            assertEquals(1, problems.size(), o[0] + "=" + o[1] + " -> " + problems);
            assertTrue(problems.get(0).contains(o[0]));
        }
        // Absent settings are not silently accepted where the default would be unsafe.
        for (String key : List.of("budgetbuddy.security.secure-cookie", "budgetbuddy.security.docs-public", "springdoc.api-docs.enabled",
                "springdoc.swagger-ui.enabled", "spring.jpa.hibernate.ddl-auto", "spring.flyway.enabled")) {
            var env = new MockEnvironment();
            for (String k : List.of("budgetbuddy.security.secure-cookie", "budgetbuddy.security.docs-public", "springdoc.api-docs.enabled",
                    "springdoc.swagger-ui.enabled", "spring.jpa.hibernate.ddl-auto", "spring.flyway.enabled"))
                if (!k.equals(key)) env.setProperty(k, safe().getProperty(k));
            env.setProperty("budgetbuddy.security.allowed-origins", "https://app.release.example");
            assertEquals(1, ReleaseConfigurationGuard.problems(env).size(), "missing " + key);
        }
    }

    @Test void onlyTheReleaseProfileIsGuarded() {
        assertFalse(ReleaseConfigurationGuard.isRelease(new MockEnvironment()));
        var release = new MockEnvironment();
        release.setActiveProfiles("postgres", "release");
        assertTrue(ReleaseConfigurationGuard.isRelease(release));
    }
}
