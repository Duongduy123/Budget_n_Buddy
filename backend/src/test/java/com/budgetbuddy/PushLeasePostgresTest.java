package com.budgetbuddy;

import com.budgetbuddy.auth.*;
import com.budgetbuddy.budget.*;
import com.budgetbuddy.notification.*;
import com.budgetbuddy.push.*;
import com.budgetbuddy.alert.TransactionRunner;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.support.TransactionTemplate;
import java.time.*;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicInteger;
import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest(properties = {
    "spring.datasource.url=${BB_TEST_DB_URL:jdbc:postgresql://localhost:55432/bb_test}",
    "spring.datasource.username=${BB_TEST_DB_USER:bb_test}",
    "spring.datasource.password=${BB_TEST_DB_PASSWORD:bb_local_acceptance}",
    "budgetbuddy.alert-worker.enabled=false", "budgetbuddy.alert-worker.scheduler-enabled=false",
    "budgetbuddy.alert.daily-reevaluation-enabled=false", "budgetbuddy.push.enabled=false",
    "budgetbuddy.push.worker-enabled=false", "budgetbuddy.ai.mode=simulated"
})
@ActiveProfiles("postgres")
class PushLeasePostgresTest {
    @Autowired UserRepository users;
    @Autowired BudgetRepository budgets;
    @Autowired BudgetAlertStateRepository states;
    @Autowired NotificationRepository notifications;
    @Autowired PushSubscriptionRepository subscriptions;
    @Autowired TransactionRunner transactions;
    @Autowired PlatformTransactionManager transactionManager;
    @Autowired JdbcTemplate jdbc;

    private record Fixture(ClaimedNotification claim, Integer subscriptionId) {}

    private Fixture fixture() {
        Integer user = users.saveAndFlush(new UserEntity("Lease test", UUID.randomUUID()+"@test.invalid", "hash")).getId();
        Integer budget = budgets.saveAndFlush(new BudgetEntity(user, LocalDate.of(2026,11,1),100000L)).getId();
        BudgetAlertStateEntity state = new BudgetAlertStateEntity(user,"BUDGET","budget:"+budget,budget,null,null,"OVERRUN");
        state.setBreachEpisode(1);
        Integer stateId = states.saveAndFlush(state).getId();
        Integer notification = notifications.saveAndFlush(new NotificationEntity(user,stateId,1,"OVERRUN","Budget","Threshold reached")).getId();
        Integer subscription = subscriptions.saveAndFlush(new PushSubscriptionEntity(user,"fixture-"+UUID.randomUUID(),"WEB","test")).getId();
        ClaimedNotification claim = transactions.runInTransaction(() -> {
            notifications.claimNotificationForDelivery(notification, 60);
            NotificationEntity reloaded = notifications.findById(notification).orElseThrow();
            return new ClaimedNotification(reloaded.getId(),user,reloaded.getAttemptCount(),reloaded.getProcessingLeaseUntil());
        });
        return new Fixture(claim,subscription);
    }

    private void supersede(Fixture fixture) {
        TransactionTemplate independent = new TransactionTemplate(transactionManager);
        independent.setPropagationBehavior(TransactionDefinition.PROPAGATION_REQUIRES_NEW);
        independent.execute(status -> {
            jdbc.update("UPDATE notifications SET processing_lease_until = processing_lease_until + interval '1 minute' WHERE id = ?", fixture.claim().id());
            return null;
        });
    }

    private PushDeliveryWorkerService worker(PushSender sender) {
        return new PushDeliveryWorkerService(notifications,subscriptions,sender,new WebPushProperties(),transactions);
    }

    @Test void supersededClaimNeverCallsProvider() {
        Fixture fixture = fixture();
        supersede(fixture);
        AtomicInteger sends = new AtomicInteger();
        assertFalse(worker((subscription, notification) -> {
            sends.incrementAndGet();
            return PushDeliveryResult.success("unused");
        }).processSingleNotification(fixture.claim()));
        assertEquals(0,sends.get());
        assertTrue(subscriptions.existsById(fixture.subscriptionId()));
    }

    @Test void leaseLostDuringSendRollsBackPruning() {
        Fixture fixture = fixture();
        assertFalse(worker((subscription, notification) -> {
            supersede(fixture);
            return PushDeliveryResult.expiredRegistration(410,"UNREGISTERED");
        }).processSingleNotification(fixture.claim()));
        assertTrue(subscriptions.existsById(fixture.subscriptionId()));
        assertEquals("PENDING",notifications.findById(fixture.claim().id()).orElseThrow().getStatus());
        assertNotEquals(fixture.claim().processingLeaseUntil(), notifications.findById(fixture.claim().id()).orElseThrow().getProcessingLeaseUntil());
    }

    @Test void leaseLostDuringSuccessfulSendRollsBackSubscriptionTimestamp() {
        Fixture fixture = fixture();
        assertFalse(worker((subscription, notification) -> {
            supersede(fixture);
            return PushDeliveryResult.success("accepted-before-lease-loss");
        }).processSingleNotification(fixture.claim()));
        assertNull(subscriptions.findById(fixture.subscriptionId()).orElseThrow().getLastSuccessAt());
        assertEquals("PENDING",notifications.findById(fixture.claim().id()).orElseThrow().getStatus());
    }

    @Test void leaseLostDuringTransientFailurePreservesNewClaim() {
        Fixture fixture = fixture();
        assertFalse(worker((subscription, notification) -> {
            supersede(fixture);
            return PushDeliveryResult.transientFailure(503,"UNAVAILABLE");
        }).processSingleNotification(fixture.claim()));
        assertTrue(subscriptions.existsById(fixture.subscriptionId()));
        NotificationEntity reloaded = notifications.findById(fixture.claim().id()).orElseThrow();
        assertNotEquals(fixture.claim().processingLeaseUntil(), reloaded.getProcessingLeaseUntil());
        assertNull(reloaded.getLastError());
    }

    @Test void liveLeaseKeepsPushErrorSemanticsAndCommitsExpectedEffects() {
        Fixture success = fixture();
        assertTrue(worker((subscription, notification) -> PushDeliveryResult.success("accepted"))
                .processSingleNotification(success.claim()));
        assertEquals("SENT", notifications.findById(success.claim().id()).orElseThrow().getStatus());
        assertNotNull(subscriptions.findById(success.subscriptionId()).orElseThrow().getLastSuccessAt());

        Fixture malformed = fixture();
        assertTrue(worker((subscription, notification) -> PushDeliveryResult.permanentFailure(400,"INVALID_ARGUMENT"))
                .processSingleNotification(malformed.claim()));
        assertEquals("FAILED", notifications.findById(malformed.claim().id()).orElseThrow().getStatus());
        assertTrue(subscriptions.existsById(malformed.subscriptionId()));

        Fixture expired = fixture();
        assertTrue(worker((subscription, notification) -> PushDeliveryResult.expiredRegistration(410,"UNREGISTERED"))
                .processSingleNotification(expired.claim()));
        assertEquals("FAILED", notifications.findById(expired.claim().id()).orElseThrow().getStatus());
        assertFalse(subscriptions.existsById(expired.subscriptionId()));

        Fixture transientError = fixture();
        assertFalse(worker((subscription, notification) -> PushDeliveryResult.transientFailure(503,"UNAVAILABLE"))
                .processSingleNotification(transientError.claim()));
        assertEquals("PENDING", notifications.findById(transientError.claim().id()).orElseThrow().getStatus());
        assertNotNull(notifications.findById(transientError.claim().id()).orElseThrow().getNextAttemptAt());
        assertTrue(subscriptions.existsById(transientError.subscriptionId()));
    }
}
