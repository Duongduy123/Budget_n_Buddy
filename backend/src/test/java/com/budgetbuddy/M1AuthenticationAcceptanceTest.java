package com.budgetbuddy;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.mock.web.MockHttpSession;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.transaction.annotation.Transactional;

import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest(properties = {
        "spring.datasource.url=jdbc:postgresql://localhost:55432/bb_test",
        "spring.datasource.username=bb_test", "spring.datasource.password=bb_local_acceptance",
        "spring.datasource.driver-class-name=org.postgresql.Driver",
        "spring.jpa.hibernate.ddl-auto=validate", "spring.flyway.enabled=true",
        "budgetbuddy.alert-worker.scheduler-enabled=false", "budgetbuddy.push.worker-enabled=false",
        "budgetbuddy.push.transport-mode=simulated", "budgetbuddy.ai.mode=simulated"
})
@AutoConfigureMockMvc
@org.springframework.test.context.ActiveProfiles("postgres")
@Transactional
class M1AuthenticationAcceptanceTest {
    @Autowired MockMvc mvc;
    @Autowired ObjectMapper mapper;
    @Autowired JdbcTemplate database;
    @Autowired jakarta.persistence.EntityManager entityManager;

    private record Account(int id, String token, jakarta.servlet.http.Cookie session, String csrf) {}

    private Account register() throws Exception {
        MvcResult csrfResult = mvc.perform(get("/api/auth/csrf")).andExpect(status().isOk()).andReturn();
        jakarta.servlet.http.Cookie session = csrfResult.getResponse().getCookie("SESSION");
        assertNotNull(session);
        String csrf = mapper.readTree(csrfResult.getResponse().getContentAsString()).path("token").asText();
        MvcResult result = mvc.perform(post("/api/auth/register").cookie(session).header("X-XSRF-TOKEN", csrf)
                        .contentType("application/json").content(mapper.writeValueAsString(Map.of(
                                "name", "Acceptance account", "email", UUID.randomUUID() + "@example.test", "password", "testPassword123"))))
                .andExpect(status().isOk()).andReturn();
        JsonNode body = mapper.readTree(result.getResponse().getContentAsString());
        return new Account(body.path("user").path("id").asInt(), body.path("token").asText(), result.getResponse().getCookie("SESSION"), csrf);
    }

    @Test
    void protectedEndpointsRejectAnonymousIdentityClaims() throws Exception {
        for (String path : new String[]{"/api/wallets", "/api/budgets", "/api/categories", "/api/transactions",
                "/api/trips", "/api/templates", "/api/notifications", "/api/ai/buddy/plans", "/api/auth/me"}) {
            mvc.perform(get(path).param("userId", "1")).andExpect(status().isUnauthorized());
        }
        mvc.perform(post("/api/expenses/parse").contentType("application/json").content("{\"text\":\"45k\"}"))
                .andExpect(status().isUnauthorized());
        mvc.perform(post("/api/ai/buddy/execute-action").contentType("application/json").content("{}"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void cookieWritesRequireCsrfAndBearerOverridesCookieOnlyWhenValid() throws Exception {
        Account a = register();
        mvc.perform(put("/api/auth/me").cookie(a.session()).contentType("application/json").content("{\"name\":\"Changed\"}"))
                .andExpect(status().isForbidden());
        mvc.perform(put("/api/auth/me").cookie(a.session()).header("X-XSRF-TOKEN", a.csrf())
                        .contentType("application/json").content("{\"name\":\"Changed\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.name").value("Changed"));
        mvc.perform(get("/api/auth/me").cookie(a.session()).header("Authorization", "Bearer invalid"))
                .andExpect(status().isUnauthorized());
        mvc.perform(put("/api/auth/me").header("Authorization", "Bearer " + a.token())
                        .contentType("application/json").content("{\"name\":\"Mobile\"}"))
                .andExpect(status().isOk());
    }

    @Test
    void realAccountsCannotOverrideWalletProfileOrCategoryOwnership() throws Exception {
        Account a = register();
        Account b = register();
        mvc.perform(get("/api/auth/me").cookie(a.session()).header("Authorization", "Bearer " + b.token()))
                .andExpect(status().isOk()).andExpect(jsonPath("$.id").value(b.id()));
        mvc.perform(get("/api/transactions").header("Authorization", "Bearer " + a.token()).param("userId", String.valueOf(b.id())))
                .andExpect(status().isOk()).andExpect(content().json("[]"));
        mvc.perform(get("/api/auth/users/" + b.id()).header("Authorization", "Bearer " + a.token()))
                .andExpect(status().isForbidden());
        mvc.perform(put("/api/auth/users/" + b.id()).header("Authorization", "Bearer " + a.token())
                        .contentType("application/json").content("{\"name\":\"Hijacked\"}"))
                .andExpect(status().isForbidden());
        MvcResult walletResult = mvc.perform(post("/api/wallets").header("Authorization", "Bearer " + b.token())
                        .contentType("application/json").content(mapper.writeValueAsString(Map.of("userId", a.id(), "name", "Wallet B", "walletType", "CASH", "balance", 100000))))
                .andExpect(status().isCreated()).andReturn();
        int walletId = mapper.readTree(walletResult.getResponse().getContentAsString()).path("id").asInt();
        assertEquals(b.id(), database.queryForObject("SELECT user_id FROM wallets WHERE id=?", Integer.class, walletId));
        mvc.perform(get("/api/wallets/" + walletId).header("Authorization", "Bearer " + a.token()).param("userId", String.valueOf(b.id())))
                .andExpect(status().is4xxClientError());
        mvc.perform(delete("/api/wallets/" + walletId).header("Authorization", "Bearer " + a.token()).param("userId", String.valueOf(b.id())))
                .andExpect(status().is4xxClientError());
        mvc.perform(get("/api/categories").header("Authorization", "Bearer " + a.token()))
                .andExpect(status().isOk()).andExpect(jsonPath("$[0].id").isNumber());
        assertEquals(0, database.queryForObject("SELECT COUNT(*) FROM transactions WHERE user_id=?", Integer.class, a.id()));
        assertEquals(0, database.queryForObject("SELECT COUNT(*) FROM budgets WHERE user_id=?", Integer.class, a.id()));
    }

    @Test
    void accountDeletionPreservesOwnedEventsAndSettledGroupHistory() throws Exception {
        Account owner = register();
        Account participant = register();
        int category = database.queryForObject("SELECT MIN(id) FROM categories WHERE user_id IS NULL", Integer.class);
        MvcResult eventResult = mvc.perform(post("/api/events").header("Authorization", "Bearer " + owner.token())
                        .contentType("application/json").content("{\"name\":\"Retained history\",\"startDate\":\"2026-11-07\",\"endDate\":\"2026-11-08\",\"totalLimit\":400000}"))
                .andExpect(status().isCreated()).andReturn();
        int event = mapper.readTree(eventResult.getResponse().getContentAsString()).path("id").asInt();
        String email = database.queryForObject("SELECT email FROM users WHERE id=?", String.class, participant.id());
        mvc.perform(post("/api/events/" + event + "/members").header("Authorization", "Bearer " + owner.token())
                        .contentType("application/json").content(mapper.writeValueAsString(Map.of("email", email))))
                .andExpect(status().isCreated());
        mvc.perform(post("/api/transactions").header("Authorization", "Bearer " + owner.token())
                        .contentType("application/json").content(mapper.writeValueAsString(Map.of(
                                "categoryId", category, "amount", 100001, "date", "2026-11-07T18:00:00", "tripId", event,
                                "splitMode", "EQUAL", "participantUserIds", java.util.List.of(owner.id(), participant.id())))))
                .andExpect(status().isCreated());
        mvc.perform(post("/api/events/" + event + "/settle").header("Authorization", "Bearer " + owner.token())
                        .contentType("application/json").content(mapper.writeValueAsString(Map.of("memberUserId", participant.id()))))
                .andExpect(status().isConflict());
        entityManager.flush();
        // Historical manual settlement fixture; the retired endpoint cannot create one.
        database.update("UPDATE event_expense_splits SET is_settled=true,legacy_settled=true,settled_at=CURRENT_TIMESTAMP WHERE trip_id=? AND user_id=?", event, participant.id());
        mvc.perform(delete("/api/auth/users/" + participant.id()).header("Authorization", "Bearer " + participant.token()))
                .andExpect(status().isNoContent());
        mvc.perform(delete("/api/auth/users/" + owner.id()).header("Authorization", "Bearer " + owner.token()))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.message").value(org.hamcrest.Matchers.containsString("Transfer ownership")));
        assertEquals(1, database.queryForObject("SELECT COUNT(*) FROM trips WHERE id=?", Integer.class, event));
        assertEquals(2, database.queryForObject("SELECT COUNT(*) FROM event_expense_splits WHERE trip_id=?", Integer.class, event));
        assertEquals(1, database.queryForObject("SELECT COUNT(*) FROM event_expense_splits WHERE trip_id=? AND user_id=? AND is_settled", Integer.class, event, participant.id()));
        assertEquals(2, database.queryForObject("SELECT COUNT(*) FROM users WHERE id IN (?,?)", Integer.class, owner.id(), participant.id()));
        Account independent = register();
        mvc.perform(delete("/api/auth/users/" + independent.id()).header("Authorization", "Bearer " + independent.token()))
                .andExpect(status().isNoContent());
        entityManager.flush();
        assertEquals(1, database.queryForObject("SELECT COUNT(*) FROM users WHERE id=? AND deleted_at IS NOT NULL", Integer.class, independent.id()));
    }

    @Test
    void bearerExpiryAndLogoutRevokeDatabaseCredentials() throws Exception {
        Account a = register();
        database.update("UPDATE auth_bearer_tokens SET expires_at=clock_timestamp()-interval '1 second' WHERE user_id=?", a.id());
        mvc.perform(get("/api/auth/me").header("Authorization", "Bearer " + a.token())).andExpect(status().isUnauthorized());
        Account b = register();
        mvc.perform(post("/api/auth/logout").header("Authorization", "Bearer " + b.token())).andExpect(status().isNoContent());
        mvc.perform(get("/api/auth/me").header("Authorization", "Bearer " + b.token())).andExpect(status().isUnauthorized());
        assertEquals(0, database.queryForObject("SELECT COUNT(*) FROM auth_bearer_tokens WHERE user_id=?", Integer.class, b.id()));
        Account cookieOnly = register();
        mvc.perform(post("/api/auth/logout").cookie(cookieOnly.session()).header("X-XSRF-TOKEN", cookieOnly.csrf()))
                .andExpect(status().isNoContent());
        mvc.perform(get("/api/auth/me").header("Authorization", "Bearer " + cookieOnly.token()))
                .andExpect(status().isUnauthorized());
    }
}
