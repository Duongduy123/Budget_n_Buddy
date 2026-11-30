package com.budgetbuddy.event;

import com.budgetbuddy.auth.*;
import com.budgetbuddy.category.CategoryRepository;
import com.budgetbuddy.payment.*;
import com.budgetbuddy.transaction.*;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.jdbc.core.JdbcTemplate;
import java.time.*;
import java.util.*;
import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest(properties = {
    "spring.datasource.url=${BB_TEST_DB_URL:jdbc:postgresql://localhost:55432/bb_test}",
    "spring.datasource.username=${BB_TEST_DB_USER:bb_test}",
    "spring.datasource.password=${BB_TEST_DB_PASSWORD:bb_local_acceptance}",
    "budgetbuddy.alert-worker.scheduler-enabled=false", "budgetbuddy.push.worker-enabled=false",
    "budgetbuddy.push.transport-mode=simulated", "budgetbuddy.ai.mode=simulated"
})
@ActiveProfiles("postgres")
class DebtReadModelPostgresTest {
    @Autowired UserRepository users;
    @Autowired CategoryRepository categories;
    @Autowired TripService events;
    @Autowired TransactionService expenses;
    @Autowired DebtQueryService debts;
    @Autowired JdbcTemplate jdbc;
    @Autowired FinancialMutationGuard mutationGuard;
    @Autowired org.springframework.transaction.PlatformTransactionManager transactionManager;
    @Autowired javax.sql.DataSource dataSource;

    private record Fixture(int payer, int debtor, int event, int debt, int expense) {}
    private int user() {
        return users.saveAndFlush(new UserEntity("Debt fixture", UUID.randomUUID() + "@test.invalid", "unused")).getId();
    }
    private Fixture fixture() {
        int payer = user(), debtor = user();
        int event = events.createTrip(payer, "Debt read model", LocalDate.now(), LocalDate.now(), null).getId();
        events.addMember(event, payer, debtor);
        int category = categories.findByUserIdIsNullAndIsActiveTrue().get(0).getId();
        TransactionEntity expense = new TransactionEntity(payer, category, 200000L, LocalDateTime.now(), "Fixture", "MANUAL", event);
        expense.setParticipantUserIds(List.of(payer, debtor));
        expense.setSplitMode("EQUAL");
        int expenseId = expenses.createTransaction(expense).getId();
        int debt = debts.listForMember(event, payer).get(0).id();
        return new Fixture(payer, debtor, event, debt, expenseId);
    }

    @Test void onlyOtherMembersSharesBecomeDebtsAndNonMembersCannotRead() {
        Fixture f = fixture();
        List<DebtBalance> balances = debts.listForMember(f.event, f.debtor);
        assertEquals(1, balances.size());
        assertEquals(100000L, balances.get(0).remainingAmount());
        assertEquals("OPEN", balances.get(0).status());
        assertThrows(SecurityException.class, () -> debts.listForMember(f.event, user()));
    }

    @Test void paymentsAndAppliedOffsetsDriveSummaryWithoutIncreasingExpense() {
        Fixture f = fixture();
        // Synthetic committed ledger fixtures; wallet movement is covered by payment-service tests later.
        int source = jdbc.queryForObject("INSERT INTO wallets(user_id,name,balance) VALUES (?,'Source',200000) RETURNING id", Integer.class, f.debtor);
        int target = jdbc.queryForObject("INSERT INTO wallets(user_id,name,balance) VALUES (?,'Target',0) RETURNING id", Integer.class, f.payer);
        jdbc.update("""
            INSERT INTO member_payments(sender_user_id,recipient_user_id,from_wallet_id,to_wallet_id,
                amount,payment_type,debt_split_id,installment_number,request_key,request_fingerprint)
            VALUES (?,?,?,?,40000,'DEBT_PAYMENT',?,1,?,'fixture')
            """, f.debtor, f.payer, source, target, f.debt, UUID.randomUUID().toString());
        int category = categories.findByUserIdIsNullAndIsActiveTrue().get(0).getId();
        var reciprocal = new TransactionEntity(f.debtor, category, 40000L, LocalDateTime.now(), "Reciprocal", "MANUAL", f.event);
        reciprocal.setSplitMode("EQUAL"); reciprocal.setParticipantUserIds(List.of(f.payer, f.debtor));
        expenses.createTransaction(reciprocal);
        int reverseDebt = debts.listForEvent(f.event).stream().filter(d -> d.debtorUserId() == f.payer).findFirst().orElseThrow().id();
        int proposal = jdbc.queryForObject("""
            INSERT INTO debt_offset_proposals(trip_id,proposer_user_id,counterparty_user_id,amount,request_key)
            VALUES (?,?,?,20000,?) RETURNING id
            """, Integer.class, f.event, f.payer, f.debtor, UUID.randomUUID().toString());
        jdbc.update("INSERT INTO debt_offset_allocations VALUES (?,?,20000,0)", proposal, f.debt);
        jdbc.update("INSERT INTO debt_offset_allocations VALUES (?,?,20000,0)", proposal, reverseDebt);
        assertEquals(60000, debts.get(f.debt).remainingAmount(), "Pending offsets must not alter debt");
        jdbc.update("UPDATE debt_offset_proposals SET status='APPLIED' WHERE id=?", proposal);
        DebtBalance balance = debts.get(f.debt);
        assertEquals(40000, balance.remainingAmount());
        assertEquals(40000, balance.paidAmount());
        assertEquals(20000, balance.offsetAmount());
        assertEquals(1, balance.paymentCount());
        assertEquals("PARTIALLY_SETTLED", balance.status());
        var summary = events.getMemberSummaries(f.event, f.payer);
        assertEquals(40000, summary.stream().filter(s -> s.getUserId() == f.debtor).findFirst().orElseThrow().getOutstandingPayable());
        assertEquals(40000, summary.stream().filter(s -> s.getUserId() == f.payer).findFirst().orElseThrow().getOutstandingReceivable());
        assertEquals(240000, events.getEventTransactions(f.event, f.payer).stream().mapToLong(TransactionEntity::getAmount).sum());
    }

    @Test void manualSettlementKeepsItsProvenanceAndDoesNotInventPayments() {
        Fixture f = fixture();
        assertThrows(IllegalStateException.class, () -> events.settleEvent(f.event, f.payer, f.debtor));
        // A migrated historical manual settlement, not an operation available to users now.
        jdbc.update("UPDATE event_expense_splits SET is_settled=true,legacy_settled=true,settled_at=CURRENT_TIMESTAMP WHERE id=?", f.debt);
        DebtBalance balance = debts.get(f.debt);
        assertEquals(100000, balance.legacySettledAmount());
        assertEquals(0, balance.paidAmount());
        assertEquals(0, balance.paymentCount());
        assertEquals(0, balance.remainingAmount());
        assertEquals("SETTLED", balance.status());
    }

    @Test void cancelledExpensesDisappearAndInconsistentAmountsFailClosed() {
        Fixture f = fixture();
        jdbc.update("UPDATE transactions SET deleted_at=CURRENT_TIMESTAMP,deleted_by_user_id=?,deletion_reason='Fixture cancellation' WHERE id=?", f.payer, f.expense);
        assertTrue(debts.listForMember(f.event, f.payer).isEmpty());
        assertThrows(NoSuchElementException.class, () -> debts.get(f.debt));
        assertThrows(IllegalStateException.class, () -> new DebtBalance(
                1, 1, 1, 2, 3, 100, 101, 0, 0, -1, 1, null, 0, 1));
    }

    @Test void guardLocksBothMembersBeforeMutatingEventAndReleasesLocksOnCommit() {
        Fixture f = fixture();
        var template = new org.springframework.transaction.support.TransactionTemplate(transactionManager);
        template.executeWithoutResult(status -> {
            mutationGuard.forEvent(f.event, f.payer);
            try (var connection = dataSource.getConnection()) {
                connection.setAutoCommit(false);
                for (String query : List.of("SELECT id FROM users WHERE id=" + f.payer + " FOR UPDATE NOWAIT",
                        "SELECT id FROM users WHERE id=" + f.debtor + " FOR UPDATE NOWAIT",
                        "SELECT id FROM trips WHERE id=" + f.event + " FOR UPDATE NOWAIT")) {
                    try (var statement = connection.createStatement()) {
                        var error = assertThrows(java.sql.SQLException.class, () -> statement.execute(query));
                        assertEquals("55P03", error.getSQLState());
                        connection.rollback();
                    }
                }
            } catch (java.sql.SQLException e) { throw new AssertionError(e); }
        });
        assertDoesNotThrow(() -> template.executeWithoutResult(status -> mutationGuard.forEvent(f.event, f.debtor)));
    }

    @Test void guardRequiresTransactionAndRejectsClosedAccountBeforeMutation() {
        int id = user();
        assertThrows(org.springframework.transaction.IllegalTransactionStateException.class, () -> mutationGuard.forUser(id));
        jdbc.update("UPDATE users SET deleted_at=CURRENT_TIMESTAMP WHERE id=?", id);
        var template = new org.springframework.transaction.support.TransactionTemplate(transactionManager);
        assertThrows(SecurityException.class, () -> template.executeWithoutResult(status -> mutationGuard.forUser(id)));
    }
}
