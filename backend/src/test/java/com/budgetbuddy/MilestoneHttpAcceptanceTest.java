package com.budgetbuddy;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.client.TestRestTemplate;
import org.springframework.http.*;
import org.springframework.test.context.ActiveProfiles;

import java.util.*;

import static org.junit.jupiter.api.Assertions.*;

/** Real HTTP requests and independent commits against the dedicated PostgreSQL acceptance database. */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT, properties = {
        "spring.datasource.url=${BB_ACCEPTANCE_DB_URL:jdbc:postgresql://localhost:55432/bb_test}",
        "spring.datasource.username=${BB_ACCEPTANCE_DB_USER:bb_test}",
        "spring.datasource.password=${BB_ACCEPTANCE_DB_PASSWORD:bb_local_acceptance}",
        "spring.jpa.hibernate.ddl-auto=validate", "budgetbuddy.alert-worker.scheduler-enabled=false",
        "budgetbuddy.push.worker-enabled=false", "budgetbuddy.push.transport-mode=simulated", "budgetbuddy.ai.mode=simulated",
        "logging.level.org.springframework=INFO", "logging.level.org.springframework.boot.autoconfigure=WARN",
        "logging.level.com.budgetbuddy=INFO"
})
@ActiveProfiles("postgres")
class MilestoneHttpAcceptanceTest {
    @Autowired org.springframework.jdbc.core.JdbcTemplate jdbc;

    @Test void ownWalletTransferRejectsCoercedMoneyAtHttpBoundary() throws Exception {
        Account actor=register();
        int from=request(HttpMethod.POST,"/api/wallets",actor,Map.of("name","From","balance",100000),201).path("id").asInt();
        int to=request(HttpMethod.POST,"/api/wallets",actor,Map.of("name","To","balance",0),201).path("id").asInt();
        for(Object value:List.of(40000.9,40000.0,"40000",new java.math.BigInteger("9223372036854775808"))) {
            request(HttpMethod.POST,"/api/wallets/transfer",actor,Map.of("fromWalletId",from,"toWalletId",to,"amount",value,"idempotencyKey","invalid"),400);
        }
        assertEquals(100000L,jdbc.queryForObject("SELECT balance FROM wallets WHERE id=?",Long.class,from));
        assertEquals(0L,jdbc.queryForObject("SELECT balance FROM wallets WHERE id=?",Long.class,to));
        assertEquals(0,jdbc.queryForObject("SELECT count(*) FROM wallet_transfers WHERE user_id=?",Integer.class,actor.id()));
    }

    @Test void aiActionsRejectFractionalMoneyAndPreserveSavedPlanItems() throws Exception {
        Account actor = register();
        int category = request(HttpMethod.GET,"/api/categories",actor,null,200).get(0).path("id").asInt();
        int wallet = request(HttpMethod.POST,"/api/wallets",actor,Map.of("name","AI source","balance",100000),201).path("id").asInt();
        request(HttpMethod.POST,"/api/ai/buddy/execute-action",actor,Map.of("actionType","CREATE_TRANSACTION",
                "payload",Map.of("amount",40000.9,"walletId",wallet)),400);
        request(HttpMethod.POST,"/api/ai/buddy/execute-action",actor,Map.of("actionType","CREATE_EVENT_BUDGET",
                "payload",Map.of("totalLimit",40000.9)),400);
        assertEquals(100000L,jdbc.queryForObject("SELECT balance FROM wallets WHERE id=?",Long.class,wallet));
        assertEquals(0,jdbc.queryForObject("SELECT count(*) FROM transactions WHERE user_id=?",Integer.class,actor.id()));
        assertEquals(0,jdbc.queryForObject("SELECT count(*) FROM trips WHERE created_by=?",Integer.class,actor.id()));
        assertEquals(0,jdbc.queryForObject("SELECT count(*) FROM notifications WHERE user_id=?",Integer.class,actor.id()));
        Map<String,Object> item = Map.of("activityTitle","Lunch","timeSlot","12:00","estimatedAmount",40000,"categoryId",category);
        JsonNode saved = request(HttpMethod.POST,"/api/ai/buddy/execute-action",actor,Map.of("actionType","SAVE_PLAN",
                "payload",Map.of("mode","CREATE","planDate","2026-11-29","idempotencyKey","http-create","title","Day","totalBudget",100000,"allocatedAmount",40000,"items",List.of(item))),200);
        int plan = saved.path("planId").asInt();
        assertEquals(1,jdbc.queryForObject("SELECT count(*) FROM daily_plan_items WHERE plan_id=?",Integer.class,plan));
        for (Object title : Arrays.asList(null, 123, Map.of("a",1), " ", "x".repeat(256))) {
            var payload = new HashMap<String,Object>(Map.of("mode","REPLACE","planDate","2026-11-29",
                "idempotencyKey","invalid-title","expectedVersion",0,"totalBudget",100000,"items",List.of(item)));
            payload.put("title",title);
            request(HttpMethod.POST,"/api/ai/buddy/execute-action",actor,Map.of("actionType","SAVE_PLAN","payload",payload),400);
        }
        assertEquals(0L,jdbc.queryForObject("SELECT version FROM daily_plans WHERE id=?",Long.class,plan));
        assertEquals(1,jdbc.queryForObject("SELECT count(*) FROM daily_plan_requests WHERE user_id=?",Integer.class,actor.id()));

        request(HttpMethod.POST,"/api/ai/buddy/execute-action",actor,Map.of("actionType","SAVE_PLAN",
                "payload",Map.of("totalBudget",100000,"allocatedAmount",0)),400);
        request(HttpMethod.POST,"/api/ai/buddy/execute-action",actor,Map.of("actionType","SAVE_PLAN",
                "payload",Map.of("totalBudget",100000,"allocatedAmount",1,"items",List.of(item))),400);
        assertEquals(40000L,jdbc.queryForObject("SELECT estimated_amount FROM daily_plan_items WHERE plan_id=?",Long.class,plan));
        assertEquals("Day",jdbc.queryForObject("SELECT title FROM daily_plans WHERE id=?",String.class,plan));
        var second = Map.of("activityTitle","Game","timeSlot","15:00","estimatedAmount",20000,"categoryId",category);
        request(HttpMethod.POST,"/api/ai/buddy/execute-action",actor,Map.of("actionType","SAVE_PLAN",
                "payload",Map.of("mode","REPLACE","planDate","2026-11-29","idempotencyKey","http-replace","expectedVersion",0,"title","Updated","totalBudget",100000,"allocatedAmount",60000,"items",List.of(item,second))),200);
        assertEquals(2,jdbc.queryForObject("SELECT count(*) FROM daily_plan_items WHERE plan_id=?",Integer.class,plan));
        assertEquals(60000L,jdbc.queryForObject("SELECT sum(estimated_amount) FROM daily_plan_items WHERE plan_id=?",Long.class,plan));
        JsonNode detail=request(HttpMethod.GET,"/api/ai/buddy/plans/day?date=2026-11-29",actor,null,200);
        assertEquals(1,detail.path("plan").path("version").asLong());
        assertEquals(2,detail.path("items").size());
        Map<String,Object> appendBody=Map.of("actionType","SAVE_PLAN","payload",Map.of("mode","APPEND","planDate","2026-11-29",
                "idempotencyKey","http-append","expectedVersion",1,"title","Day","totalBudget",100000,"items",List.of(second)));
        JsonNode appended=request(HttpMethod.POST,"/api/ai/buddy/execute-action",actor,appendBody,200);
        assertEquals(appended,request(HttpMethod.POST,"/api/ai/buddy/execute-action",actor,appendBody,200));
        assertEquals(3,jdbc.queryForObject("SELECT count(*) FROM daily_plan_items WHERE plan_id=?",Integer.class,plan));
        assertEquals(80000L,jdbc.queryForObject("SELECT allocated_amount FROM daily_plans WHERE id=?",Long.class,plan));
        request(HttpMethod.GET,"/api/ai/buddy/plans/by-request-key/http-append",actor,null,200);
        request(HttpMethod.GET,"/api/ai/buddy/plans/by-request-key/http-append",register(),null,404);
    }

    @Test void departedMemberCanReadAndPayOwnDebtThroughHttpWithoutSeeingNewDebts() throws Exception {
        Account owner=register(), departed=register(), other=register(), outsider=register();
        int source=request(HttpMethod.POST,"/api/wallets",departed,Map.of("name","Source","balance",100000),201).path("id").asInt();
        int target=request(HttpMethod.POST,"/api/wallets",owner,Map.of("name","Target","balance",0),201).path("id").asInt();
        int event=request(HttpMethod.POST,"/api/events",owner,Map.of("name","Departure HTTP","startDate","2026-11-01","endDate","2026-11-02"),201).path("id").asInt();
        for(Account member:List.of(departed,other)) request(HttpMethod.POST,"/api/events/"+event+"/members",owner,Map.of("email",member.email()),201);
        int category=request(HttpMethod.GET,"/api/categories",owner,null,200).get(0).path("id").asInt();
        request(HttpMethod.POST,"/api/transactions",owner,Map.of("categoryId",category,"amount",100000,"date","2026-11-01T12:00:00","tripId",event,"splitMode","EQUAL","participantUserIds",List.of(owner.id(),departed.id())),201);
        request(HttpMethod.POST,"/api/events/"+event+"/leave",departed,null,204);
        request(HttpMethod.POST,"/api/transactions",owner,Map.of("categoryId",category,"amount",80000,"date","2026-11-01T13:00:00","tripId",event,"splitMode","EQUAL","participantUserIds",List.of(owner.id(),other.id())),201);
        JsonNode mine=request(HttpMethod.GET,"/api/debts/mine?userId="+owner.id(),departed,null,200);
        assertEquals(1,mine.size()); assertEquals(departed.id(),mine.get(0).path("debtorUserId").asInt());
        assertTrue(request(HttpMethod.GET,"/api/debts/mine",outsider,null,200).isEmpty());
        request(HttpMethod.GET,"/api/debts/mine",null,null,401);
        JsonNode debt=mine.get(0); int id=debt.path("id").asInt();
        JsonNode destination=request(HttpMethod.GET,"/api/debts/"+id+"/receiving-wallet",departed,null,200);
        JsonNode receipt=request(HttpMethod.POST,"/api/debts/"+id+"/payments",departed,Map.of("recipientUserId",owner.id(),"fromWalletId",source,"toWalletId",target,"amount",50000,"idempotencyKey",UUID.randomUUID().toString(),"expectedDebtVersion",debt.path("version").asLong(),"expectedRoutingVersion",destination.path("routingVersion").asText()),200);
        assertEquals(0,request(HttpMethod.GET,"/api/debts/mine",departed,null,200).get(0).path("remainingAmount").asLong());
        assertEquals(1,request(HttpMethod.GET,"/api/debts/"+id+"/payments",departed,null,200).size());
        request(HttpMethod.GET,"/api/wallet-transfers/"+receipt.path("id").asInt(),outsider,null,404);
        assertEquals(50000,jdbc.queryForObject("SELECT balance FROM wallets WHERE id=?",Long.class,source));
        assertEquals(50000,jdbc.queryForObject("SELECT balance FROM wallets WHERE id=?",Long.class,target));
    }

    @Test void closedAccountCannotAuthenticateAndWalletBalanceRemainsRecorded() throws Exception {
        Account actor=register();
        int wallet=request(HttpMethod.POST,"/api/wallets",actor,Map.of("name","Retained cash","balance",123000),201).path("id").asInt();
        assertTrue(request(HttpMethod.GET,"/api/auth/users/"+actor.id()+"/closure-eligibility",actor,null,200).path("eligible").asBoolean());
        request(HttpMethod.DELETE,"/api/auth/users/"+actor.id(),actor,null,204);
        request(HttpMethod.GET,"/api/wallets",actor,null,401);
        assertNotNull(jdbc.queryForObject("SELECT deleted_at FROM users WHERE id=?",java.sql.Timestamp.class,actor.id()));
        assertEquals(123000,jdbc.queryForObject("SELECT balance FROM wallets WHERE id=?",Long.class,wallet));
    }

    @Test void decimalVndIsRejectedForBothPaymentEndpointsWithoutSideEffects() throws Exception {
        Account sender=register(), recipient=register();
        int source=request(HttpMethod.POST,"/api/wallets",sender,Map.of("name","Cash","balance",100000),201).path("id").asInt();
        int target=request(HttpMethod.POST,"/api/wallets",recipient,Map.of("name","Cash","balance",100000),201).path("id").asInt();
        int event=request(HttpMethod.POST,"/api/events",recipient,Map.of("name","Decimal test","startDate","2026-11-01","endDate","2026-11-02"),201).path("id").asInt();
        request(HttpMethod.POST,"/api/events/"+event+"/members",recipient,Map.of("email",sender.email()),201);
        int category=request(HttpMethod.GET,"/api/categories",recipient,null,200).get(0).path("id").asInt();
        request(HttpMethod.POST,"/api/transactions",recipient,Map.of("categoryId",category,"amount",100000,"date","2026-11-01T12:00:00","tripId",event,"splitMode","EQUAL","participantUserIds",List.of(sender.id(),recipient.id())),201);
        JsonNode debt=request(HttpMethod.GET,"/api/events/"+event+"/debts",sender,null,200).get(0);
        Map<String,Object> invalid=Map.of("recipientUserId",recipient.id(),"fromWalletId",source,"toWalletId",target,"amount",40000.9,"idempotencyKey","decimal","expectedDebtVersion",debt.path("version").asLong(),"expectedRoutingVersion","irrelevant");
        request(HttpMethod.POST,"/api/wallet-transfers",sender,invalid,400);
        request(HttpMethod.POST,"/api/debts/"+debt.path("id").asInt()+"/payments",sender,invalid,400);
        assertEquals(100000,jdbc.queryForObject("SELECT balance FROM wallets WHERE id=?",Long.class,source));
        assertEquals(100000,jdbc.queryForObject("SELECT balance FROM wallets WHERE id=?",Long.class,target));
        assertEquals(0,jdbc.queryForObject("SELECT count(*) FROM member_payments WHERE sender_user_id=?",Integer.class,sender.id()));
        assertEquals(0,jdbc.queryForObject("SELECT count(*) FROM notifications WHERE payment_id IS NOT NULL AND user_id IN (?,?)",Integer.class,sender.id(),recipient.id()));
        assertEquals(50000,jdbc.queryForObject("SELECT remaining_amount FROM event_debt_balances WHERE debt_id=?",Long.class,debt.path("id").asInt()));
        assertEquals(0,jdbc.queryForObject("SELECT payment_count FROM event_debt_balances WHERE debt_id=?",Integer.class,debt.path("id").asInt()));
    }
    @Autowired TestRestTemplate http;
    @Autowired ObjectMapper json;
    private record Account(int id, String email, String token) {}

    @Test
    void committedFinancialAndFourMemberWorkflowSurvivesNewLogin() throws Exception {
        Account a = register();
        Account b = register();
        Account c = register();
        Account d = register();
        Account e = register();
        int category = request(HttpMethod.GET, "/api/categories", a, null, 200).get(0).path("id").asInt();
        int customCategory = request(HttpMethod.POST, "/api/categories", a,
                Map.of("name", "Personal expenses " + UUID.randomUUID()), 201).path("id").asInt();
        int wallet = request(HttpMethod.POST, "/api/wallets", a, Map.of(
                "name", "Cash", "walletType", "CASH", "balance", 500000, "currency", "VND"), 201).path("id").asInt();
        JsonNode budget = request(HttpMethod.POST, "/api/budgets", a, Map.of("year", 2026, "month", 11,
                "totalLimit", 400000, "categoryLimits", List.of(Map.of("categoryId", customCategory, "limit", 150000))), 201);
        int budgetId = budget.path("id").asInt();
        assertEquals(11, budget.path("month").asInt());
        assertEquals(2026, budget.path("year").asInt());
        request(HttpMethod.PUT, "/api/budgets/" + budgetId, a, Map.of("categoryLimits", List.of()), 200);
        assertTrue(request(HttpMethod.GET, "/api/budgets/month?year=2026&month=11", a, null, 200).path("categoryLimits").isEmpty());
        JsonNode expense = request(HttpMethod.POST, "/api/transactions", a, Map.of("categoryId", customCategory,
                "walletId", wallet, "amount", 45000, "date", "2026-11-07T12:00:00", "title", "Lunch", "source", "MANUAL"), 201);
        int expenseId = expense.path("id").asInt();
        JsonNode edited = request(HttpMethod.PUT, "/api/transactions/" + expenseId, a, Map.of("amount", 55000), 200);
        assertEquals(expenseId, edited.path("id").asInt());
        assertEquals(445000, request(HttpMethod.GET, "/api/wallets/" + wallet, a, null, 200).path("balance").asInt());
        JsonNode event = request(HttpMethod.POST, "/api/events", a, Map.of("name", "Four member dinner",
                "startDate", "2026-11-07", "endDate", "2026-11-08", "totalLimit", 400000), 201);
        int eventId = event.path("id").asInt();
        for (Account member : List.of(b, c, d)) {
            JsonNode canonical = request(HttpMethod.POST, "/api/events/" + eventId + "/members", a, Map.of("email", member.email()), 201);
            assertEquals(member.id(), canonical.path("userId").asInt());
            assertEquals(member.email(), canonical.path("email").asText());
        }
        request(HttpMethod.PUT, "/api/events/" + eventId + "/budget/categories/" + category, a, Map.of("limit", 150000), 200);
        JsonNode shared = request(HttpMethod.POST, "/api/transactions", a, Map.of("categoryId", category,
                "walletId", wallet, "amount", 100001, "date", "2026-11-07T18:00:00", "title", "Group dinner",
                "source", "MANUAL", "tripId", eventId, "paidByUserId", a.id(), "splitMode", "EQUAL",
                "participantUserIds", List.of(a.id(), b.id(), c.id(), d.id())), 201);
        int sharedId = shared.path("id").asInt();
        JsonNode splits = request(HttpMethod.GET, "/api/events/" + eventId + "/transactions/" + sharedId + "/splits", c, null, 200);
        assertEquals(4, splits.size());
        long sum = 0;
        for (JsonNode split : splits) {
            int expected = split.path("userId").asInt() == a.id() ? 25001 : 25000;
            assertEquals(expected, split.path("shareAmount").asInt());
            sum += split.path("shareAmount").asLong();
        }
        assertEquals(100001, sum);
        String summaryPath = "/api/events/" + eventId + "/members/summary";
        assertEquals(75000, member(request(HttpMethod.GET, summaryPath, b, null, 200), a.id()).path("outstandingReceivable").asInt());
        request(HttpMethod.GET, summaryPath, e, null, 403);
        request(HttpMethod.POST, "/api/events/" + eventId + "/settle", b, Map.of("memberUserId", b.id()), 403);
        request(HttpMethod.POST, "/api/events/" + eventId + "/settle", a, Map.of("memberUserId", b.id()), 409);
        int repaymentWallet = request(HttpMethod.POST, "/api/wallets", b, Map.of("name", "Repayment", "balance", 100000), 201).path("id").asInt();
        JsonNode debt = null;
        for (JsonNode row : request(HttpMethod.GET, "/api/events/" + eventId + "/debts", b, null, 200)) {
            if (row.path("debtorUserId").asInt() == b.id()) debt = row;
        }
        assertNotNull(debt);
        String paymentPath = "/api/debts/" + debt.path("id").asInt() + "/payments";
        Map<String,Object> payment = Map.of("fromWalletId", repaymentWallet, "toWalletId", wallet,
                "amount", 25000, "expectedDebtVersion", debt.path("version").asLong(), "idempotencyKey", "wire-repayment", "expectedRoutingVersion", request(HttpMethod.GET, "/api/debts/" + debt.path("id").asInt() + "/receiving-wallet", b, null, 200).path("routingVersion").asText());
        int receipt = request(HttpMethod.POST, paymentPath, b, payment, 200).path("id").asInt();
        assertEquals(receipt, request(HttpMethod.POST, paymentPath, b, payment, 200).path("id").asInt());
        request(HttpMethod.DELETE, "/api/events/" + eventId + "/members/" + b.id(), a, null, 204);
        JsonNode summaries = request(HttpMethod.GET, summaryPath, c, null, 200);
        assertEquals(50000, member(summaries, a.id()).path("outstandingReceivable").asInt());
        assertEquals(0, member(summaries, b.id()).path("outstandingPayable").asInt());
        assertEquals(25000, member(summaries, b.id()).path("fairShare").asInt());
        assertFalse(member(summaries, b.id()).path("active").asBoolean());
        assertEquals(369999, request(HttpMethod.GET, "/api/wallets/" + wallet, a, null, 200).path("balance").asInt());
        Account freshLogin = login(a.email());
        assertEquals(55000, request(HttpMethod.GET, "/api/transactions/" + expenseId, freshLogin, null, 200).path("amount").asInt());
        assertEquals(50000, member(request(HttpMethod.GET, summaryPath, freshLogin, null, 200), a.id()).path("outstandingReceivable").asInt());
        assertTrue(request(HttpMethod.GET, "/api/budgets/month?year=2026&month=11", freshLogin, null, 200).path("categoryLimits").isEmpty());
        long eventTotal = 0;
        for (JsonNode row : request(HttpMethod.GET, "/api/events/" + eventId + "/transactions", d, null, 200)) eventTotal += row.path("amount").asLong();
        assertEquals(100001, eventTotal);
    }

    @Test
    void wireIdentityClaimsNeverGrantAnotherAccountResources() throws Exception {
        Account a = register();
        Account b = register();
        request(HttpMethod.GET, "/api/wallets?userId=" + a.id(), null, null, 401);
        int category = request(HttpMethod.POST, "/api/categories", b, Map.of("name", "B category " + UUID.randomUUID()), 201).path("id").asInt();
        JsonNode archived = request(HttpMethod.PUT, "/api/categories/" + category, b,
                Map.of("name", "Archived category " + UUID.randomUUID(), "isActive", false), 200);
        assertFalse(archived.path("isActive").asBoolean());
        boolean foundArchived = false;
        for (JsonNode row : request(HttpMethod.GET, "/api/categories", b, null, 200)) {
            if (row.path("id").asInt() == category) {
                foundArchived = true;
                assertFalse(row.path("isActive").asBoolean());
            }
        }
        assertTrue(foundArchived, "Inactive personal categories remain available for management and historical names");
        int wallet = request(HttpMethod.POST, "/api/wallets", b, Map.of("userId", a.id(), "name", "B cash", "balance", 100000), 201).path("id").asInt();
        request(HttpMethod.DELETE, "/api/categories/" + category, a, null, 403);
        int budget = request(HttpMethod.POST, "/api/budgets", b, Map.of("year", 2026, "month", 11, "totalLimit", 100000), 201).path("id").asInt();
        request(HttpMethod.PUT, "/api/budgets/" + budget, a, Map.of("userId", b.id(), "totalLimit", 1), 403);
        request(HttpMethod.POST, "/api/transactions", a, Map.of("userId", b.id(), "categoryId", category,
                "walletId", wallet, "amount", 10000, "date", "2026-11-08T10:00:00", "source", "MANUAL"), 403);
        assertTrue(request(HttpMethod.GET, "/api/transactions?userId=" + b.id(), a, null, 200).isEmpty());
        request(HttpMethod.PUT, "/api/auth/users/" + b.id(), a, Map.of("name", "Unauthorized"), 403);
        request(HttpMethod.POST, "/api/auth/logout", a, null, 204);
        request(HttpMethod.GET, "/api/auth/me", a, null, 401);
        assertEquals(b.id(), request(HttpMethod.GET, "/api/auth/me", b, null, 200).path("id").asInt());
    }

    private JsonNode member(JsonNode rows, int userId) {
        for (JsonNode row : rows) if (row.path("userId").asInt() == userId) return row;
        throw new AssertionError("Expected membership summary absent");
    }

    private Account register() throws Exception {
        String email = UUID.randomUUID() + "@wire-acceptance.invalid";
        return authenticate("/api/auth/register", Map.of("name", "Wire test", "email", email, "password", "testPassword123"), email);
    }

    private Account login(String email) throws Exception {
        return authenticate("/api/auth/login", Map.of("email", email, "password", "testPassword123"), email);
    }

    private Account authenticate(String path, Map<String, Object> body, String email) throws Exception {
        ResponseEntity<String> csrf = http.getForEntity("/api/auth/csrf", String.class);
        assertEquals(200, csrf.getStatusCode().value());
        HttpHeaders headers = new HttpHeaders();
        headers.setContentType(MediaType.APPLICATION_JSON);
        headers.set("X-XSRF-TOKEN", json.readTree(csrf.getBody()).path("token").asText());
        List<String> cookies = csrf.getHeaders().get(HttpHeaders.SET_COOKIE);
        assertNotNull(cookies);
        headers.set(HttpHeaders.COOKIE, cookies.stream().map(cookie -> cookie.split(";", 2)[0]).reduce((left, right) -> left + "; " + right).orElseThrow());
        ResponseEntity<String> result = http.exchange(path, HttpMethod.POST, new HttpEntity<>(body, headers), String.class);
        assertEquals(200, result.getStatusCode().value(), "Authentication HTTP status");
        JsonNode account = json.readTree(result.getBody());
        return new Account(account.path("user").path("id").asInt(), email, account.path("token").asText());
    }

    private JsonNode request(HttpMethod method, String path, Account account, Map<String, Object> body, int expected) throws Exception {
        HttpHeaders headers = new HttpHeaders();
        headers.setContentType(MediaType.APPLICATION_JSON);
        if (account != null) headers.setBearerAuth(account.token());
        ResponseEntity<String> response = http.exchange(path, method, new HttpEntity<>(body, headers), String.class);
        assertEquals(expected, response.getStatusCode().value(), method + " " + path + " HTTP status");
        return response.hasBody() ? json.readTree(response.getBody()) : json.nullNode();
    }
}
