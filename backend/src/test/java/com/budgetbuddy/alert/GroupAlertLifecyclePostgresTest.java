package com.budgetbuddy.alert;

import com.budgetbuddy.auth.UserEntity;
import com.budgetbuddy.auth.UserRepository;
import com.budgetbuddy.event.GroupBudgetService;
import com.budgetbuddy.event.TripService;
import com.budgetbuddy.notification.NotificationRepository;
import com.budgetbuddy.payment.MemberPaymentService;
import com.budgetbuddy.payment.DebtOffsetService;
import com.budgetbuddy.payment.DebtQueryService;
import com.budgetbuddy.transaction.TransactionEntity;
import com.budgetbuddy.transaction.TransactionRepository;
import com.budgetbuddy.transaction.TransactionService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

import java.time.Duration;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;

import static org.junit.jupiter.api.Assertions.*;

/** GB-04: canonical group evaluation, enqueue hooks, archive/worker lifecycle on real PostgreSQL. */
@SpringBootTest(properties = {"spring.datasource.url=${BB_TEST_DB_URL}", "spring.datasource.username=bb_test",
        "spring.datasource.password=bb_local_acceptance", "budgetbuddy.alert-worker.scheduler-enabled=false",
        "budgetbuddy.push.worker-enabled=false", "budgetbuddy.push.transport-mode=simulated",
        "budgetbuddy.ai.mode=simulated", "budgetbuddy.groups.standalone-financial-enabled=true"})
@ActiveProfiles("postgres")
class GroupAlertLifecyclePostgresTest {
    @Autowired UserRepository users;
    @Autowired GroupBudgetService groups;
    @Autowired TripService events;
    @Autowired TransactionService expenses;
    @Autowired TransactionRepository transactions;
    @Autowired NotificationRepository notifications;
    @Autowired MemberPaymentService payments;
    @Autowired DebtQueryService debts;
    @Autowired DebtOffsetService offsets;
    @Autowired GroupAlertEvaluationService alerts;
    @Autowired GroupAlertEvaluationWorkerService worker;
    @Autowired GroupAlertJobLeaseService leases;
    @Autowired GroupAlertEvaluationJobEnqueueService enqueue;
    @Autowired PlatformTransactionManager txm;
    @Autowired JdbcTemplate db;

    int user() { return users.saveAndFlush(new UserEntity("Alert", UUID.randomUUID() + "@alert.invalid", "unused")).getId(); }
    int wallet(int u) { return db.queryForObject("INSERT INTO wallets(user_id,name,balance,is_default) VALUES (?,'Alert wallet',5000000,true) RETURNING id", Integer.class, u); }
    List<Integer> cats() { return db.queryForList("SELECT id FROM categories WHERE user_id IS NULL AND is_active=true ORDER BY id LIMIT 2", Integer.class); }
    int standalone(int owner, String name, Long limit) { return (Integer) groups.create(owner, name, "OTHER", limit).get("id"); }
    TransactionEntity expense(int a, int g, int w, int cat, long amount, LocalDateTime when) {
        var t = new TransactionEntity(a, cat, amount, when);
        t.setGroupBudgetId(g); t.setWalletId(w); t.setSplitMode("EQUAL");
        return expenses.createTransaction(t);
    }
    int version(int g) {
        var l = db.queryForList("SELECT requested_version FROM group_alert_evaluation_jobs WHERE group_budget_id=?", Integer.class, g);
        return l.isEmpty() ? 0 : l.get(0);
    }
    int notes(int g, String type) {
        return db.queryForObject("SELECT count(*) FROM notifications WHERE group_budget_id=? AND notification_type=?", Integer.class, g, type);
    }
    int allNotes(int g) { return db.queryForObject("SELECT count(*) FROM notifications WHERE group_budget_id=?", Integer.class, g); }
    boolean breached(int g, String scope, int user) {
        return db.queryForObject("SELECT is_breached FROM budget_alert_states WHERE group_budget_id=? AND scope_key=? AND user_id=?", Boolean.class, g, scope, user);
    }
    ClaimedGroupJob claim(int g) {
        return leases.claimPendingJobs(50, Duration.ofSeconds(30), 5).stream().filter(j -> j.groupBudgetId() == g).findFirst().orElseThrow();
    }
    void waitForLockWait() throws Exception {
        for (int i = 0; i < 100; i++) {
            if (db.queryForObject("SELECT count(*) FROM pg_stat_activity WHERE wait_event_type='Lock' AND datname=current_database()", Integer.class) > 0) return;
            Thread.sleep(100);
        }
        fail("Expected a blocked backend waiting on a lock");
    }

    @Test void standaloneLifetimeTrackingOnlyCategoryEqualityRecoveryAndDedup() {
        int a = user(), w = wallet(a), g = standalone(a, "Lifetime group", null);
        int c1 = cats().get(0), c2 = cats().get(1);
        groups.category(g, a, c1, 50000L, false);
        // Different calendar months: lifetime aggregation, no monthly reset.
        expense(a, g, w, c1, 30000, LocalDateTime.now().minusMonths(3));
        expense(a, g, w, c2, 40000, LocalDateTime.now());
        assertEquals(70000L, transactions.sumAmountByGroupBudgetId(g));
        alerts.evaluateGroupBudget(g);
        assertEquals(0, allNotes(g), "tracking-only group with category below limit raises nothing");
        var eq = expense(a, g, w, c1, 20000, LocalDateTime.now().minusMonths(1)); // category total == limit
        alerts.evaluateGroupBudget(g);
        assertEquals(1, notes(g, "GROUP_CATEGORY_OVERRUN"), "equality is a breach");
        assertEquals(0, notes(g, "GROUP_OVERRUN"), "null total limit never produces a total alert");
        alerts.evaluateGroupBudget(g);
        assertEquals(1, allNotes(g), "re-evaluation is idempotent");
        // Configure a lifetime limit already exceeded (90000 >= 70000): standalone name in title.
        groups.budget(g, a, 70000L);
        alerts.evaluateGroupBudget(g);
        assertEquals(1, notes(g, "GROUP_OVERRUN"));
        assertTrue(db.queryForObject("SELECT title FROM notifications WHERE group_budget_id=? AND notification_type='GROUP_OVERRUN'", String.class, g).contains("Lifetime group"));
        groups.budget(g, a, 90000L); // equality remains breached, no duplicate episode
        alerts.evaluateGroupBudget(g);
        assertEquals(1, notes(g, "GROUP_OVERRUN"));
        groups.budget(g, a, null); // back to tracking-only: recovered, nothing new
        alerts.evaluateGroupBudget(g);
        assertFalse(breached(g, "group:" + g, a));
        assertEquals(2, allNotes(g));
        // Deleting a live expense recovers the category episode.
        expenses.deleteTransaction(eq.getId(), a);
        assertEquals(70000L, transactions.sumAmountByGroupBudgetId(g), "deleted expense excluded");
        alerts.evaluateGroupBudget(g);
        assertFalse(breached(g, "group:" + g + ":cat:" + c1, a));
        assertEquals(2, allNotes(g));
        // Removing the category limit while breached later recovers obsolete state without notification.
        expense(a, g, w, c1, 20000, LocalDateTime.now());
        alerts.evaluateGroupBudget(g);
        assertTrue(breached(g, "group:" + g + ":cat:" + c1, a));
        groups.category(g, a, c1, null, true);
        alerts.evaluateGroupBudget(g);
        assertFalse(breached(g, "group:" + g + ":cat:" + c1, a));
        assertEquals(3, allNotes(g), "second episode notified once; removal recovers silently");
    }

    @Test void paymentsAndOffsetsDoNotChangeGroupSpendingOrCreateAlerts() {
        int a = user(), b = user(), wa = wallet(a), wb = wallet(b), c = cats().get(0);
        int g = standalone(a, "Settlement group", 200000L);
        groups.add(g, a, b, null);
        expense(a, g, wa, c, 100000, LocalDateTime.now());
        expense(b, g, wb, c, 40000, LocalDateTime.now());
        alerts.evaluateGroupBudget(g);
        long spent = transactions.sumAmountByGroupBudgetId(g);
        assertEquals(140000L, spent);
        int before = allNotes(g);
        var debt = debts.listForGroup(g).stream().filter(d -> d.debtorUserId() == b).findFirst().orElseThrow();
        var dest = payments.debtDestination(debt.id(), b);
        payments.pay(b, debt.id(), new MemberPaymentService.PaymentRequest(a, wb, dest.walletId(), 10000L,
                UUID.randomUUID().toString(), debts.get(debt.id()).version(), dest.routingVersion()));
        var preview = offsets.previewGroup(g, a, b);
        var proposal = offsets.proposeGroup(g, a, b, UUID.randomUUID().toString(), preview);
        assertEquals("APPLIED", offsets.resolve(proposal.id(), b, "accept").status());
        assertEquals(spent, transactions.sumAmountByGroupBudgetId(g));
        alerts.evaluateGroupBudget(g);
        assertEquals(before, allNotes(g));
        assertEquals(0, notes(g, "GROUP_OVERRUN"));
    }

    @Test void standaloneChangesEnqueueExactlyOnceAndRollbackLeavesNoJob() {
        int a = user(), b = user(), wa = wallet(a), c = cats().get(0);
        int g = standalone(a, "Hooks group", null), other = standalone(a, "Hooks target", null);
        assertEquals(0, version(g));
        groups.budget(g, a, 100000L); assertEquals(1, version(g));
        groups.category(g, a, c, 5000L, false); assertEquals(2, version(g));
        groups.category(g, a, c, null, true); assertEquals(3, version(g));
        groups.add(g, a, b, null); assertEquals(4, version(g));
        groups.remove(g, a, b, false); assertEquals(5, version(g));
        var t = expense(a, g, wa, c, 1000, LocalDateTime.now()); assertEquals(6, version(g));
        var move = new TransactionEntity(); move.setGroupBudgetId(other);
        expenses.updateTransaction(t.getId(), move, a);
        assertEquals(7, version(g), "source group re-evaluated");
        assertEquals(1, version(other), "destination group re-evaluated");
        expenses.deleteTransaction(t.getId(), a);
        assertEquals(2, version(other));
        // Personal expense never creates a group job.
        int before = db.queryForObject("SELECT count(*) FROM group_alert_evaluation_jobs", Integer.class);
        var personal = new TransactionEntity(a, c, 500L, LocalDateTime.now()); personal.setWalletId(wa);
        expenses.createTransaction(personal);
        assertEquals(before, db.queryForObject("SELECT count(*) FROM group_alert_evaluation_jobs", Integer.class));
        // Rolled-back financial mutation leaves no durable job version change.
        int fresh = standalone(a, "Rollback group", null);
        var tx = new TransactionTemplate(txm);
        assertThrows(IllegalStateException.class, () -> tx.executeWithoutResult(st -> {
            expense(a, fresh, wa, c, 1000, LocalDateTime.now());
            throw new IllegalStateException("rollback");
        }));
        assertEquals(0, version(fresh));
        assertEquals(0, db.queryForObject("SELECT count(*) FROM transactions WHERE group_budget_id=?", Integer.class, fresh));
    }

    @Test void eventAlertKeepsTripNameAndEventEnqueueCompatibility() {
        int a = user(), w = wallet(a), c = cats().get(0);
        var event = events.createTrip(a, "Event Trip Name", LocalDate.now(), LocalDate.now(), 10000L);
        int g = event.getGroupBudgetId();
        int v0 = version(g);
        expense(a, g, w, c, 20000, LocalDateTime.now());
        assertEquals(v0 + 1, version(g));
        events.updateGroupBudgetLimit(event.getId(), a, 15000L);
        assertEquals(v0 + 2, version(g));
        alerts.evaluateGroupBudget(g);
        assertEquals(1, notes(g, "GROUP_OVERRUN"));
        assertTrue(db.queryForObject("SELECT title FROM notifications WHERE group_budget_id=?", String.class, g).contains("Event Trip Name"));
        assertEquals(20000L, transactions.sumAmountByGroupBudgetId(g));
        assertEquals(20000L, transactions.sumAmountByTripId(event.getId()), "legacy Trip query equals canonical group total");
    }

    @Test void archivedQueuedJobIsAcknowledgedNoOpAndHistoryRemains() {
        int a = user(), w = wallet(a), c = cats().get(0);
        int g = standalone(a, "Archive group", 10000L);
        expense(a, g, w, c, 20000, LocalDateTime.now()); // breach pending, job queued
        alerts.evaluateGroupBudget(g);
        assertEquals(1, notes(g, "GROUP_OVERRUN"));
        expense(a, g, w, c, 1000, LocalDateTime.now()); // new queued work
        groups.archive(g, a);
        var job = claim(g);
        assertTrue(worker.processSingleJob(job), "archived work is acknowledged");
        assertEquals(1, allNotes(g), "no post-archive effect");
        assertEquals(job.requestedVersion(), db.queryForObject("SELECT processed_version FROM group_alert_evaluation_jobs WHERE group_budget_id=?", Integer.class, g));
        assertEquals(1, notifications.findByUserIdOrderByCreatedAtDesc(a).stream().filter(n -> g == n.getGroupBudgetId()).count(), "history stays readable");
    }

    @Test void archiveWinsLockThenQueuedEvaluationCreatesNoBreach() throws Exception {
        int a = user(), w = wallet(a), c = cats().get(0);
        int g = standalone(a, "Race archive first", 10000L);
        expense(a, g, w, c, 20000, LocalDateTime.now());
        var pool = Executors.newSingleThreadExecutor();
        try {
            Future<GroupAlertEvaluationResult> pending = new TransactionTemplate(txm).execute(st -> {
                groups.archive(g, a);
                Future<GroupAlertEvaluationResult> f = pool.submit(() -> alerts.evaluateGroupBudget(g));
                try { waitForLockWait(); } catch (Exception e) { throw new IllegalStateException(e); }
                assertFalse(f.isDone(), "evaluation must wait for the archive transaction");
                return f;
            });
            assertFalse(pending.get(15, TimeUnit.SECONDS).isGroupBudgetFound());
            assertEquals(0, allNotes(g));
        } finally { pool.shutdownNow(); }
    }

    @Test void evaluationWinsLockThenArchiveWaitsAndKeepsEarlierNotification() throws Exception {
        int a = user(), w = wallet(a), c = cats().get(0);
        int g = standalone(a, "Race evaluation first", 10000L);
        expense(a, g, w, c, 20000, LocalDateTime.now());
        var pool = Executors.newSingleThreadExecutor();
        try {
            Future<?> archive = new TransactionTemplate(txm).execute(st -> {
                alerts.evaluateGroupBudget(g);
                Future<?> f = pool.submit(() -> groups.archive(g, a));
                try { waitForLockWait(); } catch (Exception e) { throw new IllegalStateException(e); }
                assertFalse(f.isDone(), "archive must wait for the evaluation transaction");
                return f;
            });
            archive.get(15, TimeUnit.SECONDS);
            assertEquals(1, notes(g, "GROUP_OVERRUN"), "pre-archive breach notification retained");
            assertNotNull(db.queryForObject("SELECT archived_at FROM group_budgets WHERE id=?", java.sql.Timestamp.class, g));
        } finally { pool.shutdownNow(); }
    }

    @Test void lostLeaseWorkerRollsBackAndReclaimedWorkerNotifiesExactlyOnce() {
        int a = user(), w = wallet(a), c = cats().get(0);
        int g = standalone(a, "Lease group", 10000L);
        expense(a, g, w, c, 20000, LocalDateTime.now());
        var stale = claim(g);
        db.update("UPDATE group_alert_evaluation_jobs SET locked_until=(clock_timestamp() AT TIME ZONE 'UTC') - interval '10 seconds' WHERE id=?", stale.id());
        var fresh = claim(g); // superseding worker re-claims the expired lease
        assertNotEquals(stale.lockedUntil(), fresh.lockedUntil());
        assertTrue(worker.processSingleJob(fresh));
        assertEquals(1, allNotes(g));
        assertFalse(worker.processSingleJob(stale), "expired/superseded worker is fenced");
        assertEquals(1, allNotes(g), "no duplicate or invalid side effect");
        assertEquals(1, db.queryForObject("SELECT count(*) FROM budget_alert_states WHERE group_budget_id=?", Integer.class, g));
    }

    @Test void expiredLeaseBeforeFirstEvaluationLeavesNoStatesOrNotifications() {
        int a = user(), w = wallet(a), c = cats().get(0);
        int g = standalone(a, "Expired group", 10000L);
        expense(a, g, w, c, 20000, LocalDateTime.now());
        var job = claim(g);
        db.update("UPDATE group_alert_evaluation_jobs SET locked_until=(clock_timestamp() AT TIME ZONE 'UTC') - interval '10 seconds' WHERE id=?", job.id());
        assertFalse(worker.processSingleJob(job));
        assertEquals(0, allNotes(g));
        assertEquals(0, db.queryForObject("SELECT count(*) FROM budget_alert_states WHERE group_budget_id=?", Integer.class, g));
    }
}
