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
import com.budgetbuddy.alert.AlertEvaluationJobRepository;
import com.budgetbuddy.budget.BudgetAlertStateRepository;
import com.budgetbuddy.budget.BudgetCategoryLimitRepository;
import com.budgetbuddy.budget.BudgetRepository;
import com.budgetbuddy.category.CategoryRepository;
import com.budgetbuddy.notification.NotificationRepository;
import com.budgetbuddy.transaction.TransactionRepository;
import com.budgetbuddy.auth.UserRepository;
import com.budgetbuddy.alert.AlertEvaluationJobEnqueueService;
import com.budgetbuddy.budget.BudgetService;
import com.budgetbuddy.transaction.TransactionService;
import com.budgetbuddy.alert.AlertEvaluationService;
import com.budgetbuddy.alert.AlertEvaluationWorkerService;
import com.budgetbuddy.alert.AlertJobLeaseService;
import com.budgetbuddy.alert.AlertWorkerProperties;
import com.budgetbuddy.alert.ClaimedJob;
import com.budgetbuddy.alert.ThresholdAlertEvaluationPolicy;
import com.budgetbuddy.alert.TransactionRunner;
import jakarta.persistence.EntityManager;
import jakarta.persistence.EntityManagerFactory;
import org.hibernate.cfg.AvailableSettings;
import org.hibernate.cfg.Configuration;
import org.junit.jupiter.api.*;
import org.springframework.data.jpa.repository.support.JpaRepositoryFactory;

import java.time.Duration;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.temporal.ChronoUnit;
import java.util.*;
import java.util.concurrent.*;
import java.util.function.Supplier;

import static org.junit.jupiter.api.Assertions.*;

/**
 * Focused PostgreSQL 16 Integration Tests for Slice 4D:
 * Durable Alert Evaluation Worker.
 *
 * Runs strictly against isolated "budgetbuddy_testdb" on port 5432 with Hibernate ddl-auto=validate.
 *
 * Verifies all required Task Contract invariants:
 * 1. Due jobs are processed; future-scheduled jobs are not.
 * 2. Concurrent workers cannot claim the same valid lease.
 * 3. Active lease is respected even when Slice 4B UPSERT changes status=PENDING on new enqueue.
 * 4. Expired claims can recover safely.
 * 5. Successful evaluation advances processed_version without falsely acknowledging newer work.
 * 6. Re-enqueue during active processing does not lose the new request.
 * 7. Retry/backoff is bounded, with explicit terminal-failure policy.
 * 8. A new financial mutation can reactivate an exhausted job according to documented policy.
 * 9. Stale workers cannot finalize claims they no longer own (superseded claim).
 * 10. Stale workers cannot finalize claims with expired lease.
 * 11. Repeated evaluation does not duplicate notifications for an existing breach episode.
 * 12. Worker errors do not corrupt financial data or partially commit inconsistent alert state.
 * 13. Real end-to-end pipeline: mutation -> durable job -> worker -> OVERRUN alert -> PENDING notification.
 * 14. Repeated crash/poison-pill jobs exceeding max attempts safely transition to FAILED.
 */
public class AlertEvaluationWorkerIntegrationTest {

    private static final String SAFE_TEST_DB_NAME = "budgetbuddy_testdb";
    private static final String SAFE_TEST_DB_URL = "jdbc:postgresql://localhost:5432/" + SAFE_TEST_DB_NAME;
    private static final String USER = "budgetbuddy";
    private static final String PASS = "budgetbuddy_secret";

    private static EntityManagerFactory emf;
    private EntityManager em;

    private UserRepository userRepository;
    private CategoryRepository categoryRepository;
    private BudgetRepository budgetRepository;
    private BudgetCategoryLimitRepository budgetCategoryLimitRepository;
    private TransactionRepository transactionRepository;
    private BudgetAlertStateRepository budgetAlertStateRepository;
    private NotificationRepository notificationRepository;
    private AlertEvaluationJobRepository alertEvaluationJobRepository;

    private AlertEvaluationJobEnqueueService enqueueService;
    private AlertEvaluationService evaluationService;
    private AlertJobLeaseService leaseService;
    private AlertEvaluationWorkerService workerService;
    private AlertWorkerProperties workerProperties;
    private TransactionService transactionService;
    private BudgetService budgetService;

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
        categoryRepository = repoFactory.getRepository(CategoryRepository.class);
        budgetRepository = repoFactory.getRepository(BudgetRepository.class);
        budgetCategoryLimitRepository = repoFactory.getRepository(BudgetCategoryLimitRepository.class);
        transactionRepository = repoFactory.getRepository(TransactionRepository.class);
        budgetAlertStateRepository = repoFactory.getRepository(BudgetAlertStateRepository.class);
        notificationRepository = repoFactory.getRepository(NotificationRepository.class);
        alertEvaluationJobRepository = repoFactory.getRepository(AlertEvaluationJobRepository.class);

        enqueueService = new AlertEvaluationJobEnqueueService(alertEvaluationJobRepository);
        evaluationService = new AlertEvaluationService(
                budgetRepository,
                budgetCategoryLimitRepository,
                transactionRepository,
                budgetAlertStateRepository,
                notificationRepository,
                new ThresholdAlertEvaluationPolicy()
        );

        TransactionRunner txRunner = new TransactionRunner() {
            @Override
            public <T> T runInTransaction(Supplier<T> action) {
                return inTx(action);
            }
        };

        leaseService = new AlertJobLeaseService(alertEvaluationJobRepository, txRunner);

        workerProperties = new AlertWorkerProperties();
        workerProperties.setEnabled(true);
        workerProperties.setBatchSize(10);
        workerProperties.setLeaseDurationSeconds(30);
        workerProperties.setMaxAttempts(3);
        workerProperties.setBackoffInitialDelaySeconds(2);
        workerProperties.setBackoffMultiplier(2.0);
        workerProperties.setBackoffMaxDelaySeconds(60);

        workerService = new AlertEvaluationWorkerService(leaseService, evaluationService, workerProperties, txRunner);

        transactionService = new TransactionService(
                transactionRepository,
                categoryRepository,
                null,
                null,
                enqueueService
        );
        budgetService = new BudgetService(
                budgetRepository,
                budgetCategoryLimitRepository,
                categoryRepository,
                enqueueService
        );

        // Clean tables in safe FK dependency order
        em.getTransaction().begin();
        em.createNativeQuery("DELETE FROM push_subscriptions").executeUpdate();
        em.createNativeQuery("DELETE FROM alert_evaluation_jobs").executeUpdate();
        em.createNativeQuery("DELETE FROM notifications").executeUpdate();
        em.createNativeQuery("DELETE FROM budget_alert_states").executeUpdate();
        em.createNativeQuery("DELETE FROM transactions").executeUpdate();
        em.createNativeQuery("DELETE FROM budget_category_limits").executeUpdate();
        em.createNativeQuery("DELETE FROM budgets").executeUpdate();
        em.createNativeQuery("DELETE FROM group_budget_category_limits").executeUpdate();
        em.createNativeQuery("DELETE FROM trips").executeUpdate();
        em.createNativeQuery("DELETE FROM group_budget_members").executeUpdate();
        em.createNativeQuery("DELETE FROM group_budgets").executeUpdate();
        em.createNativeQuery("DELETE FROM categories").executeUpdate();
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

    private <T> T inTx(Supplier<T> action) {
        if (em.getTransaction().isActive()) {
            return action.get();
        }
        em.getTransaction().begin();
        try {
            T result = action.get();
            em.getTransaction().commit();
            return result;
        } catch (RuntimeException e) {
            if (em.getTransaction().isActive()) {
                em.getTransaction().rollback();
            }
            throw e;
        }
    }

    private void inTx(Runnable action) {
        inTx(() -> {
            action.run();
            return null;
        });
    }

    // ── Helper Creators ──────────────────────────────────────────────────────────

    private UserEntity createTestUser(String username, String email) {
        return inTx(() -> userRepository.save(new UserEntity(username, email, "hashed_pw")));
    }

    private CategoryEntity createTestCategory(String name, Integer userId) {
        return inTx(() -> categoryRepository.save(new CategoryEntity(userId, name, true)));
    }

    private BudgetEntity createTestBudget(Integer userId, LocalDate month, Long totalLimit) {
        return inTx(() -> budgetRepository.save(new BudgetEntity(userId, month, totalLimit)));
    }

    private TransactionEntity createTestTx(Integer userId, Integer categoryId, Long amount, LocalDateTime date) {
        return inTx(() -> transactionRepository.save(
                new TransactionEntity(userId, categoryId, amount, date, "Test TX", "MANUAL", null)
        ));
    }

    // ── 1. Due jobs are processed; future-scheduled jobs are not ──────────────────
    @Test
    @DisplayName("01. Due jobs are claimed and processed; future-scheduled jobs are ignored")
    void test01_DueJobsProcessed_FutureJobsNotClaimed() {
        UserEntity user = createTestUser("User 01", "user01@test.vn");
        CategoryEntity cat = createTestCategory("Cat 01", null);
        LocalDate month = LocalDate.of(2026, 11, 1);
        createTestBudget(user.getId(), month, 1_000_000L);
        createTestTx(user.getId(), cat.getId(), 1_500_000L, LocalDateTime.of(2026, 11, 5, 10, 0));

        // Enqueue job via Slice 4B UPSERT
        inTx(() -> enqueueService.enqueue(user.getId(), month));

        // Set available_at to 1 hour in the future using DB-native INTERVAL
        inTx(() -> em.createNativeQuery(
                "UPDATE alert_evaluation_jobs SET available_at = (clock_timestamp() AT TIME ZONE 'UTC') + INTERVAL '1 hour' WHERE user_id = " + user.getId()
        ).executeUpdate());

        // Worker poll at current time: should NOT process the future job
        int processedCount = workerService.processNextBatch();
        assertEquals(0, processedCount, "Future scheduled job must not be claimed");

        AlertEvaluationJobEntity pendingJob = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), month).orElseThrow();
        assertEquals("PENDING", pendingJob.getStatus());
        assertEquals(0, pendingJob.getProcessedVersion());

        // Now set available_at in the past
        inTx(() -> em.createNativeQuery(
                "UPDATE alert_evaluation_jobs SET available_at = (clock_timestamp() AT TIME ZONE 'UTC') - INTERVAL '5 seconds' WHERE user_id = " + user.getId()
        ).executeUpdate());

        int dueProcessedCount = workerService.processNextBatch();
        assertEquals(1, dueProcessedCount, "Due job must be claimed and processed");

        AlertEvaluationJobEntity completedJob = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), month).orElseThrow();
        assertEquals("COMPLETED", completedJob.getStatus());
        assertEquals(1, completedJob.getProcessedVersion());
        assertNull(completedJob.getLockedUntil());
    }

    // ── 2. Concurrent workers cannot claim the same valid lease ───────────────────
    @Test
    @DisplayName("02. Concurrent workers cannot claim the same valid lease (FOR UPDATE SKIP LOCKED serialization)")
    void test02_ConcurrentWorkers_CannotClaimSameValidLease() throws Exception {
        int jobCount = 10;
        List<UserEntity> users = new ArrayList<>();
        LocalDate month = LocalDate.of(2026, 11, 1);

        for (int i = 0; i < jobCount; i++) {
            UserEntity u = createTestUser("User Concur " + i, "concur" + i + "@test.vn");
            users.add(u);
            final Integer uid = u.getId();
            inTx(() -> enqueueService.enqueue(uid, month));
        }

        int threadCount = 4;
        ExecutorService executor = Executors.newFixedThreadPool(threadCount);
        CountDownLatch startLatch = new CountDownLatch(1);
        CountDownLatch doneLatch = new CountDownLatch(threadCount);

        List<ClaimedJob> allClaimedJobs = Collections.synchronizedList(new ArrayList<>());
        List<Throwable> errors = Collections.synchronizedList(new ArrayList<>());

        for (int i = 0; i < threadCount; i++) {
            executor.submit(() -> {
                try {
                    startLatch.await();
                    EntityManager threadEm = emf.createEntityManager();
                    JpaRepositoryFactory rf = new JpaRepositoryFactory(threadEm);
                    AlertEvaluationJobRepository threadRepo = rf.getRepository(AlertEvaluationJobRepository.class);

                    TransactionRunner threadTxRunner = new TransactionRunner() {
                        @Override
                        public <T> T runInTransaction(Supplier<T> action) {
                            threadEm.getTransaction().begin();
                            try {
                                T res = action.get();
                                threadEm.getTransaction().commit();
                                return res;
                            } catch (RuntimeException ex) {
                                if (threadEm.getTransaction().isActive()) threadEm.getTransaction().rollback();
                                throw ex;
                            }
                        }
                    };

                    AlertJobLeaseService threadLeaseService = new AlertJobLeaseService(threadRepo, threadTxRunner);
                    List<ClaimedJob> claimed = threadLeaseService.claimPendingJobs(
                            10,
                            Duration.ofSeconds(30),
                            3
                    );
                    allClaimedJobs.addAll(claimed);
                    threadEm.close();
                } catch (Throwable t) {
                    errors.add(t);
                } finally {
                    doneLatch.countDown();
                }
            });
        }

        startLatch.countDown();
        boolean finished = doneLatch.await(10, TimeUnit.SECONDS);
        executor.shutdown();

        assertTrue(finished, "Concurrent claims should finish within timeout");
        assertTrue(errors.isEmpty(), "No thread errors expected: " + errors);
        assertEquals(jobCount, allClaimedJobs.size(), "Every job must be claimed exactly once across all workers");

        // Assert strictly distinct job IDs: no two workers claimed the same job!
        Set<Integer> claimedIds = new HashSet<>();
        for (ClaimedJob cj : allClaimedJobs) {
            assertTrue(claimedIds.add(cj.id()), "Duplicate claim detected on job ID " + cj.id());
        }
    }

    // ── 3. Active lease is respected even when Slice 4B UPSERT changes status=PENDING
    @Test
    @DisplayName("03. Active lease is respected even when Slice 4B UPSERT sets status=PENDING during enqueue")
    void test03_ActiveLeaseRespected_EvenWhenUpsertSetsPending() {
        UserEntity user = createTestUser("User 03", "user03@test.vn");
        LocalDate month = LocalDate.of(2026, 11, 1);
        inTx(() -> enqueueService.enqueue(user.getId(), month));

        // Worker 1 claims the job with a 30s lease
        List<ClaimedJob> claimed = leaseService.claimPendingJobs(1, Duration.ofSeconds(30), 3);
        assertEquals(1, claimed.size());
        ClaimedJob worker1Job = claimed.get(0);
        assertNotNull(worker1Job.lockedUntil());

        // Now a financial mutation occurs, calling upsertJob
        inTx(() -> enqueueService.enqueue(user.getId(), month));

        // Verify DB state: status was changed to PENDING by upsertJob, but locked_until remains active in future!
        AlertEvaluationJobEntity jobAfterUpsert = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), month).orElseThrow();
        assertEquals("PENDING", jobAfterUpsert.getStatus(), "Upsert sets status=PENDING");
        assertEquals(2, jobAfterUpsert.getRequestedVersion(), "Requested version bumped to 2");
        assertNotNull(jobAfterUpsert.getLockedUntil());

        // Worker 2 attempts to claim: MUST NOT claim because lease is still active!
        List<ClaimedJob> worker2Claimed = leaseService.claimPendingJobs(1, Duration.ofSeconds(30), 3);
        assertTrue(worker2Claimed.isEmpty(), "Worker 2 cannot claim a job with an active valid lease");
    }

    // ── 4. Expired claims can recover safely ──────────────────────────────────────
    @Test
    @DisplayName("04. Expired claims can recover safely and be reclaimed by another worker")
    void test04_ExpiredClaim_ReclaimedAndCompletedByAnotherWorker() {
        UserEntity user = createTestUser("User 04", "user04@test.vn");
        CategoryEntity cat = createTestCategory("Cat 04", null);
        LocalDate month = LocalDate.of(2026, 11, 1);
        createTestBudget(user.getId(), month, 2_000_000L);
        createTestTx(user.getId(), cat.getId(), 500_000L, LocalDateTime.of(2026, 11, 2, 10, 0));

        inTx(() -> enqueueService.enqueue(user.getId(), month));

        // Simulate a crashed worker whose lease expired 10 minutes ago via DB interval
        inTx(() -> em.createNativeQuery(
                "UPDATE alert_evaluation_jobs SET status = 'PROCESSING', locked_until = (clock_timestamp() AT TIME ZONE 'UTC') - INTERVAL '10 minutes', attempt_count = 1 WHERE user_id = " + user.getId()
        ).executeUpdate());

        // Worker polls: should reclaim the expired job and evaluate it cleanly
        int processed = workerService.processNextBatch();
        assertEquals(1, processed, "Expired job must be recovered and processed");

        AlertEvaluationJobEntity recoveredJob = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), month).orElseThrow();
        assertEquals("COMPLETED", recoveredJob.getStatus());
        assertEquals(1, recoveredJob.getProcessedVersion());
        assertNull(recoveredJob.getLockedUntil());
        assertEquals(0, recoveredJob.getAttemptCount(), "Attempt count reset on successful completion");
    }

    // ── 5. Successful evaluation advances processed_version without falsely acknowledging newer work
    @Test
    @DisplayName("05. Version-aware completion: acknowledges only evaluated version and keeps job PENDING if newer version arrived")
    void test05_SuccessfulEvaluation_VersionAwareCompletion() {
        UserEntity user = createTestUser("User 05", "user05@test.vn");
        LocalDate month = LocalDate.of(2026, 11, 1);
        inTx(() -> enqueueService.enqueue(user.getId(), month));

        // Worker claims version 1
        List<ClaimedJob> claimed = leaseService.claimPendingJobs(1, Duration.ofSeconds(30), 3);
        assertEquals(1, claimed.size());
        ClaimedJob claimedV1 = claimed.get(0);
        assertEquals(1, claimedV1.requestedVersion());

        // While worker evaluates version 1, a new mutation requests version 2
        inTx(() -> enqueueService.enqueue(user.getId(), month));

        AlertEvaluationJobEntity jobDuringWork = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), month).orElseThrow();
        assertEquals(2, jobDuringWork.getRequestedVersion());

        // Worker completes evaluation of version 1
        boolean acknowledged = leaseService.acknowledgeSuccess(claimedV1.id(), claimedV1.requestedVersion(), claimedV1.lockedUntil());
        assertTrue(acknowledged, "Worker 1 acknowledged version 1");

        // Assert: processed_version is 1 (NOT 2!), status is PENDING, available_at is set for immediate pickup!
        AlertEvaluationJobEntity jobAfterV1 = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), month).orElseThrow();
        assertEquals(1, jobAfterV1.getProcessedVersion(), "processed_version must advance to 1, not falsely acknowledge 2");
        assertEquals(2, jobAfterV1.getRequestedVersion());
        assertEquals("PENDING", jobAfterV1.getStatus(), "Job must remain PENDING because requested_version > processed_version");
        assertNull(jobAfterV1.getLockedUntil());
        assertNotNull(jobAfterV1.getAvailableAt());

        // Next worker poll processes version 2
        int nextProcessed = workerService.processNextBatch();
        assertEquals(1, nextProcessed, "Version 2 must be picked up and processed");

        AlertEvaluationJobEntity jobAfterV2 = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), month).orElseThrow();
        assertEquals("COMPLETED", jobAfterV2.getStatus());
        assertEquals(2, jobAfterV2.getProcessedVersion());
        assertEquals(2, jobAfterV2.getRequestedVersion());
    }

    // ── 6. Re-enqueue during active processing does not lose the new request ──────
    @Test
    @DisplayName("06. Re-enqueue during active processing evaluates both requests and detects OVERRUN on v2")
    void test06_ReenqueueDuringActiveProcessing_DoesNotLoseRequest() {
        UserEntity user = createTestUser("User 06", "user06@test.vn");
        CategoryEntity cat = createTestCategory("Cat 06", null);
        LocalDate month = LocalDate.of(2026, 11, 1);
        createTestBudget(user.getId(), month, 1_000_000L);

        // Transaction 1: 600,000 VND (within budget)
        inTx(() -> {
            transactionRepository.save(new TransactionEntity(user.getId(), cat.getId(), 600_000L,
                    LocalDateTime.of(2026, 11, 2, 10, 0), "Tx 1", "MANUAL", null));
            enqueueService.enqueue(user.getId(), month);
        });

        // Worker claims v1
        List<ClaimedJob> claimed = leaseService.claimPendingJobs(1, Duration.ofSeconds(30), 3);
        assertEquals(1, claimed.size());
        ClaimedJob jobV1 = claimed.get(0);

        // Worker evaluates v1 against current transactions (only Tx 1 = 600k <= 1M -> no breach)
        inTx(() -> evaluationService.evaluateUserMonth(jobV1.userId(), jobV1.budgetMonth()));

        // While worker has evaluated v1 but not yet acknowledged, Mutation 2 arrives: 700,000 VND (total 1,300,000 -> breach!)
        inTx(() -> {
            transactionRepository.save(new TransactionEntity(user.getId(), cat.getId(), 700_000L,
                    LocalDateTime.of(2026, 11, 3, 10, 0), "Tx 2", "MANUAL", null));
            enqueueService.enqueue(user.getId(), month);
        });

        // Worker acknowledges v1
        boolean ackV1 = leaseService.acknowledgeSuccess(jobV1.id(), jobV1.requestedVersion(), jobV1.lockedUntil());
        assertTrue(ackV1);

        // After v1 acknowledge: no breach notification yet because v1 evaluation evaluated Tx 1
        List<NotificationEntity> notificationsAfterV1 = notificationRepository.findByUserIdOrderByCreatedAtDesc(user.getId());
        assertTrue(notificationsAfterV1.isEmpty(), "No notification after v1 evaluation");

        // Job status after v1 acknowledge: PENDING with processed_version = 1, requested_version = 2
        AlertEvaluationJobEntity jobState = alertEvaluationJobRepository.findById(jobV1.id()).orElseThrow();
        assertEquals("PENDING", jobState.getStatus());
        assertEquals(1, jobState.getProcessedVersion());
        assertEquals(2, jobState.getRequestedVersion());

        // Worker processes v2
        int v2Processed = workerService.processNextBatch();
        assertEquals(1, v2Processed);

        // After v2: total is 1.3M > 1M -> OVERRUN alert and PENDING notification persisted!
        List<BudgetAlertStateEntity> states = budgetAlertStateRepository.findByBudgetId(
                budgetRepository.findByUserIdAndMonth(user.getId(), month).orElseThrow().getId()
        );
        assertEquals(1, states.size());
        assertTrue(states.get(0).getIsBreached());
        assertEquals("OVERRUN", states.get(0).getAlertType());
        assertEquals(1, states.get(0).getBreachEpisode());

        List<NotificationEntity> notifications = notificationRepository.findByUserIdOrderByCreatedAtDesc(user.getId());
        assertEquals(1, notifications.size());
        assertEquals("PENDING", notifications.get(0).getStatus());
        assertEquals(1, notifications.get(0).getBreachEpisode());

        AlertEvaluationJobEntity jobFinal = alertEvaluationJobRepository.findById(jobV1.id()).orElseThrow();
        assertEquals("COMPLETED", jobFinal.getStatus());
        assertEquals(2, jobFinal.getProcessedVersion());
        assertEquals(2, jobFinal.getRequestedVersion());
    }

    // ── 7. Retry/backoff is bounded, with an explicit terminal-failure policy ──────
    @Test
    @DisplayName("07. Retry/backoff is bounded with exponential backoff and explicit terminal FAILED transition")
    void test07_RetryBackoff_BoundedWithTerminalFailure() {
        UserEntity user = createTestUser("User 07", "user07@test.vn");
        LocalDate month = LocalDate.of(2026, 11, 1);
        inTx(() -> enqueueService.enqueue(user.getId(), month));

        // Attempt 1 fails
        List<ClaimedJob> claim1 = leaseService.claimPendingJobs(1, Duration.ofSeconds(30), 3);
        assertEquals(1, claim1.size());
        assertEquals(1, claim1.get(0).attemptCount());

        long backoff1 = workerService.computeBackoffSeconds(1);
        assertEquals(2, backoff1);
        boolean rec1 = leaseService.recordFailure(claim1.get(0).id(), 1, 1, 3, backoff1, "DB timeout 1", claim1.get(0).lockedUntil());
        assertTrue(rec1);

        AlertEvaluationJobEntity jobAfterAttempt1 = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), month).orElseThrow();
        assertEquals("PENDING", jobAfterAttempt1.getStatus());
        assertEquals(1, jobAfterAttempt1.getAttemptCount());
        assertNotNull(jobAfterAttempt1.getAvailableAt());
        assertEquals("DB timeout 1", jobAfterAttempt1.getLastError());

        // Fast-forward available_at to now for attempt 2
        inTx(() -> em.createNativeQuery(
                "UPDATE alert_evaluation_jobs SET available_at = (clock_timestamp() AT TIME ZONE 'UTC') - INTERVAL '1 second' WHERE user_id = " + user.getId()
        ).executeUpdate());

        // Attempt 2 fails
        List<ClaimedJob> claim2 = leaseService.claimPendingJobs(1, Duration.ofSeconds(30), 3);
        assertEquals(1, claim2.size());
        assertEquals(2, claim2.get(0).attemptCount());

        long backoff2 = workerService.computeBackoffSeconds(2);
        assertEquals(4, backoff2);
        boolean rec2 = leaseService.recordFailure(claim2.get(0).id(), 1, 2, 3, backoff2, "DB timeout 2", claim2.get(0).lockedUntil());
        assertTrue(rec2);

        AlertEvaluationJobEntity jobAfterAttempt2 = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), month).orElseThrow();
        assertEquals("PENDING", jobAfterAttempt2.getStatus());
        assertEquals(2, jobAfterAttempt2.getAttemptCount());

        // Fast-forward available_at to now for attempt 3
        inTx(() -> em.createNativeQuery(
                "UPDATE alert_evaluation_jobs SET available_at = (clock_timestamp() AT TIME ZONE 'UTC') - INTERVAL '1 second' WHERE user_id = " + user.getId()
        ).executeUpdate());

        // Attempt 3 fails (reaches maxAttempts = 3)
        List<ClaimedJob> claim3 = leaseService.claimPendingJobs(1, Duration.ofSeconds(30), 3);
        assertEquals(1, claim3.size());
        assertEquals(3, claim3.get(0).attemptCount());

        long backoff3 = workerService.computeBackoffSeconds(3);
        boolean rec3 = leaseService.recordFailure(claim3.get(0).id(), 1, 3, 3, backoff3, "DB timeout 3", claim3.get(0).lockedUntil());
        assertTrue(rec3);

        // Assert terminal failure: status FAILED, available_at NULL, last_error populated
        AlertEvaluationJobEntity failedJob = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), month).orElseThrow();
        assertEquals("FAILED", failedJob.getStatus());
        assertEquals(3, failedJob.getAttemptCount());
        assertNull(failedJob.getAvailableAt(), "Terminal failure must clear available_at");
        assertNull(failedJob.getLockedUntil());
        assertEquals("DB timeout 3", failedJob.getLastError());

        // Future worker polls MUST ignore this FAILED job
        List<ClaimedJob> ignoredClaim = leaseService.claimPendingJobs(1, Duration.ofSeconds(30), 3);
        assertTrue(ignoredClaim.isEmpty(), "Worker must not claim exhausted FAILED job");
    }

    // ── 8. A new financial mutation can reactivate an exhausted job ───────────────
    @Test
    @DisplayName("08. A new financial mutation reactivates an exhausted FAILED job and resets attempt budget")
    void test08_ReactivationOfExhaustedFailedJob() {
        UserEntity user = createTestUser("User 08", "user08@test.vn");
        CategoryEntity cat = createTestCategory("Cat 08", null);
        LocalDate month = LocalDate.of(2026, 11, 1);
        createTestBudget(user.getId(), month, 2_000_000L);
        createTestTx(user.getId(), cat.getId(), 500_000L, LocalDateTime.of(2026, 11, 4, 10, 0));

        // Create exhausted FAILED job directly
        inTx(() -> {
            enqueueService.enqueue(user.getId(), month);
            AlertEvaluationJobEntity job = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), month).orElseThrow();
            job.setStatus("FAILED");
            job.setAttemptCount(3);
            job.setAvailableAt(null);
            job.setLastError("Old failure");
            alertEvaluationJobRepository.save(job);
        });

        AlertEvaluationJobEntity failedJob = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), month).orElseThrow();
        assertEquals("FAILED", failedJob.getStatus());

        // User records a new financial mutation
        inTx(() -> enqueueService.enqueue(user.getId(), month));

        // In DB: status is PENDING, requested_version is 2, available_at is set to now!
        AlertEvaluationJobEntity reactivatedInDb = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), month).orElseThrow();
        assertEquals("PENDING", reactivatedInDb.getStatus());
        assertEquals(2, reactivatedInDb.getRequestedVersion());
        assertNotNull(reactivatedInDb.getAvailableAt());

        // Worker claims the reactivated job: attempt_count should reset to 1
        List<ClaimedJob> claimed = leaseService.claimPendingJobs(1, Duration.ofSeconds(30), 3);
        assertEquals(1, claimed.size());
        assertEquals(1, claimed.get(0).attemptCount(), "Reactivated job must reset attempt budget for new version");

        // Worker processes to completion
        boolean processed = workerService.processSingleJob(claimed.get(0));
        assertTrue(processed);

        AlertEvaluationJobEntity completedJob = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), month).orElseThrow();
        assertEquals("COMPLETED", completedJob.getStatus());
        assertEquals(2, completedJob.getProcessedVersion());
        assertEquals(0, completedJob.getAttemptCount());
    }

    // ── 9. Stale workers cannot finalize claims they no longer own (superseded claim)
    @Test
    @DisplayName("09. Stale worker cannot finalize a claim that was superseded by another worker's lease")
    void test09_StaleWorker_CannotFinalizeSupersededClaim() {
        UserEntity user = createTestUser("User 09", "user09@test.vn");
        LocalDate month = LocalDate.of(2026, 11, 1);
        inTx(() -> enqueueService.enqueue(user.getId(), month));

        // Worker 1 claims job
        List<ClaimedJob> claimed1 = leaseService.claimPendingJobs(1, Duration.ofSeconds(30), 3);
        assertEquals(1, claimed1.size());
        ClaimedJob worker1Job = claimed1.get(0);
        LocalDateTime t1Lease = worker1Job.lockedUntil();

        // Worker 2 supersedes the lease via claimJob
        inTx(() -> alertEvaluationJobRepository.claimJob(worker1Job.id(), 60, 3));

        AlertEvaluationJobEntity jobAfterWorker2Claim = alertEvaluationJobRepository.findById(worker1Job.id()).orElseThrow();
        LocalDateTime t2Lease = jobAfterWorker2Claim.getLockedUntil();
        assertNotEquals(t1Lease, t2Lease, "Worker 2 lease timestamp must differ from Worker 1");

        // Worker 1 wakes up and attempts to acknowledge success with its old t1Lease
        boolean worker1Ack = leaseService.acknowledgeSuccess(
                worker1Job.id(),
                1,
                t1Lease
        );
        assertFalse(worker1Ack, "Stale worker 1 must be rejected from finalizing superseded claim");

        // Assert Worker 2's state is completely uncorrupted
        AlertEvaluationJobEntity jobAfterWorker1 = alertEvaluationJobRepository.findById(worker1Job.id()).orElseThrow();
        assertEquals("PROCESSING", jobAfterWorker1.getStatus());
        assertEquals(
                t2Lease.truncatedTo(ChronoUnit.MICROS),
                jobAfterWorker1.getLockedUntil().truncatedTo(ChronoUnit.MICROS)
        );

        // Worker 2 acknowledges with its valid t2Lease: must succeed
        boolean worker2Ack = leaseService.acknowledgeSuccess(
                worker1Job.id(),
                1,
                t2Lease
        );
        assertTrue(worker2Ack, "Worker 2 holding valid lease must succeed in acknowledging");

        AlertEvaluationJobEntity jobAfterWorker2 = alertEvaluationJobRepository.findById(worker1Job.id()).orElseThrow();
        assertEquals("COMPLETED", jobAfterWorker2.getStatus());
        assertEquals(1, jobAfterWorker2.getProcessedVersion());
    }

    // ── 10. Stale worker cannot finalize claim with expired lease ──────────────────
    @Test
    @DisplayName("10. Stale worker with expired lease cannot finalize even if no other worker has claimed yet")
    void test10_StaleWorker_CannotFinalizeExpiredLease() {
        UserEntity user = createTestUser("User 10", "user10@test.vn");
        LocalDate month = LocalDate.of(2026, 11, 1);
        inTx(() -> enqueueService.enqueue(user.getId(), month));

        // Claimed job whose lease expired 5 minutes ago in UTC
        inTx(() -> {
            em.createNativeQuery(
                    "UPDATE alert_evaluation_jobs SET status = 'PROCESSING', locked_until = (clock_timestamp() AT TIME ZONE 'UTC') - INTERVAL '5 minutes', attempt_count = 1 WHERE user_id = " + user.getId()
            ).executeUpdate();
            em.clear();
        });

        AlertEvaluationJobEntity job = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), month).orElseThrow();
        assertEquals("PROCESSING", job.getStatus());
        LocalDateTime expiredLease = job.getLockedUntil();

        // Expired worker tries to finalize: rejected by database clock check (locked_until >= clock_timestamp())
        boolean ack = leaseService.acknowledgeSuccess(job.getId(), 1, expiredLease);
        assertFalse(ack, "Expired lease cannot finalize");

        em.clear();
        AlertEvaluationJobEntity jobStillProcessing = alertEvaluationJobRepository.findById(job.getId()).orElseThrow();
        assertEquals("PROCESSING", jobStillProcessing.getStatus());
        assertEquals(0, jobStillProcessing.getProcessedVersion());
    }

    // ── 11. Repeated evaluation does not duplicate notifications ──────────────────
    @Test
    @DisplayName("11. Repeated evaluation does not duplicate notifications for an existing breach episode")
    void test11_RepeatedEvaluation_NoDuplicateNotifications() {
        UserEntity user = createTestUser("User 11", "user11@test.vn");
        CategoryEntity cat = createTestCategory("Cat 11", null);
        LocalDate month = LocalDate.of(2026, 11, 1);
        createTestBudget(user.getId(), month, 1_000_000L);
        createTestTx(user.getId(), cat.getId(), 1_500_000L, LocalDateTime.of(2026, 11, 5, 12, 0));

        inTx(() -> enqueueService.enqueue(user.getId(), month));

        // First evaluation: creates episode 1 and 1 PENDING notification
        int processed1 = workerService.processNextBatch();
        assertEquals(1, processed1);

        List<NotificationEntity> notifs1 = notificationRepository.findByUserIdOrderByCreatedAtDesc(user.getId());
        assertEquals(1, notifs1.size());
        assertEquals(1, notifs1.get(0).getBreachEpisode());

        // Another mutation in the same month while still breached
        createTestTx(user.getId(), cat.getId(), 200_000L, LocalDateTime.of(2026, 11, 6, 12, 0));
        inTx(() -> enqueueService.enqueue(user.getId(), month));

        int processed2 = workerService.processNextBatch();
        assertEquals(1, processed2);

        // Assert: Still exactly 1 notification! No duplicate notification created!
        List<NotificationEntity> notifs2 = notificationRepository.findByUserIdOrderByCreatedAtDesc(user.getId());
        assertEquals(1, notifs2.size(), "Uniqueness constraint and state machine prevent duplicate notifications");
    }

    // ── 12. Worker errors do not corrupt financial data or partially commit ───────
    @Test
    @DisplayName("12. Worker evaluation errors roll back alert state and leave financial transactions untouched")
    void test12_WorkerError_RollsBackAlertState_PreservesFinancialData() {
        UserEntity user = createTestUser("User 12", "user12@test.vn");
        CategoryEntity cat = createTestCategory("Cat 12", null);
        LocalDate month = LocalDate.of(2026, 11, 1);
        BudgetEntity budget = createTestBudget(user.getId(), month, 2_000_000L);
        TransactionEntity tx = createTestTx(user.getId(), cat.getId(), 2_500_000L, LocalDateTime.of(2026, 11, 5, 10, 0));

        inTx(() -> enqueueService.enqueue(user.getId(), month));

        // Create worker with an evaluator that throws an exception during evaluation
        AlertEvaluationService failingEvaluator = new AlertEvaluationService(
                budgetRepository,
                budgetCategoryLimitRepository,
                transactionRepository,
                budgetAlertStateRepository,
                notificationRepository,
                (scopeType, scopeKey, budgetId, categoryId, observedSpent, limitAmount, bMonth, evalTime) -> {
                    throw new RuntimeException("Simulated unexpected evaluator crash!");
                }
        );

        TransactionRunner txRunner = new TransactionRunner() {
            @Override
            public <T> T runInTransaction(Supplier<T> action) {
                return inTx(action);
            }
        };

        AlertEvaluationWorkerService failingWorker = new AlertEvaluationWorkerService(
                leaseService,
                failingEvaluator,
                workerProperties,
                txRunner
        );

        int processed = failingWorker.processNextBatch();
        assertEquals(0, processed, "Failing evaluation cannot acknowledge success");

        // Financial data check: budget and transaction remain untouched
        BudgetEntity persistedBudget = budgetRepository.findById(budget.getId()).orElseThrow();
        assertEquals(2_000_000L, persistedBudget.getTotalLimit());

        TransactionEntity persistedTx = transactionRepository.findById(tx.getId()).orElseThrow();
        assertEquals(2_500_000L, persistedTx.getAmount());

        // Alert & notification rollback check: no partial alert state or notification committed
        List<BudgetAlertStateEntity> states = budgetAlertStateRepository.findByBudgetId(budget.getId());
        assertTrue(states.isEmpty(), "Alert state must be rolled back on failure");

        List<NotificationEntity> notifs = notificationRepository.findByUserIdOrderByCreatedAtDesc(user.getId());
        assertTrue(notifs.isEmpty(), "Notifications must be rolled back on failure");

        // Job record check: recorded failure with attempt 1
        AlertEvaluationJobEntity job = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), month).orElseThrow();
        assertEquals("PENDING", job.getStatus());
        assertEquals(1, job.getAttemptCount());
        assertTrue(job.getLastError().contains("Simulated unexpected evaluator crash!"));
    }

    // ── 13. Real end-to-end pipeline: mutation -> durable job -> worker -> notification
    @Test
    @DisplayName("13. Real financial mutation through TransactionService triggers worker into OVERRUN alert and PENDING notification")
    void test13_RealFinancialMutation_FlowsThroughWorker_ToOverrunAndPendingNotification() {
        UserEntity user = createTestUser("User 13", "user13@test.vn");
        CategoryEntity cat = createTestCategory("Dining 13", null);
        LocalDate month = LocalDate.of(2026, 11, 1);
        BudgetEntity budget = createTestBudget(user.getId(), month, 1_000_000L);

        // 1. Financial Mutation via TransactionService in an active transaction
        TransactionEntity tx = inTx(() -> transactionService.createTransaction(
                new TransactionEntity(
                        user.getId(),
                        cat.getId(),
                        1_800_000L,
                        LocalDateTime.of(2026, 11, 7, 19, 30),
                        "Team dinner",
                        "MANUAL",
                        null
                )
        ));
        assertNotNull(tx.getId());

        // Verify durable job was enqueued in the same transaction
        AlertEvaluationJobEntity job = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), month).orElseThrow();
        assertEquals("PENDING", job.getStatus());
        assertEquals(1, job.getRequestedVersion());
        assertEquals(0, job.getProcessedVersion());

        // 2. Background Worker executes batch
        int processed = workerService.processNextBatch();
        assertEquals(1, processed);

        // 3. Verify Job completed
        AlertEvaluationJobEntity completedJob = alertEvaluationJobRepository.findById(job.getId()).orElseThrow();
        assertEquals("COMPLETED", completedJob.getStatus());
        assertEquals(1, completedJob.getProcessedVersion());
        assertNull(completedJob.getLockedUntil());

        // 4. Verify OVERRUN alert state persisted
        List<BudgetAlertStateEntity> states = budgetAlertStateRepository.findByBudgetId(budget.getId());
        assertEquals(1, states.size());
        BudgetAlertStateEntity alertState = states.get(0);
        assertTrue(alertState.getIsBreached());
        assertEquals("OVERRUN", alertState.getAlertType());
        assertEquals(1, alertState.getBreachEpisode());
        assertNotNull(alertState.getBreachedSince());

        // 5. Verify PENDING notification persisted
        List<NotificationEntity> notifications = notificationRepository.findByUserIdOrderByCreatedAtDesc(user.getId());
        assertEquals(1, notifications.size());
        NotificationEntity notification = notifications.get(0);
        assertEquals("PENDING", notification.getStatus());
        assertEquals(1, notification.getBreachEpisode());
        assertEquals(alertState.getId(), notification.getAlertStateId());
        assertEquals(1_800_000L, notification.getObservedAmount());
        assertEquals(1_000_000L, notification.getThresholdAmount());
        assertNull(notification.getForecastAmount(), "Actual OVERRUN alert must have forecast_amount = null");
    }

    // ── 14. Crash/poison-pill jobs exceeding max attempts safely transition to FAILED
    @Test
    @DisplayName("14. Expired crashed jobs exceeding max attempts safely transition to FAILED without looping")
    void test14_CrashExhaustedJob_TransitionsToFailed() {
        UserEntity user = createTestUser("User 14", "user14@test.vn");
        LocalDate month = LocalDate.of(2026, 11, 1);

        // Simulate a job that crashed 3 times, left in PROCESSING with expired lease
        inTx(() -> {
            enqueueService.enqueue(user.getId(), month);
            em.createNativeQuery(
                    "UPDATE alert_evaluation_jobs SET status = 'PROCESSING', attempt_count = 3, locked_until = (clock_timestamp() AT TIME ZONE 'UTC') - INTERVAL '5 minutes' WHERE user_id = " + user.getId()
            ).executeUpdate();
            em.clear();
        });

        // Lease claim runs: detects expired candidate with attemptCount >= maxAttempts
        List<ClaimedJob> claimed = leaseService.claimPendingJobs(1, Duration.ofSeconds(30), 3);
        assertTrue(claimed.isEmpty(), "Crashed job exceeding max attempts must not be claimed");

        em.clear();
        AlertEvaluationJobEntity terminalFailedJob = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), month).orElseThrow();
        assertEquals("FAILED", terminalFailedJob.getStatus());
        assertNull(terminalFailedJob.getLockedUntil());
        assertTrue(terminalFailedJob.getLastError().contains("Terminal failure: exceeded maximum attempts"));
    }

    // ── 15. Evaluator losing its lease rolls back and does not commit stale side effects ───
    @Test
    @DisplayName("15. Evaluator that loses its lease rolls back evaluation and does not commit stale alert states or notifications")
    void test15_LostLeaseWorker_EvaluationRollsBackWithoutCommittingSideEffects() {
        UserEntity user = createTestUser("User 15", "user15@test.vn");
        LocalDate month = LocalDate.of(2026, 11, 1);
        BudgetEntity budget = createTestBudget(user.getId(), month, 1_000_000L);
        CategoryEntity category = createTestCategory("Cat 15", user.getId());

        // Add transaction that exceeds budget limit
        createTestTx(user.getId(), category.getId(), 1_500_000L, LocalDateTime.of(2026, 11, 5, 10, 0));
        inTx(() -> enqueueService.enqueue(user.getId(), month));

        // Worker 1 claims job
        List<ClaimedJob> claimed = leaseService.claimPendingJobs(1, Duration.ofSeconds(30), 3);
        assertEquals(1, claimed.size());
        ClaimedJob worker1Job = claimed.get(0);

        // Worker 2 supersedes the lease (Worker 1 loses its lease)
        inTx(() -> {
            alertEvaluationJobRepository.claimJob(worker1Job.id(), 60, 3);
            em.clear();
        });

        // Worker 1 attempts to process the job after losing lease
        boolean success = workerService.processSingleJob(worker1Job);
        assertFalse(success, "Worker that lost lease must fail processSingleJob");

        // Fencing check rolled back evaluation: NO budget_alert_states or notifications exist!
        em.clear();
        List<BudgetAlertStateEntity> states = budgetAlertStateRepository.findByBudgetId(budget.getId());
        assertTrue(states.isEmpty(), "Fenced worker must NOT have committed alert states");

        List<NotificationEntity> notifs = notificationRepository.findByUserIdOrderByCreatedAtDesc(user.getId());
        assertTrue(notifs.isEmpty(), "Fenced worker must NOT have committed notifications");

        // Worker B holding the valid lease now processes the job
        AlertEvaluationJobEntity workerBJobEntity = alertEvaluationJobRepository.findById(worker1Job.id()).orElseThrow();
        ClaimedJob workerBJob = new ClaimedJob(
                workerBJobEntity.getId(),
                workerBJobEntity.getUserId(),
                workerBJobEntity.getBudgetMonth(),
                workerBJobEntity.getRequestedVersion(),
                workerBJobEntity.getAttemptCount(),
                workerBJobEntity.getLockedUntil()
        );

        boolean workerBSuccess = workerService.processSingleJob(workerBJob);
        assertTrue(workerBSuccess, "Replacement worker B with valid lease must succeed");

        // Verify Worker B committed exactly 1 alert state and 1 notification (no duplicates)
        em.clear();
        List<BudgetAlertStateEntity> finalStates = budgetAlertStateRepository.findByBudgetId(budget.getId());
        assertEquals(1, finalStates.size(), "Worker B must commit exactly 1 alert state");
        assertTrue(finalStates.get(0).getIsBreached());
        assertEquals(1, finalStates.get(0).getBreachEpisode());

        List<NotificationEntity> finalNotifs = notificationRepository.findByUserIdOrderByCreatedAtDesc(user.getId());
        assertEquals(1, finalNotifs.size(), "Worker B must commit exactly 1 notification without phantoms");
        assertEquals("PENDING", finalNotifs.get(0).getStatus());

        AlertEvaluationJobEntity finalJob = alertEvaluationJobRepository.findById(worker1Job.id()).orElseThrow();
        assertEquals("COMPLETED", finalJob.getStatus());
        assertEquals(1, finalJob.getProcessedVersion());
        assertNull(finalJob.getLockedUntil());
        assertEquals(0, finalJob.getAttemptCount());
    }
}
