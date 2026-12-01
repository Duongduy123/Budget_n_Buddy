package com.budgetbuddy.finance;

import com.budgetbuddy.auth.AuthService;
import com.budgetbuddy.auth.UserEntity;
import com.budgetbuddy.auth.UserRepository;
import com.budgetbuddy.event.GroupBudgetService;
import com.budgetbuddy.payment.DebtQueryService;
import com.budgetbuddy.payment.MemberPaymentService;
import com.budgetbuddy.transaction.TransactionEntity;
import com.budgetbuddy.transaction.TransactionService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;

import java.time.LocalDateTime;
import java.time.OffsetDateTime;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest(properties = {
        "spring.datasource.url=${BB_TEST_DB_URL}", "spring.datasource.username=bb_test",
        "spring.datasource.password=bb_local_acceptance", "budgetbuddy.alert-worker.scheduler-enabled=false",
        "budgetbuddy.push.worker-enabled=false", "budgetbuddy.push.transport-mode=simulated",
        "budgetbuddy.ai.mode=simulated", "budgetbuddy.groups.standalone-financial-enabled=true"})
@AutoConfigureMockMvc
@ActiveProfiles("postgres")
class FinanceStatisticsPostgresTest {
    @Autowired MockMvc http;
    @Autowired UserRepository users;
    @Autowired AuthService auth;
    @Autowired GroupBudgetService groups;
    @Autowired TransactionService expenses;
    @Autowired DebtQueryService debts;
    @Autowired MemberPaymentService payments;
    @Autowired FinanceStatisticsService statistics;
    @Autowired JdbcTemplate db;

    private record Fixture(int a, int b, int c, int wa, int wb, int wc, int group, int expenseId, int debtB, int debtC) {}

    private int user(String name) { return users.saveAndFlush(new UserEntity(name, UUID.randomUUID() + "@test.invalid", "unused")).getId(); }
    private int wallet(int user, long balance) {
        return db.queryForObject("INSERT INTO wallets(user_id,name,balance,is_default) VALUES (?,'Cash',?,true) RETURNING id", Integer.class, user, balance);
    }
    private String token(int user) { String t = UUID.randomUUID().toString(); auth.registerToken(t, user); return "Bearer " + t; }

    /** A pays a 500000 group expense: A 100000, B 250000, C 150000 (D1-A example). */
    private Fixture fixture() {
        int a = user("Stat A"), b = user("Stat B"), c = user("Stat C");
        int wa = wallet(a, 1_000_000), wb = wallet(b, 1_000_000), wc = wallet(c, 1_000_000);
        int group = (Integer) groups.create(a, "Statistics group", "FRIENDS", null).get("id");
        groups.add(group, a, b, null);
        groups.add(group, a, c, null);
        var t = new TransactionEntity(a, db.queryForObject("SELECT id FROM categories WHERE user_id IS NULL LIMIT 1", Integer.class),
                500000L, LocalDateTime.now(FinanceStatisticsService.ZONE));
        t.setGroupBudgetId(group); t.setWalletId(wa); t.setSplitMode("MANUAL");
        t.setSplitAmounts(Map.of(a, 100000L, b, 250000L, c, 150000L));
        int id = expenses.createTransaction(t).getId();
        int debtB = debts.listForGroup(group).stream().filter(d -> d.debtorUserId() == b).findFirst().orElseThrow().id();
        int debtC = debts.listForGroup(group).stream().filter(d -> d.debtorUserId() == c).findFirst().orElseThrow().id();
        return new Fixture(a, b, c, wa, wb, wc, group, id, debtB, debtC);
    }

    private MemberPaymentService.PaymentRequest request(int debtor, int creditor, int wallet, int debt, long amount, String key) {
        var d = debts.get(debt);
        var dest = payments.debtDestination(debt, debtor);
        return new MemberPaymentService.PaymentRequest(creditor, wallet, dest.walletId(), amount, key, d.version(), dest.routingVersion());
    }

    private FinanceStatisticsDto stats(int user) { return statistics.statistics(user, null, null); }

    @Test void grossRecordedAccountingKeepsFullOutlayAndExposesReceivablesAndPayables() {
        var f = fixture();
        var a = stats(f.a());
        assertEquals(500000L, a.recordedExpenses().gross());
        assertEquals(1, a.recordedExpenses().transactionCount());
        assertEquals(400000L, a.outstanding().receivables());
        assertEquals(0L, a.outstanding().payables());
        assertEquals(2, a.outstanding().receivableCount());
        assertEquals(2, a.outstanding().counterparties().size());
        var byUser = a.outstanding().counterparties().stream().collect(java.util.stream.Collectors.toMap(FinanceStatisticsDto.Counterparty::userId, x -> x));
        assertEquals(250000L, byUser.get(f.b()).receivable());
        assertEquals(150000L, byUser.get(f.c()).receivable());
        assertEquals("Stat B", byUser.get(f.b()).name());
        var b = stats(f.b());
        assertEquals(0L, b.recordedExpenses().gross());
        assertEquals(250000L, b.outstanding().payables());
        assertEquals(0L, b.outstanding().receivables());
        assertEquals(150000L, stats(f.c()).outstanding().payables());
        assertEquals("VND", a.currency());
        assertEquals("Asia/Ho_Chi_Minh", a.period().timezone());
        assertNotNull(OffsetDateTime.parse(a.asOf()));
    }

    @Test void partialAndFullRepaymentsReduceObligationsButNeverGrossExpensesOrIncome() {
        var f = fixture();
        var first = request(f.b(), f.a(), f.wb(), f.debtB(), 100000, "stat-part-1");
        var receipt = payments.pay(f.b(), f.debtB(), first);
        assertEquals(receipt, payments.pay(f.b(), f.debtB(), first), "same-key replay returns the receipt");
        var a = stats(f.a()); var b = stats(f.b());
        assertEquals(500000L, a.recordedExpenses().gross(), "repayment never reduces gross recorded expense");
        assertEquals(300000L, a.outstanding().receivables());
        assertEquals(100000L, a.debtRepayments().received());
        assertEquals(1, a.debtRepayments().receivedCount(), "replayed receipt counted once");
        assertEquals(0L, a.debtRepayments().sent());
        assertEquals(150000L, b.outstanding().payables());
        assertEquals(100000L, b.debtRepayments().sent());
        assertEquals(0L, b.recordedExpenses().gross(), "a repayment sent is not a new expense");
        payments.pay(f.b(), f.debtB(), request(f.b(), f.a(), f.wb(), f.debtB(), 150000, "stat-part-2"));
        b = stats(f.b()); a = stats(f.a());
        assertEquals(0L, b.outstanding().payables());
        assertTrue(b.outstanding().counterparties().isEmpty(), "settled obligation disappears from outstanding list");
        assertEquals(250000L, b.debtRepayments().sent());
        assertEquals(2, b.debtRepayments().sentCount());
        assertEquals(150000L, a.outstanding().receivables());
        assertEquals(1, a.outstanding().counterparties().size());
        assertEquals(f.c(), a.outstanding().counterparties().get(0).userId());
        assertEquals(250000L, a.debtRepayments().received());
        assertEquals(500000L, a.recordedExpenses().gross());
    }

    @Test void directTransfersAreNotDebtRepayments() {
        var f = fixture();
        var dest = payments.findRecipient(users.findById(f.a()).orElseThrow().getEmail(), f.c());
        payments.pay(f.c(), null, new MemberPaymentService.PaymentRequest(f.a(), f.wc(), dest.walletId(), 30000L, "stat-direct", null, dest.routingVersion()));
        var a = stats(f.a());
        assertEquals(0L, a.debtRepayments().received());
        assertEquals(0, a.debtRepayments().receivedCount());
        assertEquals(150000L, stats(f.c()).outstanding().payables(), "a direct transfer leaves the debt unchanged");
        assertEquals(0L, stats(f.c()).debtRepayments().sent());
    }

    @Test void repaymentPeriodUsesAsiaHoChiMinhCalendarMonthBoundaries() {
        var f = fixture();
        int id = payments.pay(f.b(), f.debtB(), request(f.b(), f.a(), f.wb(), f.debtB(), 50000, "stat-boundary")).id();
        // 2026-11-30 16:59:59.999999 UTC = 23:59:59.999999 on 30 Nov in Vietnam; 17:00:00 UTC = 00:00 on 1 Dec.
        db.update("UPDATE member_payments SET created_at=TIMESTAMP '2026-11-30 16:59:59.999999' WHERE id=?", id);
        assertEquals(50000L, statistics.statistics(f.a(), 2026, 11).debtRepayments().received());
        assertEquals(0L, statistics.statistics(f.a(), 2026, 12).debtRepayments().received());
        db.update("UPDATE member_payments SET created_at=TIMESTAMP '2026-11-30 17:00:00' WHERE id=?", id);
        assertEquals(0L, statistics.statistics(f.a(), 2026, 11).debtRepayments().received());
        assertEquals(50000L, statistics.statistics(f.a(), 2026, 12).debtRepayments().received());
        assertEquals(50000L, statistics.statistics(f.b(), 2026, 12).debtRepayments().sent());
        var p = statistics.statistics(f.a(), 2026, 12).period();
        assertEquals("2026-12-01", p.startDate());
        assertEquals("2027-01-01", p.endDateExclusive());
        // The outstanding snapshot is current and independent of the selected period.
        assertEquals(350000L, statistics.statistics(f.a(), 2026, 11).outstanding().receivables());
    }

    @Test void grossExpensePeriodFollowsExistingExpenseDateSemantics() {
        var f = fixture();
        var now = OffsetDateTime.now(FinanceStatisticsService.ZONE);
        var previous = now.minusMonths(1);
        assertEquals(500000L, statistics.statistics(f.a(), now.getYear(), now.getMonthValue()).recordedExpenses().gross());
        assertEquals(0L, statistics.statistics(f.a(), previous.getYear(), previous.getMonthValue()).recordedExpenses().gross());
    }

    @Test void archivedOrDepartedGroupsDoNotHideOwnObligations() {
        var f = fixture();
        groups.remove(f.group(), f.b(), f.b(), true);
        assertEquals(250000L, stats(f.b()).outstanding().payables());
        assertEquals(400000L, stats(f.a()).outstanding().receivables());
    }

    @Test void outsiderSeesOnlyOwnEmptyStatistics() throws Exception {
        var f = fixture();
        int outsider = user("Outsider");
        var s = stats(outsider);
        assertEquals(0L, s.recordedExpenses().gross());
        assertEquals(0L, s.outstanding().receivables());
        assertEquals(0L, s.outstanding().payables());
        assertTrue(s.outstanding().counterparties().isEmpty());
        assertEquals(0L, s.debtRepayments().received() + s.debtRepayments().sent());
        // The endpoint has no user selector: a supplied userId is ignored and never selects another account.
        http.perform(get("/api/finance/statistics").param("userId", String.valueOf(f.a())).header("Authorization", token(outsider)))
                .andExpect(status().isOk()).andExpect(jsonPath("$.recordedExpenses.gross").value(0))
                .andExpect(jsonPath("$.outstanding.counterparties.length()").value(0));
    }

    @Test void httpContractShapeAndValidation() throws Exception {
        var f = fixture();
        String auth = token(f.a());
        http.perform(get("/api/finance/statistics").header("Authorization", auth))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.currency").value("VND"))
                .andExpect(jsonPath("$.period.timezone").value("Asia/Ho_Chi_Minh"))
                .andExpect(jsonPath("$.recordedExpenses.gross").value(500000))
                .andExpect(jsonPath("$.recordedExpenses.transactionCount").value(1))
                .andExpect(jsonPath("$.outstanding.receivables").value(400000))
                .andExpect(jsonPath("$.outstanding.payables").value(0))
                .andExpect(jsonPath("$.outstanding.receivableCount").value(2))
                .andExpect(jsonPath("$.outstanding.payableCount").value(0))
                .andExpect(jsonPath("$.outstanding.counterparties[0].debtCount").value(1))
                .andExpect(jsonPath("$.debtRepayments.received").value(0))
                .andExpect(jsonPath("$.debtRepayments.sentCount").value(0))
                .andExpect(jsonPath("$.asOf").isString());
        http.perform(get("/api/finance/statistics").param("year", "2026").param("month", "12").header("Authorization", auth))
                .andExpect(status().isOk()).andExpect(jsonPath("$.period.month").value(12));
        for (String[] bad : new String[][]{{"year", "2026"}, {"month", "12"}}) {
            http.perform(get("/api/finance/statistics").param(bad[0], bad[1]).header("Authorization", auth)).andExpect(status().isBadRequest());
        }
        http.perform(get("/api/finance/statistics").param("year", "2026").param("month", "13").header("Authorization", auth)).andExpect(status().isBadRequest());
        http.perform(get("/api/finance/statistics").param("year", "1999").param("month", "1").header("Authorization", auth)).andExpect(status().isBadRequest());
        http.perform(get("/api/finance/statistics")).andExpect(status().is4xxClientError());
    }
}
