package com.budgetbuddy;

import com.budgetbuddy.alert.AlertEvaluationJobEntity;
import com.budgetbuddy.budget.BudgetAlertStateEntity;
import com.budgetbuddy.budget.BudgetCategoryLimitEntity;
import com.budgetbuddy.budget.BudgetEntity;
import com.budgetbuddy.category.CategoryEntity;
import com.budgetbuddy.event.GroupBudgetCategoryLimitEntity;
import com.budgetbuddy.event.GroupBudgetEntity;
import com.budgetbuddy.event.GroupBudgetMemberEntity;
import com.budgetbuddy.notification.NotificationEntity;
import com.budgetbuddy.push.PushSubscriptionEntity;
import com.budgetbuddy.transaction.TransactionEntity;
import com.budgetbuddy.event.TripEntity;
import com.budgetbuddy.auth.UserEntity;
import com.budgetbuddy.budget.BudgetAlertStateRepository;
import com.budgetbuddy.budget.BudgetRepository;
import com.budgetbuddy.notification.NotificationRepository;
import com.budgetbuddy.push.PushSubscriptionRepository;
import com.budgetbuddy.auth.UserRepository;
import com.budgetbuddy.alert.TransactionRunner;
import com.budgetbuddy.push.ClaimedNotification;
import com.budgetbuddy.push.PushDeliveryWorkerService;
import com.budgetbuddy.push.PushSender;
import com.budgetbuddy.push.SimulatedPushSender;
import com.budgetbuddy.push.WebPushProperties;
import jakarta.persistence.EntityManager;
import jakarta.persistence.EntityManagerFactory;
import org.hibernate.cfg.AvailableSettings;
import org.hibernate.cfg.Configuration;
import org.junit.jupiter.api.*;
import org.springframework.data.jpa.repository.support.JpaRepositoryFactory;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.concurrent.*;
import java.util.function.Supplier;

import static org.junit.jupiter.api.Assertions.*;

/**
 * Focused Integration Tests for Slice 4E.2: Reliable Push Notification Delivery Backend.
 * Tests Web Push dispatch, subscription pruning, retries, bounded backoff, concurrency,
 * and crash recovery against isolated PostgreSQL 16 testdb.
 */
public class PushDeliveryIntegrationTest {

    private static final String SAFE_TEST_DB_NAME = "budgetbuddy_testdb";
    private static final String SAFE_TEST_DB_URL = "jdbc:postgresql://localhost:5432/" + SAFE_TEST_DB_NAME;
    private static final String USER = "budgetbuddy";
    private static final String PASS = "budgetbuddy_secret";

    private static EntityManagerFactory emf;
    private EntityManager em;

    private UserRepository userRepository;
    private BudgetRepository budgetRepository;
    private BudgetAlertStateRepository budgetAlertStateRepository;
    private NotificationRepository notificationRepository;
    private PushSubscriptionRepository pushSubscriptionRepository;

    private WebPushProperties pushProperties;
    private PushSender pushSender;
    private PushDeliveryWorkerService workerService;

    @BeforeAll
    static void setUpAll() {
        FlywayMigrationIntegrationTest.assertSafeTestDatabase(SAFE_TEST_DB_URL, USER, PASS);

        Configuration configuration = new Configuration();
        configuration.addAnnotatedClass(UserEntity.class);
        configuration.addAnnotatedClass(CategoryEntity.class);
        configuration.addAnnotatedClass(BudgetEntity.class);
        configuration.addAnnotatedClass(BudgetCategoryLimitEntity.class);
        configuration.addAnnotatedClass(TransactionEntity.class);
        configuration.addAnnotatedClass(GroupBudgetEntity.class);
        configuration.addAnnotatedClass(TripEntity.class);
        configuration.addAnnotatedClass(GroupBudgetMemberEntity.class);
        configuration.addAnnotatedClass(GroupBudgetCategoryLimitEntity.class);
        configuration.addAnnotatedClass(BudgetAlertStateEntity.class);
        configuration.addAnnotatedClass(NotificationEntity.class);
        configuration.addAnnotatedClass(AlertEvaluationJobEntity.class);
        configuration.addAnnotatedClass(PushSubscriptionEntity.class);

        configuration.setProperty(AvailableSettings.JAKARTA_JDBC_URL, SAFE_TEST_DB_URL);
        configuration.setProperty(AvailableSettings.JAKARTA_JDBC_USER, USER);
        configuration.setProperty(AvailableSettings.JAKARTA_JDBC_PASSWORD, PASS);
        configuration.setProperty(AvailableSettings.JAKARTA_JDBC_DRIVER, "org.postgresql.Driver");
        configuration.setProperty(AvailableSettings.HBM2DDL_AUTO, "validate");
        configuration.setProperty(AvailableSettings.SHOW_SQL, "false");

        emf = configuration.buildSessionFactory();
    }

    @AfterAll
    static void tearDownAll() {
        if (emf != null && emf.isOpen()) {
            emf.close();
        }
    }

    @BeforeEach
    void setUp() {
        em = emf.createEntityManager();
        JpaRepositoryFactory repoFactory = new JpaRepositoryFactory(em);

        userRepository = repoFactory.getRepository(UserRepository.class);
        budgetRepository = repoFactory.getRepository(BudgetRepository.class);
        budgetAlertStateRepository = repoFactory.getRepository(BudgetAlertStateRepository.class);
        notificationRepository = repoFactory.getRepository(NotificationRepository.class);
        pushSubscriptionRepository = repoFactory.getRepository(PushSubscriptionRepository.class);

        pushProperties = new WebPushProperties();
        pushProperties.setEnabled(true);
        pushProperties.setWorkerEnabled(true);
        pushProperties.setBatchSize(10);
        pushProperties.setLeaseDurationSeconds(30);
        pushProperties.setMaxAttempts(5);
        pushProperties.setBackoffInitialDelaySeconds(2);
        pushProperties.setBackoffMultiplier(2.0);
        pushProperties.setBackoffMaxDelaySeconds(60);

        pushSender = new SimulatedPushSender();

        TransactionRunner txRunner = new TransactionRunner() {
            @Override
            public <T> T runInTransaction(Supplier<T> action) {
                em.getTransaction().begin();
                try {
                    T result = action.get();
                    em.getTransaction().commit();
                    return result;
                } catch (Exception ex) {
                    if (em.getTransaction().isActive()) {
                        em.getTransaction().rollback();
                    }
                    throw ex;
                }
            }
        };

        workerService = new PushDeliveryWorkerService(
                notificationRepository,
                pushSubscriptionRepository,
                pushSender,
                pushProperties,
                txRunner
        );

        // Clean tables
        em.getTransaction().begin();
        em.createNativeQuery("DELETE FROM push_subscriptions").executeUpdate();
        em.createNativeQuery("DELETE FROM notifications").executeUpdate();
        em.createNativeQuery("DELETE FROM budget_alert_states").executeUpdate();
        em.createNativeQuery("DELETE FROM budgets").executeUpdate();
        em.createNativeQuery("DELETE FROM users").executeUpdate();
        em.getTransaction().commit();
    }

    @AfterEach
    void tearDown() {
        if (em != null && em.isOpen()) {
            if (em.getTransaction().isActive()) {
                em.getTransaction().rollback();
            }
            em.close();
        }
    }

    private UserEntity createUser(String name, String email) {
        em.getTransaction().begin();
        UserEntity user = new UserEntity(name, email, "hashed_pw");
        user = userRepository.save(user);
        em.getTransaction().commit();
        return user;
    }

    private BudgetEntity createBudget(UserEntity user, LocalDate month, Long totalLimit) {
        em.getTransaction().begin();
        BudgetEntity b = new BudgetEntity(user.getId(), month, totalLimit);
        b = budgetRepository.save(b);
        em.getTransaction().commit();
        return b;
    }

    private BudgetAlertStateEntity createAlertState(UserEntity user, BudgetEntity budget, int episode) {
        em.getTransaction().begin();
        BudgetAlertStateEntity state = new BudgetAlertStateEntity(
                user.getId(), "BUDGET", "budget:" + budget.getId(), budget.getId(), null, null, "OVERRUN"
        );
        state.setIsBreached(true);
        state.setBreachEpisode(episode);
        state = budgetAlertStateRepository.save(state);
        em.getTransaction().commit();
        return state;
    }

    private NotificationEntity createPendingNotification(UserEntity user, BudgetAlertStateEntity state, int episode) {
        em.getTransaction().begin();
        NotificationEntity n = new NotificationEntity(
                user.getId(), state.getId(), episode, "OVERRUN", "Budget Breach", "Spent 100% of budget"
        );
        n.setBudgetId(state.getBudgetId());
        n.setStatus("PENDING");
        n.setChannel("PUSH");
        n.setAttemptCount(0);
        n.setMaxAttempts(5);
        n = notificationRepository.save(n);
        em.getTransaction().commit();
        return n;
    }

    private PushSubscriptionEntity createSubscription(UserEntity user, String endpoint) {
        em.getTransaction().begin();
        PushSubscriptionEntity sub = new PushSubscriptionEntity(
                user.getId(), endpoint, "WEB", "Chrome/130"
        );
        sub = pushSubscriptionRepository.save(sub);
        em.getTransaction().commit();
        return sub;
    }

    // ── 1. No Subscriptions: Marks FAILED (no external push sent) ───────────

    @Test
    @DisplayName("01. Notification for user with 0 subscriptions marks FAILED without external push")
    void test01_NoSubscriptions_MarksFailedNoExternalDelivery() {
        UserEntity user = createUser("User 01", "user01_push@test.vn");
        BudgetEntity budget = createBudget(user, LocalDate.of(2026, 11, 1), 1_000_000L);
        BudgetAlertStateEntity state = createAlertState(user, budget, 1);
        NotificationEntity notification = createPendingNotification(user, state, 1);

        assertEquals("PENDING", notification.getStatus());
        assertNull(notification.getSentAt());

        int processed = workerService.processNextBatch();
        assertEquals(1, processed);

        em.clear();
        NotificationEntity updated = notificationRepository.findById(notification.getId()).orElseThrow();
        assertEquals("FAILED", updated.getStatus(), "0 subscriptions must mark delivery as FAILED under V1 schema");
        assertNull(updated.getSentAt(), "sent_at must remain null because no external push was sent");
        assertNull(updated.getProviderMessageId(), "provider_message_id must be null");
        assertEquals("NO_ACTIVE_SUBSCRIPTIONS", updated.getLastError());
        assertNull(updated.getProcessingLeaseUntil());
        assertNull(updated.getReadAt(), "read_at must remain independent (null)");
    }

    // ── 2. Single Subscription: Successful Push Delivery ──────────────────────

    @Test
    @DisplayName("02. Notification for user with 1 active subscription is dispatched and marked SENT")
    void test02_SingleSubscription_SuccessfulDelivery() {
        UserEntity user = createUser("User 02", "user02_push@test.vn");
        BudgetEntity budget = createBudget(user, LocalDate.of(2026, 11, 1), 1_000_000L);
        BudgetAlertStateEntity state = createAlertState(user, budget, 1);
        NotificationEntity notification = createPendingNotification(user, state, 1);
        PushSubscriptionEntity sub = createSubscription(user, "https://push.example.com/device-user02");

        int processed = workerService.processNextBatch();
        assertEquals(1, processed);

        em.clear();
        NotificationEntity updated = notificationRepository.findById(notification.getId()).orElseThrow();
        assertEquals("SENT", updated.getStatus());
        assertNotNull(updated.getSentAt());
        assertNotNull(updated.getProviderMessageId());
        assertTrue(updated.getProviderMessageId().startsWith("wp-"));
        assertNull(updated.getProcessingLeaseUntil());

        PushSubscriptionEntity updatedSub = pushSubscriptionRepository.findById(sub.getId()).orElseThrow();
        assertNotNull(updatedSub.getLastSuccessAt(), "Subscription last_success_at must be updated on delivery");
    }

    // ── 3. Multiple Subscriptions: Multicast Delivery ────────────────────────

    @Test
    @DisplayName("03. Notification for user with multiple devices delivers to all active subscriptions")
    void test03_MultipleSubscriptions_MulticastDelivery() {
        UserEntity user = createUser("User 03", "user03_push@test.vn");
        BudgetEntity budget = createBudget(user, LocalDate.of(2026, 11, 1), 1_000_000L);
        BudgetAlertStateEntity state = createAlertState(user, budget, 1);
        NotificationEntity notification = createPendingNotification(user, state, 1);

        PushSubscriptionEntity sub1 = createSubscription(user, "https://push.example.com/device-1");
        PushSubscriptionEntity sub2 = createSubscription(user, "https://push.example.com/device-2");

        int processed = workerService.processNextBatch();
        assertEquals(1, processed);

        em.clear();
        NotificationEntity updated = notificationRepository.findById(notification.getId()).orElseThrow();
        assertEquals("SENT", updated.getStatus());

        PushSubscriptionEntity s1 = pushSubscriptionRepository.findById(sub1.getId()).orElseThrow();
        PushSubscriptionEntity s2 = pushSubscriptionRepository.findById(sub2.getId()).orElseThrow();
        assertNotNull(s1.getLastSuccessAt());
        assertNotNull(s2.getLastSuccessAt());
    }

    // ── 4. Expired Subscription (410 Gone / 404 Not Found) Pruning ───────────

    @Test
    @DisplayName("04. Expired/invalid subscriptions (410/404) are automatically pruned from database")
    void test04_ExpiredSubscription_PrunedFromDatabase() {
        UserEntity user = createUser("User 04", "user04_push@test.vn");
        BudgetEntity budget = createBudget(user, LocalDate.of(2026, 11, 1), 1_000_000L);
        BudgetAlertStateEntity state = createAlertState(user, budget, 1);
        NotificationEntity notification = createPendingNotification(user, state, 1);

        PushSubscriptionEntity deadSub = createSubscription(user, "https://push.example.com/expired-410-device");
        PushSubscriptionEntity activeSub = createSubscription(user, "https://push.example.com/active-device");

        int processed = workerService.processNextBatch();
        assertEquals(1, processed);

        em.clear();
        // Dead subscription was pruned
        assertTrue(pushSubscriptionRepository.findByEndpoint(deadSub.getEndpoint()).isEmpty(),
                "Expired 410 subscription must be deleted from push_subscriptions table");

        // Active subscription remains
        assertTrue(pushSubscriptionRepository.findByEndpoint(activeSub.getEndpoint()).isPresent());

        NotificationEntity updated = notificationRepository.findById(notification.getId()).orElseThrow();
        assertEquals("SENT", updated.getStatus());
    }

    @Test
    @DisplayName("04b. When ALL subscriptions are 410/404, all are pruned and notification transitions to FAILED")
    void test04b_AllExpiredSubscriptions_TransitionsToFailed() {
        UserEntity user = createUser("User 04b", "user04b_push@test.vn");
        BudgetEntity budget = createBudget(user, LocalDate.of(2026, 11, 1), 1_000_000L);
        BudgetAlertStateEntity state = createAlertState(user, budget, 1);
        NotificationEntity notification = createPendingNotification(user, state, 1);

        PushSubscriptionEntity deadSub1 = createSubscription(user, "https://push.example.com/expired-410-device1");
        PushSubscriptionEntity deadSub2 = createSubscription(user, "https://push.example.com/invalid-404-device2");

        int processed = workerService.processNextBatch();
        assertEquals(1, processed);

        em.clear();
        assertTrue(pushSubscriptionRepository.findByUserId(user.getId()).isEmpty(),
                "All expired subscriptions must be pruned");

        NotificationEntity updated = notificationRepository.findById(notification.getId()).orElseThrow();
        assertEquals("FAILED", updated.getStatus());
        assertNull(updated.getSentAt());
        assertEquals("ALL_SUBSCRIPTIONS_EXPIRED", updated.getLastError());
    }

    @Test
    @DisplayName("04c. Payload/config errors (400/403) preserve device registration while marking delivery FAILED")
    void test04c_PayloadOrConfigError_PreservesRegistrationAndMarksFailed() {
        UserEntity user = createUser("User 04c", "user04c_push@test.vn");
        BudgetEntity budget = createBudget(user, LocalDate.of(2026, 11, 1), 1_000_000L);
        BudgetAlertStateEntity state = createAlertState(user, budget, 1);
        NotificationEntity notification = createPendingNotification(user, state, 1);

        PushSubscriptionEntity validSub = createSubscription(user, "https://push.example.com/invalid-argument-400-device");

        int processed = workerService.processNextBatch();
        assertEquals(1, processed);

        em.clear();
        // Valid subscription MUST survive (not deleted!)
        assertTrue(pushSubscriptionRepository.findById(validSub.getId()).isPresent(),
                "Device subscription MUST survive non-retryable payload error 400");

        NotificationEntity updated = notificationRepository.findById(notification.getId()).orElseThrow();
        assertEquals("FAILED", updated.getStatus(), "Notification must transition to FAILED for permanent non-retryable error");
        assertNull(updated.getSentAt());
        assertNotNull(updated.getLastError());
        assertTrue(updated.getLastError().contains("Invalid") || updated.getLastError().contains("400"));
    }

    // ── 5. Transient Failure & Bounded Exponential Backoff ───────────────────

    @Test
    @DisplayName("05. Transient failure (503) increments attempt_count and schedules retry with backoff")
    void test05_TransientFailure_SchedulesRetryWithBackoff() {
        UserEntity user = createUser("User 05", "user05_push@test.vn");
        BudgetEntity budget = createBudget(user, LocalDate.of(2026, 11, 1), 1_000_000L);
        BudgetAlertStateEntity state = createAlertState(user, budget, 1);
        NotificationEntity notification = createPendingNotification(user, state, 1);

        createSubscription(user, "https://push.example.com/transient-503-device");

        int processed = workerService.processNextBatch();
        assertEquals(0, processed, "Transient failure notification must not be counted as delivered");

        em.clear();
        NotificationEntity updated = notificationRepository.findById(notification.getId()).orElseThrow();
        assertEquals("PENDING", updated.getStatus());
        assertEquals(1, updated.getAttemptCount());
        assertNotNull(updated.getNextAttemptAt(), "next_attempt_at must be scheduled");
        assertTrue(updated.getNextAttemptAt().isAfter(LocalDateTime.now(ZoneOffset.UTC).minusSeconds(5)));
        assertNotNull(updated.getLastError());
        assertTrue(updated.getLastError().contains("503") || updated.getLastError().contains("unavailable"));
        assertNull(updated.getProcessingLeaseUntil());
    }

    // ── 6. Maximum Attempts Cap & Terminal FAILED Transition ─────────────────

    @Test
    @DisplayName("06. When attempt_count reaches max_attempts (5), notification transitions to FAILED")
    void test06_MaxAttemptsReached_TransitionsToFailed() {
        UserEntity user = createUser("User 06", "user06_push@test.vn");
        BudgetEntity budget = createBudget(user, LocalDate.of(2026, 11, 1), 1_000_000L);
        BudgetAlertStateEntity state = createAlertState(user, budget, 1);
        NotificationEntity notification = createPendingNotification(user, state, 1);

        // Fast forward attempt_count to 4
        em.getTransaction().begin();
        em.createNativeQuery("UPDATE notifications SET attempt_count = 4 WHERE id = " + notification.getId()).executeUpdate();
        em.getTransaction().commit();

        createSubscription(user, "https://push.example.com/transient-503-device");

        int processed = workerService.processNextBatch();
        assertEquals(0, processed);

        em.clear();
        NotificationEntity updated = notificationRepository.findById(notification.getId()).orElseThrow();
        assertEquals("FAILED", updated.getStatus(), "Notification must transition to FAILED after reaching max attempts");
        assertEquals(5, updated.getAttemptCount());
        assertNull(updated.getNextAttemptAt());
        assertNull(updated.getProcessingLeaseUntil());
        assertNotNull(updated.getLastError());
    }

    // ── 7. Concurrent Delivery Workers (FOR UPDATE SKIP LOCKED) ──────────────

    @Test
    @DisplayName("07. Concurrent delivery workers claim disjoint sets of notifications without colliding")
    void test07_ConcurrentWorkers_ClaimDisjointBatches() throws Exception {
        UserEntity user = createUser("User 07", "user07_push@test.vn");
        BudgetEntity budget = createBudget(user, LocalDate.of(2026, 11, 1), 1_000_000L);
        BudgetAlertStateEntity state = createAlertState(user, budget, 1);

        NotificationEntity n1 = createPendingNotification(user, state, 1);
        NotificationEntity n2 = createPendingNotification(user, state, 2);

        EntityManager em1 = emf.createEntityManager();
        EntityManager em2 = emf.createEntityManager();
        ExecutorService executor = Executors.newFixedThreadPool(2);
        try {
            PushDeliveryWorkerService worker1 = createWorkerService(em1);
            PushDeliveryWorkerService worker2 = createWorkerService(em2);

            CountDownLatch latch = new CountDownLatch(1);

            Callable<List<ClaimedNotification>> claimTask1 = () -> {
                latch.await();
                return worker1.claimEligibleNotifications(1, 30);
            };
            Callable<List<ClaimedNotification>> claimTask2 = () -> {
                latch.await();
                return worker2.claimEligibleNotifications(1, 30);
            };

            Future<List<ClaimedNotification>> future1 = executor.submit(claimTask1);
            Future<List<ClaimedNotification>> future2 = executor.submit(claimTask2);

            latch.countDown();

            List<ClaimedNotification> batch1 = future1.get(5, TimeUnit.SECONDS);
            List<ClaimedNotification> batch2 = future2.get(5, TimeUnit.SECONDS);

            assertEquals(1, batch1.size());
            assertEquals(1, batch2.size());
            assertNotEquals(batch1.get(0).id(), batch2.get(0).id(),
                    "Concurrent workers must claim distinct notification IDs using FOR UPDATE SKIP LOCKED");
        } finally {
            executor.shutdown();
            if (em1.isOpen()) em1.close();
            if (em2.isOpen()) em2.close();
        }
    }

    private PushDeliveryWorkerService createWorkerService(EntityManager customEm) {
        JpaRepositoryFactory repoFactory = new JpaRepositoryFactory(customEm);
        NotificationRepository notifRepo = repoFactory.getRepository(NotificationRepository.class);
        PushSubscriptionRepository subRepo = repoFactory.getRepository(PushSubscriptionRepository.class);
        TransactionRunner customRunner = new TransactionRunner() {
            @Override
            public <T> T runInTransaction(Supplier<T> action) {
                customEm.getTransaction().begin();
                try {
                    T result = action.get();
                    customEm.getTransaction().commit();
                    return result;
                } catch (Exception ex) {
                    if (customEm.getTransaction().isActive()) {
                        customEm.getTransaction().rollback();
                    }
                    throw ex;
                }
            }
        };
        return new PushDeliveryWorkerService(
                notifRepo,
                subRepo,
                pushSender,
                pushProperties,
                customRunner
        );
    }

    // ── 8. Worker Crash Recovery ─────────────────────────────────────────────

    @Test
    @DisplayName("08. Crashed worker's notification with expired lease is safely recovered by another worker")
    void test08_CrashedWorker_ExpiredLeaseRecovered() {
        UserEntity user = createUser("User 08", "user08_push@test.vn");
        BudgetEntity budget = createBudget(user, LocalDate.of(2026, 11, 1), 1_000_000L);
        BudgetAlertStateEntity state = createAlertState(user, budget, 1);
        NotificationEntity notification = createPendingNotification(user, state, 1);

        // Simulate crash: notification left in PENDING with processing_lease_until in past
        em.getTransaction().begin();
        em.createNativeQuery(
                "UPDATE notifications SET processing_lease_until = (clock_timestamp() AT TIME ZONE 'UTC') - INTERVAL '5 minutes' WHERE id = " + notification.getId()
        ).executeUpdate();
        em.getTransaction().commit();

        List<ClaimedNotification> recovered = workerService.claimEligibleNotifications(1, 30);
        assertEquals(1, recovered.size(), "Expired lease candidate must be claimed by recovery worker");
        assertEquals(notification.getId(), recovered.get(0).id());
    }

    // ── 9. Financial Mutation Rollback Independence ──────────────────────────

    @Test
    @DisplayName("09. Push delivery failure does not roll back financial transaction or alter read state")
    void test09_PushFailure_IndependentOfFinancialTransactionAndReadState() {
        UserEntity user = createUser("User 09", "user09_push@test.vn");
        BudgetEntity budget = createBudget(user, LocalDate.of(2026, 11, 1), 1_000_000L);
        BudgetAlertStateEntity state = createAlertState(user, budget, 1);
        NotificationEntity notification = createPendingNotification(user, state, 1);

        createSubscription(user, "https://push.example.com/transient-503-device");

        workerService.processNextBatch();

        em.clear();
        // Financial budget still exists and intact
        assertTrue(budgetRepository.findById(budget.getId()).isPresent(), "Budget must remain intact");

        // Alert state still exists and intact
        BudgetAlertStateEntity alertState = budgetAlertStateRepository.findById(state.getId()).orElseThrow();
        assertTrue(alertState.getIsBreached(), "Alert state breach status must remain intact");

        // Notification readAt still null
        NotificationEntity n = notificationRepository.findById(notification.getId()).orElseThrow();
        assertNull(n.getReadAt(), "Notification read_at must not be mutated by push delivery");
    }
}
