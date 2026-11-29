package com.budgetbuddy;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.springframework.boot.builder.SpringApplicationBuilder;
import org.springframework.boot.test.web.client.TestRestTemplate;
import org.springframework.boot.web.servlet.context.ServletWebServerApplicationContext;
import org.springframework.context.ConfigurableApplicationContext;
import org.springframework.http.*;

import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;

class RestartPersistencePostgresTest {
    private final ObjectMapper json = new ObjectMapper();
    private final TestRestTemplate http = new TestRestTemplate();

    private ConfigurableApplicationContext start() {
        return new SpringApplicationBuilder(BudgetBuddyApplication.class).run(
                "--server.port=0", "--spring.profiles.active=postgres",
                "--spring.datasource.url=jdbc:postgresql://localhost:55432/bb_test",
                "--spring.datasource.username=bb_test", "--spring.datasource.password=bb_local_acceptance",
                "--budgetbuddy.alert-worker.enabled=false", "--budgetbuddy.alert-worker.scheduler-enabled=false",
                "--budgetbuddy.push.worker-enabled=false", "--budgetbuddy.push.transport-mode=simulated",
                "--budgetbuddy.ai.mode=simulated");
    }

    private String base(ConfigurableApplicationContext context) {
        int port = ((ServletWebServerApplicationContext) context).getWebServer().getPort();
        return "http://localhost:" + port + "/api";
    }

    @Test
    void committedBudgetWalletAndBearerSurviveServerRestart() throws Exception {
        String token;
        int wallet;
        try (ConfigurableApplicationContext first = start()) {
            String base = base(first);
            ResponseEntity<String> csrf = http.getForEntity(base + "/auth/csrf", String.class);
            HttpHeaders headers = new HttpHeaders();
            headers.setContentType(MediaType.APPLICATION_JSON);
            headers.set("X-XSRF-TOKEN", json.readTree(csrf.getBody()).path("token").asText());
            List<String> cookies = csrf.getHeaders().get(HttpHeaders.SET_COOKIE);
            assertNotNull(cookies);
            headers.set(HttpHeaders.COOKIE, cookies.get(0).split(";", 2)[0]);
            ResponseEntity<String> registration = http.postForEntity(base + "/auth/register",
                    new HttpEntity<>(Map.of("name", "Restart acceptance", "email", UUID.randomUUID() + "@test.invalid",
                            "password", "Acceptance123!"), headers), String.class);
            assertEquals(200, registration.getStatusCode().value());
            token = json.readTree(registration.getBody()).path("token").asText();
            headers = bearer(token);
            ResponseEntity<String> created = http.postForEntity(base + "/budgets",
                    new HttpEntity<>(Map.of("year", 2026, "month", 11, "totalLimit", 1000000,
                            "categoryLimits", List.of()), headers), String.class);
            assertEquals(201, created.getStatusCode().value());
            ResponseEntity<String> createdWallet = http.postForEntity(base + "/wallets",
                    new HttpEntity<>(Map.of("name", "Cash", "balance", 123456), headers), String.class);
            assertEquals(201, createdWallet.getStatusCode().value());
            wallet = json.readTree(createdWallet.getBody()).path("id").asInt();
        }
        try (ConfigurableApplicationContext second = start()) {
            String base = base(second);
            ResponseEntity<String> response = http.exchange(base + "/budgets/month?year=2026&month=11",
                    HttpMethod.GET, new HttpEntity<>(bearer(token)), String.class);
            assertEquals(200, response.getStatusCode().value());
            JsonNode budget = json.readTree(response.getBody());
            assertEquals(2026, budget.path("year").asInt());
            assertEquals(11, budget.path("month").asInt());
            assertEquals(1000000, budget.path("totalLimit").asInt());
            assertTrue(budget.path("categoryLimits").isEmpty());
            ResponseEntity<String> balance = http.exchange(base + "/wallets/" + wallet,
                    HttpMethod.GET, new HttpEntity<>(bearer(token)), String.class);
            assertEquals(200, balance.getStatusCode().value());
            assertEquals(123456, json.readTree(balance.getBody()).path("balance").asInt());
        }
    }

    private HttpHeaders bearer(String token) {
        HttpHeaders headers = new HttpHeaders();
        headers.setContentType(MediaType.APPLICATION_JSON);
        headers.setBearerAuth(token);
        return headers;
    }
}
