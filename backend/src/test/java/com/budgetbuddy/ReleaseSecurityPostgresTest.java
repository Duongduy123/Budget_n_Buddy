package com.budgetbuddy;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.servlet.http.Cookie;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;

import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

/**
 * GB-05S: CSRF protection through the real security filter chain, with proof that rejected requests have no
 * financial effect, and that a validated bearer token keeps its exemption while arbitrary Authorization
 * headers do not.
 */
@SpringBootTest(properties = {"spring.datasource.url=${BB_TEST_DB_URL}", "spring.datasource.username=bb_test",
        "spring.datasource.password=bb_local_acceptance", "budgetbuddy.alert-worker.scheduler-enabled=false",
        "budgetbuddy.push.worker-enabled=false", "budgetbuddy.push.transport-mode=simulated", "budgetbuddy.ai.mode=simulated"})
@AutoConfigureMockMvc
@ActiveProfiles("postgres")
class ReleaseSecurityPostgresTest {
    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired JdbcTemplate db;

    record Account(int id, String bearer, Cookie session, String csrf, int wallet, int category) {}

    Account account() throws Exception {
        MvcResult token = mvc.perform(get("/api/auth/csrf")).andExpect(status().isOk()).andReturn();
        Cookie session = token.getResponse().getCookie("SESSION");
        String csrf = json.readTree(token.getResponse().getContentAsString()).path("token").asText();
        MvcResult registered = mvc.perform(post("/api/auth/register").cookie(session).header("X-XSRF-TOKEN", csrf)
                        .contentType("application/json").content(json.writeValueAsString(Map.of(
                                "name", "Security account", "email", UUID.randomUUID() + "@security.test", "password", "testPassword123"))))
                .andExpect(status().isOk()).andReturn();
        JsonNode body = json.readTree(registered.getResponse().getContentAsString());
        String bearer = body.path("token").asText();
        Cookie authenticated = registered.getResponse().getCookie("SESSION") != null ? registered.getResponse().getCookie("SESSION") : session;
        MvcResult wallet = mvc.perform(post("/api/wallets").header("Authorization", "Bearer " + bearer).contentType("application/json")
                .content("{\"name\":\"Security wallet\",\"balance\":100000,\"defaultWallet\":true}")).andReturn();
        assertTrue(wallet.getResponse().getStatus() < 300, wallet.getResponse().getContentAsString());
        int walletId = json.readTree(wallet.getResponse().getContentAsString()).path("id").asInt();
        int category = db.queryForObject("SELECT id FROM categories WHERE user_id IS NULL AND is_active=true LIMIT 1", Integer.class);
        return new Account(body.path("user").path("id").asInt(), bearer, authenticated, csrf, walletId, category);
    }

    String expense(Account a) {
        return "{\"categoryId\":" + a.category() + ",\"amount\":30000,\"date\":\"2026-12-01T10:00:00\",\"walletId\":" + a.wallet() + "}";
    }
    long balance(Account a) { return db.queryForObject("SELECT balance FROM wallets WHERE id=?", Long.class, a.wallet()); }
    int expenses(Account a) { return db.queryForObject("SELECT count(*) FROM transactions WHERE user_id=?", Integer.class, a.id()); }

    @Test void cookieUnsafeRequestsNeedAValidTokenAndRejectedRequestsHaveNoEffect() throws Exception {
        Account a = account();
        assertEquals(100000L, balance(a));
        mvc.perform(post("/api/transactions").cookie(a.session()).contentType("application/json").content(expense(a)))
                .andExpect(status().isForbidden());
        mvc.perform(post("/api/transactions").cookie(a.session()).header("X-XSRF-TOKEN", "not-the-token")
                .contentType("application/json").content(expense(a))).andExpect(status().isForbidden());
        mvc.perform(put("/api/auth/me").cookie(a.session()).contentType("application/json").content("{\"name\":\"Changed\"}"))
                .andExpect(status().isForbidden());
        assertEquals(0, expenses(a), "rejected requests create no expense");
        assertEquals(100000L, balance(a), "rejected requests leave the wallet unchanged");
        mvc.perform(post("/api/transactions").cookie(a.session()).header("X-XSRF-TOKEN", a.csrf())
                .contentType("application/json").content(expense(a))).andExpect(status().isCreated());
        assertEquals(1, expenses(a));
        assertEquals(70000L, balance(a));
    }

    @Test void validatedBearerKeepsItsExemptionButArbitraryAuthorizationHeadersDoNot() throws Exception {
        Account a = account();
        mvc.perform(post("/api/transactions").header("Authorization", "Bearer " + a.bearer())
                .contentType("application/json").content(expense(a))).andExpect(status().isCreated());
        assertEquals(1, expenses(a));
        // A valid session cookie plus an invalid bearer, a non-bearer scheme or an empty bearer must not bypass CSRF
        // (and must not authenticate): no effect, never 2xx.
        for (String header : List.of("Bearer garbage", "Basic Zm9vOmJhcg==", "Bearer ", "bearer " + a.bearer())) {
            int status = mvc.perform(post("/api/transactions").cookie(a.session()).header("Authorization", header)
                    .contentType("application/json").content(expense(a))).andReturn().getResponse().getStatus();
            assertTrue(status == 401 || status == 403, "header '" + header.substring(0, Math.min(10, header.length())) + "' gave " + status);
        }
        assertEquals(1, expenses(a));
        assertEquals(70000L, balance(a));
        // Arbitrary bearer on a public unsafe endpoint gets no exemption either.
        mvc.perform(post("/api/auth/login").header("Authorization", "Bearer garbage").contentType("application/json")
                .content("{\"email\":\"x@y.test\",\"password\":\"whatever123\"}")).andExpect(status().isForbidden());
    }

    @Test void registerLoginLogoutAndTokenAcquisitionRemainUsable() throws Exception {
        MvcResult token = mvc.perform(get("/api/auth/csrf")).andExpect(status().isOk()).andReturn();
        Cookie session = token.getResponse().getCookie("SESSION");
        String csrf = json.readTree(token.getResponse().getContentAsString()).path("token").asText();
        String email = UUID.randomUUID() + "@flow.test";
        String credentials = json.writeValueAsString(Map.of("name", "Flow", "email", email, "password", "testPassword123"));
        mvc.perform(post("/api/auth/register").contentType("application/json").content(credentials)).andExpect(status().isForbidden());
        MvcResult registered = mvc.perform(post("/api/auth/register").cookie(session).header("X-XSRF-TOKEN", csrf)
                .contentType("application/json").content(credentials)).andExpect(status().isOk()).andReturn();
        // Registration binds a new authenticated session: a client must fetch a fresh token for it before the next unsafe call.
        Cookie renewed = registered.getResponse().getCookie("SESSION") != null ? registered.getResponse().getCookie("SESSION") : session;
        MvcResult refreshed = mvc.perform(get("/api/auth/csrf").cookie(renewed)).andExpect(status().isOk()).andReturn();
        csrf = json.readTree(refreshed.getResponse().getContentAsString()).path("token").asText();
        session = refreshed.getResponse().getCookie("SESSION") != null ? refreshed.getResponse().getCookie("SESSION") : renewed;
        MvcResult login = mvc.perform(post("/api/auth/login").cookie(session).header("X-XSRF-TOKEN", csrf)
                .contentType("application/json").content(json.writeValueAsString(Map.of("email", email, "password", "testPassword123"))))
                .andExpect(status().isOk()).andReturn();
        String bearer = json.readTree(login.getResponse().getContentAsString()).path("token").asText();
        mvc.perform(get("/api/auth/me").header("Authorization", "Bearer " + bearer)).andExpect(status().isOk());
        mvc.perform(post("/api/auth/logout").header("Authorization", "Bearer " + bearer)).andExpect(status().isNoContent());
        mvc.perform(get("/api/auth/me").header("Authorization", "Bearer " + bearer)).andExpect(status().isUnauthorized());
    }
}
