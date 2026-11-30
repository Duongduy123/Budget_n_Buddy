package com.budgetbuddy;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.core.env.Environment;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

/** GB-05S: effective configuration under the "release" profile (HTTP level; not a browser verification). */
@SpringBootTest(properties = {"spring.datasource.url=${BB_TEST_DB_URL}", "spring.datasource.username=bb_test",
        "spring.datasource.password=bb_local_acceptance", "budgetbuddy.alert-worker.scheduler-enabled=false",
        "budgetbuddy.push.worker-enabled=false", "budgetbuddy.push.transport-mode=simulated", "budgetbuddy.ai.mode=simulated",
        "budgetbuddy.security.allowed-origins=https://app.release.example"})
@AutoConfigureMockMvc
@ActiveProfiles({"postgres", "release"})
class ReleaseProfileSecurityPostgresTest {
    @Autowired MockMvc mvc;
    @Autowired Environment environment;

    @Test void releaseProfileHasSecureCookieDeniedFramingAndNoPublicDocs() throws Exception {
        MvcResult csrf = mvc.perform(get("/api/auth/csrf")).andExpect(status().isOk())
                .andExpect(header().string("X-Frame-Options", "DENY")).andReturn();
        String cookie = csrf.getResponse().getHeader("Set-Cookie");
        assertNotNull(cookie);
        assertTrue(cookie.contains("Secure") && cookie.contains("HttpOnly") && cookie.contains("SameSite=Lax"), "cookie attributes");
        for (String docs : new String[]{"/v3/api-docs", "/swagger-ui.html", "/swagger-ui/index.html", "/h2-console"}) {
            int status = mvc.perform(get(docs)).andReturn().getResponse().getStatus();
            assertTrue(status == 401 || status == 404, docs + " must not be publicly served, was " + status);
        }
        assertEquals("none", environment.getProperty("spring.jpa.hibernate.ddl-auto"));
        assertEquals("true", environment.getProperty("spring.flyway.enabled"));
        assertEquals("false", environment.getProperty("spring.h2.console.enabled"));
    }

    @Test void corsAllowsOnlyTheExplicitTrustedOrigin() throws Exception {
        mvc.perform(options("/api/auth/login").header("Origin", "https://app.release.example")
                        .header("Access-Control-Request-Method", "POST").header("Access-Control-Request-Headers", "x-xsrf-token"))
                .andExpect(status().isOk()).andExpect(header().string("Access-Control-Allow-Origin", "https://app.release.example"))
                .andExpect(header().string("Access-Control-Allow-Credentials", "true"));
        mvc.perform(options("/api/auth/login").header("Origin", "http://localhost:3000").header("Access-Control-Request-Method", "POST"))
                .andExpect(status().isForbidden());
        mvc.perform(options("/api/auth/login").header("Origin", "https://evil.example").header("Access-Control-Request-Method", "POST"))
                .andExpect(status().isForbidden());
    }
}
