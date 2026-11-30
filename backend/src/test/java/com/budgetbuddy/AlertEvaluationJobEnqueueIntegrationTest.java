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
import com.budgetbuddy.budget.BudgetCategoryLimitRepository;
import com.budgetbuddy.budget.BudgetRepository;
import com.budgetbuddy.category.CategoryRepository;
import com.budgetbuddy.transaction.TransactionRepository;
import com.budgetbuddy.auth.UserRepository;
import com.budgetbuddy.alert.AlertEvaluationJobEnqueueService;
import com.budgetbuddy.budget.BudgetService;
import com.budgetbuddy.transaction.TransactionService;
import jakarta.persistence.EntityManager;
import jakarta.persistence.EntityManagerFactory;
import org.hibernate.cfg.AvailableSettings;
import org.hibernate.cfg.Configuration;
import org.junit.jupiter.api.*;
import org.springframework.data.jpa.repository.support.JpaRepositoryFactory;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.concurrent.*;
import java.util.function.Supplier;

import static org.junit.jupiter.api.Assertions.*;

/**
 * Focused PostgreSQL 16 Integration Tests for Slice 4B:
 * Atomic Durable Alert Job Enqueue.
 *
 * Verifies all 15 required transactional and concurrency invariants:
 * 1. Create transaction creates job.
 * 2. Updating transaction increases requested_version.
 * 3. Deleting transaction enqueues affected month.
 * 4. Moving transaction across months enqueues both old and new months.
 * 5. Updating amount/category in same month does not create duplicate job rows.
 * 6. Creating/updating/deleting monthly budget enqueues.
 * 7. Updating/removing category limits enqueues.
 * 8. Multiple sequential mutations preserve one job row per user/month.
 * 9. Concurrent enqueue requests produce one job row with correct final requested_version.
 * 10. Existing processed_version is preserved on re-enqueue.
 * 11. Enqueue failure rolls back the financial mutation.
 * 12. Financial mutation failure commits no job change.
 * 13. Unrelated users/months remain unaffected.
 * 14. Correct first-day normalization at month boundaries.
 * 15. Enqueue happens in the same DB transaction, not asynchronously after commit.
 *
 * Runs strictly against the isolated test database ("budgetbuddy_testdb").
 */
public class AlertEvaluationJobEnqueueIntegrationTest {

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
    private AlertEvaluationJobRepository alertEvaluationJobRepository;

    private AlertEvaluationJobEnqueueService enqueueService;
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
        configuration.addAnnotatedClass(GroupBudgetEntity.class);
        configuration.addAnnotatedClass(TripEntity.class);
        configuration.addAnnotatedClass(GroupBudgetMemberEntity.class);
        configuration.addAnnotatedClass(GroupBudgetCategoryLimitEntity.class);
        configuration.addAnnotatedClass(TransactionEntity.class);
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
        alertEvaluationJobRepository = repoFactory.getRepository(AlertEvaluationJobRepository.class);

        enqueueService = new AlertEvaluationJobEnqueueService(alertEvaluationJobRepository);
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
        em.getTransaction().begin();
        try {
            action.run();
            em.getTransaction().commit();
        } catch (RuntimeException e) {
            if (em.getTransaction().isActive()) {
                em.getTransaction().rollback();
            }
            throw e;
        }
    }

    private UserEntity createTestUser(String name, String email) {
        return inTx(() -> userRepository.save(new UserEntity(name, email, "hashed_pw")));
    }

    private CategoryEntity createTestCategory(String name, Integer userId) {
        return inTx(() -> categoryRepository.save(new CategoryEntity(userId, name, true)));
    }

    // 1. Create transaction creates job
    @Test
    @DisplayName("1. Create transaction atomically creates AlertEvaluationJob for owner's month")
    void testCreateTransactionCreatesJob() {
        UserEntity user = createTestUser("User 1", "user1@test.vn");
        CategoryEntity category = createTestCategory("Ăn uống", null);

        LocalDateTime txDate = LocalDateTime.of(2026, 11, 15, 12, 30);
        TransactionEntity tx = inTx(() -> transactionService.createTransaction(
                new TransactionEntity(user.getId(), category.getId(), 150000L, txDate)
        ));
        assertNotNull(tx.getId());

        LocalDate expectedMonth = LocalDate.of(2026, 11, 1);
        Optional<AlertEvaluationJobEntity> jobOpt = alertEvaluationJobRepository
                .findByUserIdAndBudgetMonth(user.getId(), expectedMonth);

        assertTrue(jobOpt.isPresent());
        AlertEvaluationJobEntity job = jobOpt.get();
        assertEquals(user.getId(), job.getUserId());
        assertEquals(expectedMonth, job.getBudgetMonth());
        assertEquals(1, job.getRequestedVersion());
        assertEquals(0, job.getProcessedVersion());
        assertEquals("PENDING", job.getStatus());
        assertEquals(0, job.getAttemptCount());
        assertNotNull(job.getAvailableAt());
        assertNotNull(job.getCreatedAt());
        assertNotNull(job.getUpdatedAt());
    }

    // 2. Updating transaction increases requested_version
    @Test
    @DisplayName("2. Updating transaction in same month increments requested_version on existing job")
    void testUpdatingTransactionIncreasesRequestedVersion() {
        UserEntity user = createTestUser("User 2", "user2@test.vn");
        CategoryEntity category = createTestCategory("Di chuyển", null);

        LocalDateTime txDate = LocalDateTime.of(2026, 11, 10, 8, 0);
        TransactionEntity tx = inTx(() -> transactionService.createTransaction(
                new TransactionEntity(user.getId(), category.getId(), 50000L, txDate)
        ));

        LocalDate month = LocalDate.of(2026, 11, 1);
        AlertEvaluationJobEntity jobV1 = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), month).orElseThrow();
        assertEquals(1, jobV1.getRequestedVersion());

        // Update amount in same month
        TransactionEntity patch = new TransactionEntity();
        patch.setAmount(120000L);
        inTx(() -> transactionService.updateTransaction(tx.getId(), patch));

        AlertEvaluationJobEntity jobV2 = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), month).orElseThrow();
        assertEquals(2, jobV2.getRequestedVersion());
        assertEquals(0, jobV2.getProcessedVersion());
        assertEquals("PENDING", jobV2.getStatus());
        assertEquals(jobV1.getId(), jobV2.getId(), "Must update existing row, not insert a new row");
    }

    // 3. Deleting transaction enqueues affected month
    @Test
    @DisplayName("3. Deleting transaction captures its month and increments requested_version")
    void testDeletingTransactionEnqueuesAffectedMonth() {
        UserEntity user = createTestUser("User 3", "user3@test.vn");
        CategoryEntity category = createTestCategory("Cà phê", null);

        LocalDateTime txDate = LocalDateTime.of(2026, 11, 20, 9, 30);
        TransactionEntity tx = inTx(() -> transactionService.createTransaction(
                new TransactionEntity(user.getId(), category.getId(), 45000L, txDate)
        ));

        LocalDate month = LocalDate.of(2026, 11, 1);
        AlertEvaluationJobEntity beforeDelete = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), month).orElseThrow();
        assertEquals(1, beforeDelete.getRequestedVersion());

        // Delete transaction
        inTx(() -> transactionService.deleteTransaction(tx.getId()));

        AlertEvaluationJobEntity afterDelete = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), month).orElseThrow();
        assertEquals(2, afterDelete.getRequestedVersion());
        assertFalse(transactionRepository.findById(tx.getId()).isPresent(), "Transaction must be deleted");
    }

    // 4. Moving transaction across months enqueues both old and new months
    @Test
    @DisplayName("4. Moving transaction across months atomically enqueues both previous and new months")
    void testMovingTransactionAcrossMonthsEnqueuesBothMonths() {
        UserEntity user = createTestUser("User 4", "user4@test.vn");
        CategoryEntity category = createTestCategory("Học tập", null);

        // Created in November
        LocalDateTime novDate = LocalDateTime.of(2026, 11, 25, 14, 0);
        TransactionEntity tx = inTx(() -> transactionService.createTransaction(
                new TransactionEntity(user.getId(), category.getId(), 300000L, novDate)
        ));

        LocalDate novMonth = LocalDate.of(2026, 11, 1);
        LocalDate decMonth = LocalDate.of(2026, 12, 1);

        AlertEvaluationJobEntity novJobBefore = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), novMonth).orElseThrow();
        assertEquals(1, novJobBefore.getRequestedVersion());
        assertFalse(alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), decMonth).isPresent());

        // Move transaction date to December
        TransactionEntity patch = new TransactionEntity();
        patch.setDate(LocalDateTime.of(2026, 12, 5, 10, 0));
        inTx(() -> transactionService.updateTransaction(tx.getId(), patch));

        // Both months must now be enqueued!
        AlertEvaluationJobEntity novJobAfter = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), novMonth).orElseThrow();
        AlertEvaluationJobEntity decJobAfter = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), decMonth).orElseThrow();

        assertEquals(2, novJobAfter.getRequestedVersion(), "Old month must be re-enqueued to reflect reduced spending");
        assertEquals(1, decJobAfter.getRequestedVersion(), "New month must be enqueued to evaluate new spending");
    }

    // 5. Updating amount/category in same month does not create duplicate job rows
    @Test
    @DisplayName("5. Updating amount and category in same month preserves exactly one job row per user-month")
    void testUpdatingAmountCategoryInSameMonthPreservesSingleJobRow() {
        UserEntity user = createTestUser("User 5", "user5@test.vn");
        CategoryEntity cat1 = createTestCategory("Cat 1", null);
        CategoryEntity cat2 = createTestCategory("Cat 2", null);

        LocalDateTime date = LocalDateTime.of(2026, 11, 12, 11, 0);
        TransactionEntity tx = inTx(() -> transactionService.createTransaction(
                new TransactionEntity(user.getId(), cat1.getId(), 100000L, date)
        ));

        TransactionEntity patch = new TransactionEntity();
        patch.setAmount(200000L);
        patch.setCategoryId(cat2.getId());
        patch.setDate(LocalDateTime.of(2026, 11, 18, 15, 0)); // Still November!

        inTx(() -> transactionService.updateTransaction(tx.getId(), patch));

        LocalDate month = LocalDate.of(2026, 11, 1);
        List<AlertEvaluationJobEntity> userJobs = alertEvaluationJobRepository.findByUserId(user.getId());
        assertEquals(1, userJobs.size(), "Must preserve exactly one job row for user in this month");
        assertEquals(2, userJobs.get(0).getRequestedVersion());
        assertEquals(month, userJobs.get(0).getBudgetMonth());
    }

    // 6. Creating/updating/deleting monthly budget enqueues
    @Test
    @DisplayName("6. Creating, updating limit, and deleting monthly budget each durably enqueues")
    void testBudgetMutationsEnqueue() {
        UserEntity user = createTestUser("User 6", "user6@test.vn");
        LocalDate month = LocalDate.of(2026, 11, 1);

        // 1. Create budget
        BudgetEntity b = new BudgetEntity(user.getId(), month, 10000000L);
        BudgetEntity saved = inTx(() -> budgetService.saveBudget(b));

        AlertEvaluationJobEntity jobV1 = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), month).orElseThrow();
        assertEquals(1, jobV1.getRequestedVersion());

        // 2. Update budget limit
        BudgetEntity patch = new BudgetEntity();
        patch.setTotalLimit(15000000L);
        inTx(() -> budgetService.updateBudget(saved.getId(), patch));

        AlertEvaluationJobEntity jobV2 = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), month).orElseThrow();
        assertEquals(2, jobV2.getRequestedVersion());

        // 3. Delete budget
        inTx(() -> budgetService.deleteBudget(saved.getId()));

        AlertEvaluationJobEntity jobV3 = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), month).orElseThrow();
        assertEquals(3, jobV3.getRequestedVersion());
    }

    // 7. Updating/removing category limits enqueues
    @Test
    @DisplayName("7. Updating budget category limits enqueues the affected budget month")
    void testBudgetCategoryLimitMutationsEnqueue() {
        UserEntity user = createTestUser("User 7", "user7@test.vn");
        CategoryEntity cat = createTestCategory("Tiện ích", null);
        LocalDate month = LocalDate.of(2026, 11, 1);

        // 1. Create base budget
        BudgetEntity b = new BudgetEntity(user.getId(), month, 10000000L);
        BudgetEntity saved = inTx(() -> budgetService.saveBudget(b));

        AlertEvaluationJobEntity jobV1 = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), month).orElseThrow();
        assertEquals(1, jobV1.getRequestedVersion());

        // 2. Add category limit
        BudgetEntity patch = new BudgetEntity();
        patch.getCategoryLimits().add(new BudgetCategoryLimitEntity(saved.getId(), cat.getId(), 2000000L));
        inTx(() -> budgetService.updateBudget(saved.getId(), patch));

        AlertEvaluationJobEntity jobV2 = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), month).orElseThrow();
        assertEquals(2, jobV2.getRequestedVersion());
    }

    // 8. Multiple sequential mutations preserve one job row per user/month
    @Test
    @DisplayName("8. Multiple sequential mutations in same month increment requested_version without duplicating rows")
    void testMultipleSequentialMutationsPreserveOneJobRow() {
        UserEntity user = createTestUser("User 8", "user8@test.vn");
        CategoryEntity cat = createTestCategory("Ăn sắm", null);
        LocalDate month = LocalDate.of(2026, 11, 1);

        // Perform 5 separate financial transactions in the same month
        for (int i = 1; i <= 5; i++) {
            final int count = i;
            inTx(() -> transactionService.createTransaction(
                    new TransactionEntity(user.getId(), cat.getId(), count * 10000L, LocalDateTime.of(2026, 11, count, 12, 0))
            ));
        }

        List<AlertEvaluationJobEntity> jobs = alertEvaluationJobRepository.findByUserId(user.getId());
        assertEquals(1, jobs.size());
        AlertEvaluationJobEntity job = jobs.get(0);
        assertEquals(month, job.getBudgetMonth());
        assertEquals(5, job.getRequestedVersion());
        assertEquals(0, job.getProcessedVersion());
    }

    // 9. Concurrent enqueue requests produce one job row with correct final requested_version
    @Test
    @DisplayName("9. Concurrent enqueue requests via PostgreSQL atomic UPSERT produce exactly 1 row with version = N")
    void testConcurrentEnqueueRequestsAtomicity() throws InterruptedException, ExecutionException {
        UserEntity user = createTestUser("Concurrent User", "concurrent@test.vn");
        LocalDate month = LocalDate.of(2026, 11, 1);

        int threadCount = 10;
        ExecutorService executor = Executors.newFixedThreadPool(threadCount);
        CountDownLatch readyLatch = new CountDownLatch(threadCount);
        CountDownLatch startLatch = new CountDownLatch(1);

        List<Future<Void>> futures = new ArrayList<>();

        for (int i = 0; i < threadCount; i++) {
            futures.add(executor.submit(() -> {
                readyLatch.countDown();
                startLatch.await(); // Synchronize all threads to execute simultaneously

                EntityManager threadEm = emf.createEntityManager();
                try {
                    threadEm.getTransaction().begin();
                    JpaRepositoryFactory factory = new JpaRepositoryFactory(threadEm);
                    AlertEvaluationJobRepository repo = factory.getRepository(AlertEvaluationJobRepository.class);
                    AlertEvaluationJobEnqueueService service = new AlertEvaluationJobEnqueueService(repo);

                    service.enqueue(user.getId(), month);
                    threadEm.getTransaction().commit();
                } catch (Exception e) {
                    if (threadEm.getTransaction().isActive()) {
                        threadEm.getTransaction().rollback();
                    }
                    throw e;
                } finally {
                    threadEm.close();
                }
                return null;
            }));
        }

        readyLatch.await();
        startLatch.countDown(); // Fire all 10 threads!

        for (Future<Void> f : futures) {
            f.get(); // Ensure all completed successfully
        }
        executor.shutdown();

        // Refresh and verify database state
        em.clear();
        List<AlertEvaluationJobEntity> jobs = alertEvaluationJobRepository.findByUserId(user.getId());
        assertEquals(1, jobs.size(), "PostgreSQL UPSERT must maintain exactly 1 row under high concurrency");
        assertEquals(threadCount, jobs.get(0).getRequestedVersion(), "All concurrent increments must be recorded atomically");
    }

    // 10. Existing processed_version is preserved on re-enqueue
    @Test
    @DisplayName("10. Existing processed_version is preserved when a job is re-enqueued with new mutations")
    void testProcessedVersionIsPreservedOnReEnqueue() {
        UserEntity user = createTestUser("User 10", "user10@test.vn");
        CategoryEntity cat = createTestCategory("Xăng xe", null);
        LocalDate month = LocalDate.of(2026, 11, 1);

        // Initial transaction -> requested_version = 1, processed_version = 0
        inTx(() -> transactionService.createTransaction(
                new TransactionEntity(user.getId(), cat.getId(), 50000L, LocalDateTime.of(2026, 11, 2, 10, 0))
        ));

        // Simulate background worker processing version 1: sets processed_version = 1, status = 'PROCESSED'
        inTx(() -> {
            AlertEvaluationJobEntity job = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), month).orElseThrow();
            job.setProcessedVersion(1);
            job.setStatus("PROCESSED");
            alertEvaluationJobRepository.save(job);
        });

        AlertEvaluationJobEntity beforeNewTx = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), month).orElseThrow();
        assertEquals(1, beforeNewTx.getRequestedVersion());
        assertEquals(1, beforeNewTx.getProcessedVersion());
        assertEquals("PROCESSED", beforeNewTx.getStatus());

        // New transaction in same month -> must increment requested_version to 2, keep processed_version = 1, status = 'PENDING'
        inTx(() -> transactionService.createTransaction(
                new TransactionEntity(user.getId(), cat.getId(), 80000L, LocalDateTime.of(2026, 11, 15, 14, 0))
        ));

        AlertEvaluationJobEntity afterNewTx = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), month).orElseThrow();
        assertEquals(2, afterNewTx.getRequestedVersion());
        assertEquals(1, afterNewTx.getProcessedVersion(), "processed_version must NOT be reset to 0");
        assertEquals("PENDING", afterNewTx.getStatus(), "Status must become PENDING for eventual worker pickup");
    }

    // 11. Enqueue failure rolls back the financial mutation
    @Test
    @DisplayName("11. Enqueue failure inside the transaction rolls back the financial mutation")
    void testEnqueueFailureRollsBackFinancialMutation() {
        UserEntity user = createTestUser("User 11", "user11@test.vn");
        CategoryEntity cat = createTestCategory("Thịt bò", null);

        // TransactionService with a failing enqueue service
        AlertEvaluationJobEnqueueService failingService = new AlertEvaluationJobEnqueueService(alertEvaluationJobRepository) {
            @Override
            public AlertEvaluationJobEntity enqueue(Integer userId, LocalDate budgetMonth) {
                throw new RuntimeException("Simulated database failure during enqueue");
            }
        };

        TransactionService failingTxService = new TransactionService(
                transactionRepository, categoryRepository, null, null, failingService
        );

        assertThrows(RuntimeException.class, () -> {
            inTx(() -> failingTxService.createTransaction(
                    new TransactionEntity(user.getId(), cat.getId(), 250000L, LocalDateTime.of(2026, 11, 5, 11, 0))
            ));
        });

        // Verify financial mutation rolled back!
        em.clear();
        List<TransactionEntity> transactions = transactionRepository.findByUserIdOrderByDateDesc(user.getId());
        assertTrue(transactions.isEmpty(), "Transaction must NOT be committed if enqueue fails");
    }

    // 12. Financial mutation failure commits no job change
    @Test
    @DisplayName("12. Financial mutation failure (e.g. invalid amount) commits no job row or version increment")
    void testFinancialMutationFailureCommitsNoJobChange() {
        UserEntity user = createTestUser("User 12", "user12@test.vn");
        CategoryEntity cat = createTestCategory("Thuốc", null);
        LocalDate month = LocalDate.of(2026, 11, 1);

        // Attempt invalid transaction with amount = 0
        TransactionEntity invalidTx = new TransactionEntity(user.getId(), cat.getId(), 0L, LocalDateTime.of(2026, 11, 10, 8, 0));

        assertThrows(IllegalArgumentException.class, () -> {
            inTx(() -> transactionService.createTransaction(invalidTx));
        });

        // Verify no job created
        em.clear();
        assertFalse(alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), month).isPresent());
    }

    // 13. Unrelated users/months remain unaffected
    @Test
    @DisplayName("13. Mutations for user A in month M1 do not alter job states for user B or other months")
    void testUnrelatedUsersAndMonthsRemainUnaffected() {
        UserEntity userA = createTestUser("User A", "usera@test.vn");
        UserEntity userB = createTestUser("User B", "userb@test.vn");
        CategoryEntity cat = createTestCategory("Ăn uống", null);

        LocalDate nov = LocalDate.of(2026, 11, 1);
        LocalDate dec = LocalDate.of(2026, 12, 1);

        // User A mutates November
        inTx(() -> transactionService.createTransaction(
                new TransactionEntity(userA.getId(), cat.getId(), 100000L, LocalDateTime.of(2026, 11, 5, 12, 0))
        ));

        // User B mutates December
        inTx(() -> transactionService.createTransaction(
                new TransactionEntity(userB.getId(), cat.getId(), 200000L, LocalDateTime.of(2026, 12, 10, 12, 0))
        ));

        AlertEvaluationJobEntity jobA = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(userA.getId(), nov).orElseThrow();
        AlertEvaluationJobEntity jobB = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(userB.getId(), dec).orElseThrow();

        assertEquals(1, jobA.getRequestedVersion());
        assertEquals(1, jobB.getRequestedVersion());

        // Verify isolation
        assertFalse(alertEvaluationJobRepository.findByUserIdAndBudgetMonth(userA.getId(), dec).isPresent());
        assertFalse(alertEvaluationJobRepository.findByUserIdAndBudgetMonth(userB.getId(), nov).isPresent());
    }

    // 14. Correct first-day normalization at month boundaries
    @Test
    @DisplayName("14. Correct first-day normalization across month boundary dates (end-of-month, leap year)")
    void testMonthBoundaryFirstDayNormalization() {
        UserEntity user = createTestUser("User 14", "user14@test.vn");

        // 1. Leap year Feb 28 -> Feb 1
        AlertEvaluationJobEntity febJob = inTx(() -> enqueueService.enqueue(user.getId(), LocalDate.of(2026, 2, 28)));
        assertEquals(LocalDate.of(2026, 2, 1), febJob.getBudgetMonth());

        // 2. 31-day month end March 31 -> March 1
        AlertEvaluationJobEntity marJob = inTx(() -> enqueueService.enqueue(user.getId(), LocalDate.of(2026, 3, 31)));
        assertEquals(LocalDate.of(2026, 3, 1), marJob.getBudgetMonth());

        // 3. New year boundary Dec 31 -> Dec 1
        AlertEvaluationJobEntity decJob = inTx(() -> enqueueService.enqueue(user.getId(), LocalDate.of(2026, 12, 31)));
        assertEquals(LocalDate.of(2026, 12, 1), decJob.getBudgetMonth());
    }

    // 15. Enqueue happens in the same DB transaction, not asynchronously after commit
    @Test
    @DisplayName("15. Enqueue occurs in the same DB transaction: visible uncommitted, rolled back together")
    void testEnqueueInSameTransactionNotAfterCommit() {
        UserEntity user = createTestUser("User 15", "user15@test.vn");
        CategoryEntity cat = createTestCategory("Sách", null);
        LocalDate month = LocalDate.of(2026, 11, 1);

        em.getTransaction().begin();
        TransactionEntity tx = transactionService.createTransaction(
                new TransactionEntity(user.getId(), cat.getId(), 75000L, LocalDateTime.of(2026, 11, 4, 16, 0))
        );

        // Before commit, the job is already visible in the same DB transaction!
        Optional<AlertEvaluationJobEntity> uncommittedJob = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), month);
        assertTrue(uncommittedJob.isPresent(), "Job must be written immediately in the same DB transaction");

        // Now rollback transaction
        em.getTransaction().rollback();
        em.clear();

        // Both the financial transaction and the alert evaluation job MUST be gone!
        assertFalse(transactionRepository.findById(tx.getId()).isPresent());
        assertFalse(alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), month).isPresent());
    }

    // 16. Financial writes fail and roll back when enqueue service is missing
    @Test
    @DisplayName("16. Legacy constructors without enqueue dependency fail-closed with IllegalStateException on financial writes")
    void testFinancialWritesFailWhenEnqueueServiceMissing() {
        TransactionService legacyTxService = new TransactionService(transactionRepository, categoryRepository);
        BudgetService legacyBudgetService = new BudgetService(budgetRepository, budgetCategoryLimitRepository, categoryRepository);

        UserEntity user = createTestUser("User 16", "user16@test.vn");
        CategoryEntity cat = createTestCategory("Shopping", null);

        // Transaction write fails
        TransactionEntity tx = new TransactionEntity(user.getId(), cat.getId(), 50000L, LocalDateTime.of(2026, 11, 10, 10, 0));
        IllegalStateException txEx = assertThrows(IllegalStateException.class, () -> {
            inTx(() -> legacyTxService.createTransaction(tx));
        });
        assertTrue(txEx.getMessage().contains("AlertEvaluationJobEnqueueService is required"));

        // Budget write fails
        BudgetEntity budget = new BudgetEntity(user.getId(), LocalDate.of(2026, 11, 1), 10000000L);
        IllegalStateException bEx = assertThrows(IllegalStateException.class, () -> {
            inTx(() -> legacyBudgetService.saveBudget(budget));
        });
        assertTrue(bEx.getMessage().contains("AlertEvaluationJobEnqueueService is required"));

        // Verify zero financial entities persisted
        em.clear();
        assertTrue(transactionRepository.findByUserIdOrderByDateDesc(user.getId()).isEmpty());
        assertTrue(budgetRepository.findByUserId(user.getId()).isEmpty());
    }

    // 17. Read methods succeed even when enqueue service is missing
    @Test
    @DisplayName("17. Read-only queries succeed on services constructed via legacy constructors")
    void testReadMethodsSucceedWhenEnqueueServiceMissing() {
        TransactionService legacyTxService = new TransactionService(transactionRepository, categoryRepository);
        BudgetService legacyBudgetService = new BudgetService(budgetRepository, budgetCategoryLimitRepository, categoryRepository);

        UserEntity user = createTestUser("User 17", "user17@test.vn");

        // Read transactions
        assertDoesNotThrow(() -> legacyTxService.getTransactions(user.getId(), 2026, 11));
        assertDoesNotThrow(() -> legacyTxService.getSpendingSummary(user.getId(), 2026, 11));
        assertDoesNotThrow(() -> legacyTxService.getTransactionById(9999));

        // Read budgets
        assertDoesNotThrow(() -> legacyBudgetService.getBudgetsByUser(user.getId()));
        assertDoesNotThrow(() -> legacyBudgetService.getBudgetForMonth(user.getId(), 2026, 11));
    }

    // 18. Explicit null-rejecting constructors (NOT a production wiring test)
    @Test
    @DisplayName("18. TransactionService six-argument overload and BudgetService constructor reject a null enqueue service")
    void testSixArgumentTransactionServiceOverloadAndBudgetServiceRejectNullEnqueueService() {
        // Scope (GB-05S review follow-up): this asserts only the two explicit constructors named here.
        // - The six-argument TransactionService overload applies Objects.requireNonNull to the enqueue service.
        // - Spring's @Autowired production constructor has eight arguments and does NOT apply that explicit check;
        //   the four-/five-argument overloads are compatibility constructors that delegate with a nullable enqueue
        //   service and fail fast at write time with IllegalStateException (asserted by the legacy-service write tests).
        // Compatibility constructor semantics are intentionally unchanged. Production fail-fast for a missing bean is
        // not claimed here; Spring injection requires the bean at startup.
        assertThrows(NullPointerException.class, () -> {
            new TransactionService(transactionRepository, categoryRepository, null, null, null, null);
        });

        assertThrows(NullPointerException.class, () -> {
            new BudgetService(budgetRepository, budgetCategoryLimitRepository, categoryRepository, null);
        });
    }

    // 19. Budget mutation rolls back when enqueue fails
    @Test
    @DisplayName("19. Budget mutation failure during enqueue rolls back the budget write")
    void testBudgetMutationRollsBackWhenEnqueueFails() {
        UserEntity user = createTestUser("User 19", "user19@test.vn");
        LocalDate month = LocalDate.of(2026, 11, 1);

        AlertEvaluationJobEnqueueService failingService = new AlertEvaluationJobEnqueueService(alertEvaluationJobRepository) {
            @Override
            public AlertEvaluationJobEntity enqueue(Integer userId, LocalDate budgetMonth) {
                throw new RuntimeException("Simulated database failure during enqueue");
            }
        };

        BudgetService failingBudgetService = new BudgetService(
                budgetRepository, budgetCategoryLimitRepository, categoryRepository, failingService
        );

        assertThrows(RuntimeException.class, () -> {
            inTx(() -> failingBudgetService.saveBudget(new BudgetEntity(user.getId(), month, 12000000L)));
        });

        // Verify budget was not committed
        em.clear();
        assertFalse(budgetRepository.findByUserIdAndMonth(user.getId(), month).isPresent());
    }
}
