package com.budgetbuddy;

import com.budgetbuddy.alert.AlertEvaluationJobEntity;
import com.budgetbuddy.budget.BudgetAlertStateEntity;
import com.budgetbuddy.budget.BudgetCategoryLimitEntity;
import com.budgetbuddy.budget.BudgetEntity;
import com.budgetbuddy.category.CategoryEntity;
import com.budgetbuddy.alert.GroupAlertEvaluationJobEntity;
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
import com.budgetbuddy.alert.GroupAlertEvaluationJobRepository;
import com.budgetbuddy.event.GroupBudgetCategoryLimitRepository;
import com.budgetbuddy.event.GroupBudgetMemberRepository;
import com.budgetbuddy.event.GroupBudgetRepository;
import com.budgetbuddy.notification.NotificationRepository;
import com.budgetbuddy.transaction.TransactionRepository;
import com.budgetbuddy.event.TripRepository;
import com.budgetbuddy.auth.UserRepository;
import com.budgetbuddy.alert.AlertEvaluationJobEnqueueService;
import com.budgetbuddy.alert.GroupAlertEvaluationJobEnqueueService;
import com.budgetbuddy.transaction.TransactionService;
import com.budgetbuddy.event.TripService;
import com.budgetbuddy.alert.AlertEvaluationService;
import com.budgetbuddy.alert.AlertEvaluationWorkerService;
import com.budgetbuddy.alert.AlertJobLeaseService;
import com.budgetbuddy.alert.AlertWorkerProperties;
import com.budgetbuddy.alert.ClaimedGroupJob;
import com.budgetbuddy.alert.GroupAlertEvaluationService;
import com.budgetbuddy.alert.GroupAlertEvaluationWorkerService;
import com.budgetbuddy.alert.GroupAlertJobLeaseService;
import com.budgetbuddy.alert.LinearRunRateForecastCalculator;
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
import java.util.*;
import java.util.concurrent.*;
import java.util.function.Supplier;

import static org.junit.jupiter.api.Assertions.*;

/**
 * Focused PostgreSQL 16 Integration Tests for Slice 4F.2:
 * Group Budget Alert Evaluation Engine with Durable Job Processing and Recipient-Specific States.
 *
 * Runs strictly against isolated "budgetbuddy_testdb" on port 5432 with Hibernate ddl-auto=validate.
 *
 * Verifies all 12 Task Contract scenarios:
 * 1. Group total limit breach.
 * 2. Group category limit breach.
 * 3. Below-limit recovery.
 * 4. Repeated evaluation idempotency.
 * 5. Multiple active member notifications.
 * 6. Left-member exclusion.
 * 7. Concurrent evaluation requests.
 * 8. Job coalescing.
 * 9. Worker lease expiration.
 * 10. Stale worker rollback.
 * 11. Retry and failure recovery.
 * 12. Personal job regression safety.
 */
@Timeout(value = 30, unit = TimeUnit.SECONDS)
public class GroupBudgetAlertIntegrationTest {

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
    private GroupBudgetRepository groupBudgetRepository;
    private TripRepository tripRepository;
    private GroupBudgetMemberRepository groupBudgetMemberRepository;
    private GroupBudgetCategoryLimitRepository groupBudgetCategoryLimitRepository;
    private BudgetAlertStateRepository budgetAlertStateRepository;
    private NotificationRepository notificationRepository;
    private AlertEvaluationJobRepository alertEvaluationJobRepository;
    private GroupAlertEvaluationJobRepository groupAlertEvaluationJobRepository;

    private GroupAlertEvaluationJobEnqueueService groupEnqueueService;
    private GroupAlertJobLeaseService groupLeaseService;
    private GroupAlertEvaluationService groupEvaluationService;
    private GroupAlertEvaluationWorkerService groupWorkerService;
    private AlertWorkerProperties workerProperties;
    private TripService tripService;
    private TransactionService transactionService;

    // Personal components for regression safety test
    private AlertEvaluationJobEnqueueService personalEnqueueService;
    private AlertJobLeaseService personalLeaseService;
    private AlertEvaluationService personalEvaluationService;
    private AlertEvaluationWorkerService personalWorkerService;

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
        configuration.addAnnotatedClass(GroupAlertEvaluationJobEntity.class);
        configuration.addAnnotatedClass(com.budgetbuddy.event.EventExpenseSplitEntity.class);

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
        groupBudgetRepository = repoFactory.getRepository(GroupBudgetRepository.class);
        tripRepository = repoFactory.getRepository(TripRepository.class);
        groupBudgetMemberRepository = repoFactory.getRepository(GroupBudgetMemberRepository.class);
        groupBudgetCategoryLimitRepository = repoFactory.getRepository(GroupBudgetCategoryLimitRepository.class);
        budgetAlertStateRepository = repoFactory.getRepository(BudgetAlertStateRepository.class);
        notificationRepository = repoFactory.getRepository(NotificationRepository.class);
        alertEvaluationJobRepository = repoFactory.getRepository(AlertEvaluationJobRepository.class);
        groupAlertEvaluationJobRepository = repoFactory.getRepository(GroupAlertEvaluationJobRepository.class);

        TransactionRunner txRunner = new TransactionRunner() {
            @Override
            public <T> T runInTransaction(Supplier<T> action) {
                return inTx(action);
            }
        };

        // Group services
        groupEnqueueService = new GroupAlertEvaluationJobEnqueueService(groupAlertEvaluationJobRepository);
        groupLeaseService = new GroupAlertJobLeaseService(groupAlertEvaluationJobRepository, txRunner);
        groupEvaluationService = new GroupAlertEvaluationService(
                groupBudgetRepository,
                groupBudgetCategoryLimitRepository,
                groupBudgetMemberRepository,
                tripRepository,
                transactionRepository,
                categoryRepository,
                budgetAlertStateRepository,
                notificationRepository,
                realGuard()
        );

        workerProperties = new AlertWorkerProperties();
        workerProperties.setEnabled(true);
        workerProperties.setBatchSize(10);
        workerProperties.setLeaseDurationSeconds(30);
        workerProperties.setMaxAttempts(3);
        workerProperties.setBackoffInitialDelaySeconds(2);
        workerProperties.setBackoffMultiplier(2.0);
        workerProperties.setBackoffMaxDelaySeconds(60);

        groupWorkerService = new GroupAlertEvaluationWorkerService(groupLeaseService, groupEvaluationService, workerProperties, txRunner);

        tripService = new TripService(
                tripRepository,
                groupBudgetRepository,
                groupBudgetMemberRepository,
                groupBudgetCategoryLimitRepository,
                userRepository,
                categoryRepository,
                transactionRepository,
                groupEnqueueService
        );

        // Personal services (for regression test)
        personalEnqueueService = new AlertEvaluationJobEnqueueService(alertEvaluationJobRepository);
        personalLeaseService = new AlertJobLeaseService(alertEvaluationJobRepository, txRunner);
        personalEvaluationService = new AlertEvaluationService(
                budgetRepository,
                budgetCategoryLimitRepository,
                transactionRepository,
                budgetAlertStateRepository,
                notificationRepository,
                new ThresholdAlertEvaluationPolicy(new LinearRunRateForecastCalculator())
        );
        personalWorkerService = new AlertEvaluationWorkerService(personalLeaseService, personalEvaluationService, workerProperties, txRunner);

        transactionService = new TransactionService(
                transactionRepository,
                categoryRepository,
                tripRepository,
                groupBudgetMemberRepository,
                personalEnqueueService,
                groupEnqueueService
        );
        // GB-03+: group mutations require the common allocation writer (legacy hand-wired harness).
        org.springframework.test.util.ReflectionTestUtils.setField(transactionService, "allocations",
                new com.budgetbuddy.event.EventExpenseAllocationService(tripRepository, groupBudgetMemberRepository,
                        repoFactory.getRepository(com.budgetbuddy.event.EventExpenseSplitRepository.class)));

        org.springframework.test.util.ReflectionTestUtils.setField(tripService, "canonicalTransactions", transactionService);
        org.springframework.test.util.ReflectionTestUtils.setField(transactionService, "scopeNormalizer",
                new com.budgetbuddy.transaction.TransactionScopeNormalizer(new org.springframework.jdbc.core.JdbcTemplate(
                        new org.springframework.jdbc.datasource.DriverManagerDataSource(SAFE_TEST_DB_URL, USER, PASS))));

        // Clean tables in safe FK dependency order
        em.getTransaction().begin();
        em.createNativeQuery("DELETE FROM notifications").executeUpdate();
        em.createNativeQuery("DELETE FROM budget_alert_states").executeUpdate();
        em.createNativeQuery("DELETE FROM group_alert_evaluation_jobs").executeUpdate();
        em.createNativeQuery("DELETE FROM alert_evaluation_jobs").executeUpdate();
        em.createNativeQuery("DELETE FROM transactions").executeUpdate();
        em.createNativeQuery("DELETE FROM group_budget_category_limits").executeUpdate();
        em.createNativeQuery("DELETE FROM group_budget_members").executeUpdate();
        em.createNativeQuery("DELETE FROM trips").executeUpdate();
        em.createNativeQuery("DELETE FROM group_budgets").executeUpdate();
        em.createNativeQuery("DELETE FROM budget_category_limits").executeUpdate();
        em.createNativeQuery("DELETE FROM budgets").executeUpdate();
        em.createNativeQuery("DELETE FROM categories").executeUpdate();
        em.createNativeQuery("DELETE FROM users").executeUpdate();
        em.getTransaction().commit();
    }

    @AfterEach
    void tearDown() {
        if (em != null && em.isOpen()) {
            try {
                if (em.getTransaction().isActive()) {
                    em.getTransaction().rollback();
                }
                em.getTransaction().begin();
                em.createNativeQuery("DELETE FROM notifications").executeUpdate();
                em.createNativeQuery("DELETE FROM budget_alert_states").executeUpdate();
                em.createNativeQuery("DELETE FROM group_alert_evaluation_jobs").executeUpdate();
                em.createNativeQuery("DELETE FROM alert_evaluation_jobs").executeUpdate();
                em.createNativeQuery("DELETE FROM transactions").executeUpdate();
                em.createNativeQuery("DELETE FROM group_budget_category_limits").executeUpdate();
                em.createNativeQuery("DELETE FROM group_budget_members").executeUpdate();
                em.createNativeQuery("DELETE FROM trips").executeUpdate();
                em.createNativeQuery("DELETE FROM group_budgets").executeUpdate();
                em.createNativeQuery("DELETE FROM budget_category_limits").executeUpdate();
                em.createNativeQuery("DELETE FROM budgets").executeUpdate();
                em.createNativeQuery("DELETE FROM categories").executeUpdate();
                em.createNativeQuery("DELETE FROM users").executeUpdate();
                em.getTransaction().commit();
            } catch (Exception ignored) {
                if (em.getTransaction().isActive()) {
                    em.getTransaction().rollback();
                }
            } finally {
                em.close();
            }
        }
    }

    /**
     * Real FinancialMutationGuard on the SAME JDBC connection as the harness's resource-local Hibernate
     * transaction (a separate connection would self-deadlock on the user/group row locks).
     */
    private com.budgetbuddy.payment.FinancialMutationGuard realGuard() {
        javax.sql.DataSource sameConnection = new org.springframework.jdbc.datasource.AbstractDataSource() {
            @Override public java.sql.Connection getConnection() {
                java.sql.Connection physical = em.unwrap(org.hibernate.engine.spi.SharedSessionContractImplementor.class)
                        .getJdbcCoordinator().getLogicalConnection().getPhysicalConnection();
                return (java.sql.Connection) java.lang.reflect.Proxy.newProxyInstance(getClass().getClassLoader(),
                        new Class<?>[]{java.sql.Connection.class}, (proxy, method, args) -> {
                            if ("close".equals(method.getName())) return null; // owned by the Hibernate transaction
                            try { return method.invoke(physical, args); }
                            catch (java.lang.reflect.InvocationTargetException e) { throw e.getCause(); }
                        });
            }
            @Override public java.sql.Connection getConnection(String u, String p) { return getConnection(); }
        };
        return new com.budgetbuddy.payment.FinancialMutationGuard(
                new org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate(sameConnection));
    }

    private <T> T inTx(Supplier<T> action) {
        if (em.getTransaction().isActive()) {
            return action.get();
        }
        em.getTransaction().begin();
        // The guard requires an "actual transaction"; mark the resource-local transaction as such.
        org.springframework.transaction.support.TransactionSynchronizationManager.setActualTransactionActive(true);
        try {
            T result = action.get();
            em.getTransaction().commit();
            return result;
        } catch (RuntimeException e) {
            if (em.getTransaction().isActive()) {
                em.getTransaction().rollback();
            }
            throw e;
        } finally {
            org.springframework.transaction.support.TransactionSynchronizationManager.setActualTransactionActive(false);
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

    private TripEntity createTestTrip(Integer ownerId, String name, Long totalLimit) {
        return inTx(() -> tripService.createTrip(
                ownerId,
                name,
                LocalDate.of(2026, 11, 1),
                LocalDate.of(2026, 11, 10),
                totalLimit
        ));
    }

    private TransactionEntity createTestTx(Integer userId, Integer categoryId, Long amount, Integer tripId) {
        // V17+: Event transactions carry the canonical group scope next to the Trip mirror.
        return inTx(() -> {
            TransactionEntity entity = new TransactionEntity(userId, categoryId, amount, LocalDateTime.of(2026, 11, 5, 10, 0), "Trip TX", "MANUAL", tripId);
            if (tripId != null) entity.setGroupBudgetId(tripRepository.findById(tripId).orElseThrow().getGroupBudgetId());
            return transactionRepository.save(entity);
        });
    }

    // ── 1. Group total limit breach ──────────────────────────────────────────────
    @Test
    @DisplayName("01. Group total limit breach triggers GROUP_OVERRUN notification for active member")
    void test01_GroupTotalLimitBreach() {
        UserEntity owner = createTestUser("Owner 1", "owner1@test.vn");
        CategoryEntity cat = createTestCategory("Dining 1", null);

        TripEntity trip = createTestTrip(owner.getId(), "Da Nang Trip 1", 10_000_000L);
        Integer groupBudgetId = trip.getGroupBudgetId();

        // Attach transaction of 12,000,000 > 10,000,000
        createTestTx(owner.getId(), cat.getId(), 12_000_000L, trip.getId());

        // Enqueue group job
        inTx(() -> groupEnqueueService.enqueue(groupBudgetId));

        // Worker processes the job
        int processed = groupWorkerService.processNextBatch();
        assertEquals(1, processed);

        // Verify alert state
        String scopeKey = "group:" + groupBudgetId;
        BudgetAlertStateEntity state = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                owner.getId(), scopeKey, "OVERRUN").orElseThrow();
        assertTrue(state.getIsBreached());
        assertEquals("GROUP", state.getScopeType());
        assertEquals(1, state.getBreachEpisode());
        assertNull(state.getRecoveredAt());

        // Verify notification
        assertEquals(1, notificationRepository.count());
        NotificationEntity notif = notificationRepository.findAll().get(0);
        assertEquals("GROUP_OVERRUN", notif.getNotificationType());
        assertEquals(owner.getId(), notif.getUserId());
        assertEquals(groupBudgetId, notif.getGroupBudgetId());
        assertEquals(12_000_000L, notif.getObservedAmount());
        assertEquals(10_000_000L, notif.getThresholdAmount());
        assertEquals("PENDING", notif.getStatus());
    }

    // ── 2. Group category limit breach ───────────────────────────────────────────
    @Test
    @DisplayName("02. Group category limit breach triggers GROUP_CATEGORY_OVERRUN notification")
    void test02_GroupCategoryLimitBreach() {
        UserEntity owner = createTestUser("Owner 2", "owner2@test.vn");
        CategoryEntity diningCat = createTestCategory("Dining 2", null);

        TripEntity trip = createTestTrip(owner.getId(), "Phu Quoc Trip 2", 20_000_000L);
        Integer groupBudgetId = trip.getGroupBudgetId();

        // Add category limit: 3,000,000 for Dining
        inTx(() -> tripService.setGroupCategoryLimit(trip.getId(), owner.getId(), diningCat.getId(), 3_000_000L));

        // Attach transaction of 3,500,000 for Dining (> 3,000,000, while total 3.5M < 20M)
        createTestTx(owner.getId(), diningCat.getId(), 3_500_000L, trip.getId());

        inTx(() -> groupEnqueueService.enqueue(groupBudgetId));
        int processed = groupWorkerService.processNextBatch();
        assertEquals(1, processed);

        // Total group limit is NOT breached
        Optional<BudgetAlertStateEntity> totalStateOpt = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                owner.getId(), "group:" + groupBudgetId, "OVERRUN");
        assertTrue(totalStateOpt.isEmpty());

        // Category limit IS breached
        String catScopeKey = "group:" + groupBudgetId + ":cat:" + diningCat.getId();
        BudgetAlertStateEntity catState = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                owner.getId(), catScopeKey, "OVERRUN").orElseThrow();
        assertTrue(catState.getIsBreached());
        assertEquals("GROUP_CATEGORY", catState.getScopeType());
        assertEquals(diningCat.getId(), catState.getCategoryId());
        assertEquals(1, catState.getBreachEpisode());

        // Notification
        assertEquals(1, notificationRepository.count());
        NotificationEntity notif = notificationRepository.findAll().get(0);
        assertEquals("GROUP_CATEGORY_OVERRUN", notif.getNotificationType());
        assertEquals(diningCat.getId(), notif.getCategoryId());
        assertEquals(3_500_000L, notif.getObservedAmount());
        assertEquals(3_000_000L, notif.getThresholdAmount());
    }

    // ── 3. Below-limit recovery ──────────────────────────────────────────────────
    @Test
    @DisplayName("03. Below-limit recovery marks is_breached=false, preserves episode, no duplicate notif")
    void test03_BelowLimitRecovery() {
        UserEntity owner = createTestUser("Owner 3", "owner3@test.vn");
        CategoryEntity cat = createTestCategory("Dining 3", null);

        TripEntity trip = createTestTrip(owner.getId(), "Trip 3", 10_000_000L);
        Integer groupBudgetId = trip.getGroupBudgetId();

        TransactionEntity tx = createTestTx(owner.getId(), cat.getId(), 12_000_000L, trip.getId());
        inTx(() -> groupEnqueueService.enqueue(groupBudgetId));
        groupWorkerService.processNextBatch();

        assertEquals(1, notificationRepository.count());
        BudgetAlertStateEntity state = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                owner.getId(), "group:" + groupBudgetId, "OVERRUN").orElseThrow();
        assertTrue(state.getIsBreached());

        // Delete the transaction -> spending drops to 0 < 10,000,000
        inTx(() -> transactionRepository.delete(tx));
        inTx(() -> groupEnqueueService.enqueue(groupBudgetId));
        groupWorkerService.processNextBatch();

        // Alert state is RECOVERED
        BudgetAlertStateEntity recoveredState = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                owner.getId(), "group:" + groupBudgetId, "OVERRUN").orElseThrow();
        assertFalse(recoveredState.getIsBreached());
        assertNotNull(recoveredState.getRecoveredAt());
        assertEquals(1, recoveredState.getBreachEpisode());

        // Notification count remains strictly 1 (no duplicate or recovery notification)
        assertEquals(1, notificationRepository.count());
    }

    // ── 4. Repeated evaluation idempotency ────────────────────────────────────────
    @Test
    @DisplayName("04. Repeated evaluation idempotency: episode unchanged, zero duplicate notifications")
    void test04_RepeatedEvaluationIdempotency() {
        UserEntity owner = createTestUser("Owner 4", "owner4@test.vn");
        CategoryEntity cat = createTestCategory("Dining 4", null);

        TripEntity trip = createTestTrip(owner.getId(), "Trip 4", 10_000_000L);
        Integer groupBudgetId = trip.getGroupBudgetId();

        createTestTx(owner.getId(), cat.getId(), 12_000_000L, trip.getId());

        // First evaluation: breaches and creates 1 notification
        inTx(() -> groupEnqueueService.enqueue(groupBudgetId));
        groupWorkerService.processNextBatch();
        assertEquals(1, notificationRepository.count());

        // Repeated evaluation with same state
        inTx(() -> groupEnqueueService.enqueue(groupBudgetId));
        groupWorkerService.processNextBatch();
        assertEquals(1, notificationRepository.count(), "Must NOT create duplicate notification for same episode");

        BudgetAlertStateEntity state = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                owner.getId(), "group:" + groupBudgetId, "OVERRUN").orElseThrow();
        assertEquals(1, state.getBreachEpisode());
    }

    // ── 5. Multiple active member notifications ──────────────────────────────────
    @Test
    @DisplayName("05. Multiple active members all receive notifications with independent alert states")
    void test05_MultipleActiveMemberNotifications() {
        UserEntity owner = createTestUser("Owner 5", "owner5@test.vn");
        UserEntity memberA = createTestUser("Member 5A", "member5a@test.vn");
        UserEntity memberB = createTestUser("Member 5B", "member5b@test.vn");
        CategoryEntity cat = createTestCategory("Dining 5", null);

        TripEntity trip = createTestTrip(owner.getId(), "Group Trip 5", 10_000_000L);
        Integer groupBudgetId = trip.getGroupBudgetId();

        // Add Member A and Member B to trip
        inTx(() -> tripService.addMember(trip.getId(), owner.getId(), memberA.getId()));
        inTx(() -> tripService.addMember(trip.getId(), owner.getId(), memberB.getId()));

        // Attach transaction of 12,000,000
        createTestTx(owner.getId(), cat.getId(), 12_000_000L, trip.getId());

        inTx(() -> groupEnqueueService.enqueue(groupBudgetId));
        int processed = groupWorkerService.processNextBatch();
        assertEquals(1, processed);

        // All 3 active members receive a notification
        List<NotificationEntity> notifs = notificationRepository.findAll();
        assertEquals(3, notifs.size(), "Each active member must receive exactly 1 notification");

        Set<Integer> notifiedUsers = new HashSet<>();
        for (NotificationEntity notif : notifs) {
            notifiedUsers.add(notif.getUserId());
            assertEquals("GROUP_OVERRUN", notif.getNotificationType());
            assertEquals(groupBudgetId, notif.getGroupBudgetId());
        }
        assertTrue(notifiedUsers.contains(owner.getId()));
        assertTrue(notifiedUsers.contains(memberA.getId()));
        assertTrue(notifiedUsers.contains(memberB.getId()));

        // Each member has their own BudgetAlertStateEntity
        List<BudgetAlertStateEntity> states = budgetAlertStateRepository.findByGroupBudgetId(groupBudgetId);
        assertEquals(3, states.size());
        for (BudgetAlertStateEntity s : states) {
            assertTrue(s.getIsBreached());
            assertEquals(1, s.getBreachEpisode());
        }
    }

    // ── 6. Left-member exclusion ─────────────────────────────────────────────────
    @Test
    @DisplayName("06. Left-member exclusion: members who left do NOT receive new notifications (BR-G06)")
    void test06_LeftMemberExclusion() {
        UserEntity owner = createTestUser("Owner 6", "owner6@test.vn");
        UserEntity activeMember = createTestUser("Active 6", "active6@test.vn");
        UserEntity leftMember = createTestUser("Left 6", "left6@test.vn");
        CategoryEntity cat = createTestCategory("Dining 6", null);

        TripEntity trip = createTestTrip(owner.getId(), "Trip 6", 10_000_000L);
        Integer groupBudgetId = trip.getGroupBudgetId();

        inTx(() -> tripService.addMember(trip.getId(), owner.getId(), activeMember.getId()));
        inTx(() -> tripService.addMember(trip.getId(), owner.getId(), leftMember.getId()));

        // leftMember leaves the trip
        inTx(() -> tripService.leaveTrip(trip.getId(), leftMember.getId()));

        // Spending breaches
        createTestTx(owner.getId(), cat.getId(), 15_000_000L, trip.getId());

        inTx(() -> groupEnqueueService.enqueue(groupBudgetId));
        groupWorkerService.processNextBatch();

        // Exactly 2 notifications: owner and activeMember
        List<NotificationEntity> notifs = notificationRepository.findAll();
        assertEquals(2, notifs.size(), "Only active members must receive breach notification");

        Set<Integer> notifiedUsers = new HashSet<>();
        for (NotificationEntity notif : notifs) {
            notifiedUsers.add(notif.getUserId());
        }
        assertTrue(notifiedUsers.contains(owner.getId()));
        assertTrue(notifiedUsers.contains(activeMember.getId()));
        assertFalse(notifiedUsers.contains(leftMember.getId()), "Left member must NOT be notified");
    }

    // ── 7. Concurrent evaluation requests ────────────────────────────────────────
    @Test
    @DisplayName("07. Concurrent evaluation requests coalesce safely without duplicate key collision")
    void test07_ConcurrentEvaluationRequests() throws Exception {
        UserEntity owner = createTestUser("Owner 7", "owner7@test.vn");
        TripEntity trip = createTestTrip(owner.getId(), "Trip 7", 10_000_000L);
        Integer groupBudgetId = trip.getGroupBudgetId();

        int threadCount = 10;
        ExecutorService executor = Executors.newFixedThreadPool(threadCount);
        CountDownLatch readyLatch = new CountDownLatch(threadCount);
        CountDownLatch startLatch = new CountDownLatch(1);
        List<Future<Boolean>> futures = new ArrayList<>();

        for (int i = 0; i < threadCount; i++) {
            futures.add(executor.submit(() -> {
                readyLatch.countDown();
                startLatch.await(5, TimeUnit.SECONDS);
                EntityManager threadEm = emf.createEntityManager();
                try {
                    threadEm.getTransaction().begin();
                    JpaRepositoryFactory factory = new JpaRepositoryFactory(threadEm);
                    GroupAlertEvaluationJobRepository repo = factory.getRepository(GroupAlertEvaluationJobRepository.class);
                    GroupAlertEvaluationJobEnqueueService service = new GroupAlertEvaluationJobEnqueueService(repo);
                    service.enqueue(groupBudgetId);
                    threadEm.getTransaction().commit();
                } catch (Exception e) {
                    if (threadEm.getTransaction().isActive()) {
                        threadEm.getTransaction().rollback();
                    }
                    throw e;
                } finally {
                    threadEm.close();
                }
                return true;
            }));
        }

        readyLatch.await(5, TimeUnit.SECONDS);
        startLatch.countDown();

        for (Future<Boolean> f : futures) {
            assertTrue(f.get(5, TimeUnit.SECONDS));
        }
        executor.shutdown();

        // Only one job row exists in group_alert_evaluation_jobs
        GroupAlertEvaluationJobEntity job = groupAlertEvaluationJobRepository.findByGroupBudgetId(groupBudgetId).orElseThrow();
        assertEquals("PENDING", job.getStatus());
        assertTrue(job.getRequestedVersion() >= threadCount);
    }

    // ── 8. Job coalescing ────────────────────────────────────────────────────────
    @Test
    @DisplayName("08. Job coalescing: multiple enqueue mutations advance version and coalesce")
    void test08_JobCoalescing() {
        UserEntity owner = createTestUser("Owner 8", "owner8@test.vn");
        CategoryEntity cat = createTestCategory("Dining 8", null);

        TripEntity trip = createTestTrip(owner.getId(), "Trip 8", 10_000_000L);
        Integer groupBudgetId = trip.getGroupBudgetId();

        // Mutation 1
        createTestTx(owner.getId(), cat.getId(), 2_000_000L, trip.getId());
        inTx(() -> groupEnqueueService.enqueue(groupBudgetId));

        // Mutation 2
        createTestTx(owner.getId(), cat.getId(), 3_000_000L, trip.getId());
        inTx(() -> groupEnqueueService.enqueue(groupBudgetId));

        // Mutation 3: breaches total limit
        createTestTx(owner.getId(), cat.getId(), 6_000_000L, trip.getId());
        inTx(() -> groupEnqueueService.enqueue(groupBudgetId));

        GroupAlertEvaluationJobEntity jobBefore = groupAlertEvaluationJobRepository.findByGroupBudgetId(groupBudgetId).orElseThrow();
        assertEquals(3, jobBefore.getRequestedVersion());
        assertEquals(0, jobBefore.getProcessedVersion());

        // Single worker processing evaluates all 3 mutations
        int processed = groupWorkerService.processNextBatch();
        assertEquals(1, processed);

        GroupAlertEvaluationJobEntity jobAfter = groupAlertEvaluationJobRepository.findByGroupBudgetId(groupBudgetId).orElseThrow();
        assertEquals("COMPLETED", jobAfter.getStatus());
        assertEquals(3, jobAfter.getProcessedVersion());
        assertEquals(3, jobAfter.getRequestedVersion());

        // State reflects final total spending = 11,000,000 > 10,000,000
        NotificationEntity notif = notificationRepository.findAll().get(0);
        assertEquals(11_000_000L, notif.getObservedAmount());
    }

    // ── 9. Worker lease expiration ───────────────────────────────────────────────
    @Test
    @DisplayName("09. Expired lease is safely claimed and processed by another worker")
    void test09_WorkerLeaseExpiration() throws Exception {
        UserEntity owner = createTestUser("Owner 9", "owner9@test.vn");
        CategoryEntity cat = createTestCategory("Dining 9", null);

        TripEntity trip = createTestTrip(owner.getId(), "Trip 9", 5_000_000L);
        createTestTx(owner.getId(), cat.getId(), 6_000_000L, trip.getId());
        inTx(() -> groupEnqueueService.enqueue(trip.getGroupBudgetId()));

        // Worker claims with 1 second lease
        List<ClaimedGroupJob> claimed = groupLeaseService.claimPendingJobs(1, Duration.ofSeconds(1), 3);
        assertEquals(1, claimed.size());

        // Wait 1.5 seconds for lease to expire
        Thread.sleep(1500);

        // Second claim attempt successfully re-claims the expired job
        List<ClaimedGroupJob> secondClaim = groupLeaseService.claimPendingJobs(1, Duration.ofSeconds(30), 3);
        assertEquals(1, secondClaim.size());
        assertEquals(claimed.get(0).id(), secondClaim.get(0).id());

        // Second worker completes it
        boolean processed = groupWorkerService.processSingleJob(secondClaim.get(0));
        assertTrue(processed);
    }

    // ── 10. Stale worker rollback ────────────────────────────────────────────────
    @Test
    @DisplayName("10. Stale worker side effects are rolled back when lease expired/superseded (BR-G10)")
    void test10_StaleWorkerRollback() throws Exception {
        UserEntity owner = createTestUser("Owner 10", "owner10@test.vn");
        CategoryEntity cat = createTestCategory("Dining 10", null);

        TripEntity trip = createTestTrip(owner.getId(), "Trip 10", 5_000_000L);
        createTestTx(owner.getId(), cat.getId(), 7_000_000L, trip.getId());
        inTx(() -> groupEnqueueService.enqueue(trip.getGroupBudgetId()));

        // Worker 1 claims with 1 second lease
        List<ClaimedGroupJob> worker1Jobs = groupLeaseService.claimPendingJobs(1, Duration.ofSeconds(1), 3);
        assertEquals(1, worker1Jobs.size());
        ClaimedGroupJob worker1Claim = worker1Jobs.get(0);

        // Sleep to let lease expire
        Thread.sleep(1500);

        // Worker 2 supersedes Worker 1's claim
        List<ClaimedGroupJob> worker2Jobs = groupLeaseService.claimPendingJobs(1, Duration.ofSeconds(30), 3);
        assertEquals(1, worker2Jobs.size());

        // Worker 1 tries to process with superseded lease: must fail and rollback
        boolean worker1Result = groupWorkerService.processSingleJob(worker1Claim);
        assertFalse(worker1Result, "Worker 1 must fail due to expired/superseded lease");

        // Verify no notification was committed by Worker 1
        assertEquals(0, notificationRepository.count(), "Worker 1 side effects must be rolled back");

        // Worker 2 now processes safely
        boolean worker2Result = groupWorkerService.processSingleJob(worker2Jobs.get(0));
        assertTrue(worker2Result);
        assertEquals(1, notificationRepository.count(), "Worker 2 must successfully commit");
    }

    // ── 11. Retry and failure recovery ───────────────────────────────────────────
    @Test
    @DisplayName("11. Bounded retry and failure: jobs transition to FAILED after maxAttempts")
    void test11_RetryAndFailureRecovery() {
        UserEntity owner = createTestUser("Owner 11", "owner11@test.vn");
        TripEntity trip = createTestTrip(owner.getId(), "Trip 11", 5_000_000L);
        Integer groupBudgetId = trip.getGroupBudgetId();

        inTx(() -> groupEnqueueService.enqueue(groupBudgetId));

        // Simulate 3 failures
        for (int attempt = 1; attempt <= 3; attempt++) {
            List<ClaimedGroupJob> claimed = groupLeaseService.claimPendingJobs(1, Duration.ofSeconds(30), 3);
            assertEquals(1, claimed.size());
            ClaimedGroupJob job = claimed.get(0);

            long backoff = groupWorkerService.computeBackoffSeconds(job.attemptCount());
            groupLeaseService.recordFailure(
                    job.id(),
                    job.requestedVersion(),
                    job.attemptCount(),
                    3,
                    backoff,
                    "Simulated error " + attempt,
                    job.lockedUntil()
            );

            // Fast-forward available_at for next attempt if not terminal
            if (attempt < 3) {
                inTx(() -> em.createNativeQuery(
                        "UPDATE group_alert_evaluation_jobs SET available_at = (clock_timestamp() AT TIME ZONE 'UTC') - INTERVAL '1 second' WHERE group_budget_id = " + groupBudgetId
                ).executeUpdate());
            }
        }

        GroupAlertEvaluationJobEntity failedJob = groupAlertEvaluationJobRepository.findByGroupBudgetId(groupBudgetId).orElseThrow();
        assertEquals("FAILED", failedJob.getStatus());
        assertEquals(3, failedJob.getAttemptCount());

        // A new financial mutation safely reactivates the job back to PENDING (attempt_count=0)
        inTx(() -> groupEnqueueService.enqueue(groupBudgetId));

        GroupAlertEvaluationJobEntity reactivated = groupAlertEvaluationJobRepository.findByGroupBudgetId(groupBudgetId).orElseThrow();
        assertEquals("PENDING", reactivated.getStatus());
        assertEquals(2, reactivated.getRequestedVersion());
    }

    // ── 12. Personal job regression safety ───────────────────────────────────────
    @Test
    @DisplayName("12. Personal job regression safety: group and personal evaluation pipelines operate concurrently")
    void test12_PersonalJobRegressionSafety() {
        UserEntity user = createTestUser("Dual User", "dual@test.vn");
        CategoryEntity cat = createTestCategory("Dining Dual", null);

        LocalDate month = LocalDate.of(2026, 11, 1);
        BudgetEntity personalBudget = inTx(() -> budgetRepository.save(new BudgetEntity(user.getId(), month, 5_000_000L)));
        TripEntity trip = createTestTrip(user.getId(), "Dual Trip", 10_000_000L);

        // Personal transaction: 6,000,000 > 5,000,000 (breaches personal budget)
        createTestTx(user.getId(), cat.getId(), 6_000_000L, null);
        inTx(() -> personalEnqueueService.enqueue(user.getId(), month));

        // Group transaction: 12,000,000 > 10,000,000 (breaches group budget)
        createTestTx(user.getId(), cat.getId(), 12_000_000L, trip.getId());
        inTx(() -> groupEnqueueService.enqueue(trip.getGroupBudgetId()));

        // Process personal batch
        int personalProcessed = personalWorkerService.processNextBatch();
        assertEquals(1, personalProcessed);

        // Process group batch
        int groupProcessed = groupWorkerService.processNextBatch();
        assertEquals(1, groupProcessed);

        // Verify personal alert state & notification
        BudgetAlertStateEntity personalState = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + personalBudget.getId(), "OVERRUN").orElseThrow();
        assertTrue(personalState.getIsBreached());
        assertEquals("BUDGET", personalState.getScopeType());

        // Verify group alert state & notification
        BudgetAlertStateEntity groupState = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "group:" + trip.getGroupBudgetId(), "OVERRUN").orElseThrow();
        assertTrue(groupState.getIsBreached());
        assertEquals("GROUP", groupState.getScopeType());

        // Total notifications: 1 personal BUDGET_OVERRUN, 1 group GROUP_OVERRUN
        List<NotificationEntity> notifs = notificationRepository.findAll();
        assertEquals(2, notifs.size());
        assertTrue(notifs.stream().anyMatch(n -> "BUDGET_OVERRUN".equals(n.getNotificationType())));
        assertTrue(notifs.stream().anyMatch(n -> "GROUP_OVERRUN".equals(n.getNotificationType())));
    }

    // ── 13. Enqueue during processing race protection ──────────────────────────────
    @Test
    @DisplayName("13. Mutation enqueued while worker is PROCESSING is guaranteed subsequent evaluation")
    void test13_EnqueueDuringProcessing_TriggersSubsequentEvaluation() {
        UserEntity owner = createTestUser("Owner 13", "owner13@test.vn");
        CategoryEntity cat = createTestCategory("Dining 13", null);

        TripEntity trip = createTestTrip(owner.getId(), "Trip 13", 10_000_000L);
        Integer groupBudgetId = trip.getGroupBudgetId();

        // Step 1: Initial mutation (spending 4,000,000 < limit 10,000,000)
        createTestTx(owner.getId(), cat.getId(), 4_000_000L, trip.getId());
        inTx(() -> groupEnqueueService.enqueue(groupBudgetId));

        // Step 2: Worker claims job
        List<ClaimedGroupJob> claimed = groupLeaseService.claimPendingJobs(1, Duration.ofSeconds(30), 3);
        assertEquals(1, claimed.size());
        ClaimedGroupJob job = claimed.get(0);
        assertEquals(1, job.requestedVersion());

        // Step 3: Worker begins evaluation (spending = 4,000,000 -> no breach)
        inTx(() -> groupEvaluationService.evaluateGroupBudget(job.groupBudgetId()));
        assertEquals(0, notificationRepository.count());

        // Step 4: Financial mutation occurs while job is PROCESSING (adds 7,000,000, total = 11,000,000 > 10,000,000)
        createTestTx(owner.getId(), cat.getId(), 7_000_000L, trip.getId());
        inTx(() -> groupEnqueueService.enqueue(groupBudgetId));

        // Verify job in DB now has requestedVersion = 2 while original worker holds requestedVersion = 1
        GroupAlertEvaluationJobEntity inFlight = groupAlertEvaluationJobRepository.findByGroupBudgetId(groupBudgetId).orElseThrow();
        assertEquals(2, inFlight.getRequestedVersion());
        assertEquals(0, inFlight.getProcessedVersion());

        // Step 5: Original worker completes and acknowledges with claimed requestedVersion = 1
        boolean acknowledged = groupLeaseService.acknowledgeSuccess(job.id(), job.requestedVersion(), job.lockedUntil());
        assertTrue(acknowledged, "Original worker acknowledgment should succeed under valid lease");

        // Verify DB state: because requestedVersion (2) > evaluatedVersion (1), job remains/resets to PENDING
        GroupAlertEvaluationJobEntity postAck = groupAlertEvaluationJobRepository.findByGroupBudgetId(groupBudgetId).orElseThrow();
        assertEquals("PENDING", postAck.getStatus(), "Job must remain PENDING because requested_version > evaluatedVersion");
        assertEquals(1, postAck.getProcessedVersion());
        assertEquals(2, postAck.getRequestedVersion());
        assertNull(postAck.getLockedUntil());
        assertNotNull(postAck.getAvailableAt());

        // Step 6: Subsequent worker execution processes the pending mutation
        int secondBatch = groupWorkerService.processNextBatch();
        assertEquals(1, secondBatch, "Subsequent worker must claim and process the pending mutation");

        // Step 7: Verify final state and breach notification generated
        GroupAlertEvaluationJobEntity finalJob = groupAlertEvaluationJobRepository.findByGroupBudgetId(groupBudgetId).orElseThrow();
        assertEquals("COMPLETED", finalJob.getStatus());
        assertEquals(2, finalJob.getProcessedVersion());
        assertEquals(2, finalJob.getRequestedVersion());

        List<NotificationEntity> notifs = notificationRepository.findAll();
        assertEquals(1, notifs.size(), "Mutation must not be omitted: breach notification must be generated");
        assertEquals(11_000_000L, notifs.get(0).getObservedAmount());
        assertEquals("GROUP_OVERRUN", notifs.get(0).getNotificationType());
    }

    // ── 14. Moving transaction between groups reevaluates both groups ─────────────
    @Test
    @DisplayName("14. Moving transaction between groups reevaluates both source and target group budgets")
    void test14_MovingTransactionBetweenTrips_ReevaluatesBothGroups() {
        UserEntity owner = createTestUser("Move Owner", "moveowner@test.vn");
        CategoryEntity cat = createTestCategory("Dining Move", null);

        TripEntity tripA = createTestTrip(owner.getId(), "Trip A", 10_000_000L);
        TripEntity tripB = createTestTrip(owner.getId(), "Trip B", 10_000_000L);

        // Transaction attached to Trip A with 12M (breaches Trip A)
        TransactionEntity tx = new TransactionEntity(owner.getId(), cat.getId(), 12_000_000L, LocalDateTime.now(), "Initial Move Tx", "MANUAL", tripA.getId());
        tx.setGroupBudgetId(tripA.getGroupBudgetId());
        TransactionEntity savedTx = inTx(() -> transactionService.createTransaction(tx));

        // Evaluate Trip A: breach notification created
        int p1 = groupWorkerService.processNextBatch();
        assertEquals(1, p1);
        BudgetAlertStateEntity stateA = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                owner.getId(), "group:" + tripA.getGroupBudgetId(), "OVERRUN").orElseThrow();
        assertTrue(stateA.getIsBreached());
        assertEquals(1, notificationRepository.count());

        // Move transaction from Trip A to Trip B via attachTransaction
        inTx(() -> tripService.attachTransaction(tripB.getId(), savedTx.getId(), owner.getId()));

        // Both Trip A and Trip B must be PENDING for evaluation
        GroupAlertEvaluationJobEntity jobA = groupAlertEvaluationJobRepository.findByGroupBudgetId(tripA.getGroupBudgetId()).orElseThrow();
        GroupAlertEvaluationJobEntity jobB = groupAlertEvaluationJobRepository.findByGroupBudgetId(tripB.getGroupBudgetId()).orElseThrow();
        assertEquals("PENDING", jobA.getStatus());
        assertEquals("PENDING", jobB.getStatus());

        // Worker processes both jobs
        int p2 = groupWorkerService.processNextBatch();
        assertEquals(2, p2);

        // Verification:
        // Trip A spending dropped to 0 -> state A RECOVERED!
        BudgetAlertStateEntity stateARecovered = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                owner.getId(), "group:" + tripA.getGroupBudgetId(), "OVERRUN").orElseThrow();
        assertFalse(stateARecovered.getIsBreached(), "Trip A should recover after transaction moved away");
        assertNotNull(stateARecovered.getRecoveredAt());

        // Trip B spending is 12M > 10M -> state B BREACHED, notification sent for Trip B!
        BudgetAlertStateEntity stateB = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                owner.getId(), "group:" + tripB.getGroupBudgetId(), "OVERRUN").orElseThrow();
        assertTrue(stateB.getIsBreached(), "Trip B should breach after transaction moved in");
        assertEquals(2, notificationRepository.count());
    }

    // ── 15. Rolled back mutation does not commit evaluation job ───────────────────
    @Test
    @DisplayName("15. Rolled-back financial mutation does not produce committed evaluation job")
    void test15_RolledBackMutation_DoesNotCommitEvaluationJob() {
        UserEntity owner = createTestUser("Rollback User", "rollback@test.vn");
        TripEntity trip = createTestTrip(owner.getId(), "Rollback Trip", 10_000_000L);

        int groupBudgetId = trip.getGroupBudgetId();
        assertTrue(groupAlertEvaluationJobRepository.findByGroupBudgetId(groupBudgetId).isEmpty());

        // Attempt invalid transaction creation that throws inside transaction (unauthorized category)
        UserEntity otherUser = createTestUser("Other User 15", "other15@test.vn");
        CategoryEntity privateCat = createTestCategory("Private Cat 15", otherUser.getId());

        assertThrows(SecurityException.class, () -> inTx(() -> {
            TransactionEntity invalidTx = new TransactionEntity(owner.getId(), privateCat.getId(), 5_000_000L, LocalDateTime.now(), "Fail Tx", "MANUAL", trip.getId());
            invalidTx.setGroupBudgetId(trip.getGroupBudgetId());
            transactionService.createTransaction(invalidTx);
        }));

        // Evaluation job must NOT exist in DB because transaction was rolled back
        assertTrue(groupAlertEvaluationJobRepository.findByGroupBudgetId(groupBudgetId).isEmpty(),
                "Rolled-back mutation must not leave behind committed evaluation job");
    }

    // ── 16. Transaction category change triggers category limit breach and recovery ──
    @Test
    @DisplayName("16. Transaction category change triggers category limit breach and recovery")
    void test16_TransactionCategoryChange_TriggersCategoryLimitBreachAndRecovery() {
        UserEntity owner = createTestUser("Cat Owner", "catowner@test.vn");
        CategoryEntity catDining = createTestCategory("Dining Cat", null);
        CategoryEntity catTransport = createTestCategory("Transport Cat", null);

        TripEntity trip = createTestTrip(owner.getId(), "Cat Trip", 50_000_000L);
        Integer groupBudgetId = trip.getGroupBudgetId();

        // Configure category limit on Dining: 5,000,000
        inTx(() -> tripService.setGroupCategoryLimit(trip.getId(), owner.getId(), catDining.getId(), 5_000_000L));

        // Create transaction of 6,000,000 in Transport category (Dining is not breached)
        TransactionEntity tx = new TransactionEntity(owner.getId(), catTransport.getId(), 6_000_000L, LocalDateTime.now(), "Transport Tx", "MANUAL", trip.getId());
        tx.setGroupBudgetId(trip.getGroupBudgetId());
        TransactionEntity savedTx = inTx(() -> transactionService.createTransaction(tx));

        // Process batch: no breach for dining
        groupWorkerService.processNextBatch();
        assertTrue(budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                owner.getId(), "group:" + groupBudgetId + ":cat:" + catDining.getId(), "OVERRUN").isEmpty());

        // Update transaction category to Dining (now 6M > 5M -> breaches Dining category limit)
        TransactionEntity update = new TransactionEntity();
        update.setCategoryId(catDining.getId());
        inTx(() -> transactionService.updateTransaction(savedTx.getId(), update));

        // Process batch: dining category limit breached!
        groupWorkerService.processNextBatch();
        BudgetAlertStateEntity diningState = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                owner.getId(), "group:" + groupBudgetId + ":cat:" + catDining.getId(), "OVERRUN").orElseThrow();
        assertTrue(diningState.getIsBreached());
        assertEquals("GROUP_CATEGORY", diningState.getScopeType());
        assertEquals(1, notificationRepository.count());

        // Change category back to Transport (Dining spending drops to 0 -> recovers!)
        TransactionEntity revert = new TransactionEntity();
        revert.setCategoryId(catTransport.getId());
        inTx(() -> transactionService.updateTransaction(savedTx.getId(), revert));

        // Process batch: dining category limit recovered!
        groupWorkerService.processNextBatch();
        BudgetAlertStateEntity recoveredDiningState = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                owner.getId(), "group:" + groupBudgetId + ":cat:" + catDining.getId(), "OVERRUN").orElseThrow();
        assertFalse(recoveredDiningState.getIsBreached(), "Category alert state must recover when spending drops");
        assertNotNull(recoveredDiningState.getRecoveredAt());
    }

    // ── 17. Member lifecycle: add member enqueues and notifies newly added member ──
    @Test
    @DisplayName("17. Member lifecycle: adding active member evaluates active breach for new member without duplicating owner")
    void test17_MemberLifecycle_AddMemberEnqueuesAndNotifiesNewMember() {
        UserEntity owner = createTestUser("Owner 17", "owner17@test.vn");
        UserEntity alice = createTestUser("Alice 17", "alice17@test.vn");
        CategoryEntity cat = createTestCategory("Dining 17", null);

        TripEntity trip = createTestTrip(owner.getId(), "Trip 17", 10_000_000L);
        Integer groupBudgetId = trip.getGroupBudgetId();

        // 12M transaction breaches 10M limit
        TransactionEntity tx = new TransactionEntity(owner.getId(), cat.getId(), 12_000_000L, LocalDateTime.now(), "Overrun Tx", "MANUAL", trip.getId());
        tx.setGroupBudgetId(trip.getGroupBudgetId());
        inTx(() -> transactionService.createTransaction(tx));

        // Process batch: owner receives 1 notification
        groupWorkerService.processNextBatch();
        assertEquals(1, notificationRepository.count());
        assertEquals(owner.getId(), notificationRepository.findAll().get(0).getUserId());

        // Now add Alice to the trip
        inTx(() -> tripService.addMember(trip.getId(), owner.getId(), alice.getId()));

        // Verify group alert evaluation job was enqueued (PENDING)
        GroupAlertEvaluationJobEntity job = groupAlertEvaluationJobRepository.findByGroupBudgetId(groupBudgetId).orElseThrow();
        assertEquals("PENDING", job.getStatus());

        // Process batch
        groupWorkerService.processNextBatch();

        // Alice receives her notification for the active breach!
        // Owner DOES NOT receive duplicate notification (idempotency preserved)!
        List<NotificationEntity> allNotifs = notificationRepository.findAll();
        assertEquals(2, allNotifs.size(), "Total notifications should be exactly 2 (1 for owner, 1 for Alice)");
        assertTrue(allNotifs.stream().anyMatch(n -> n.getUserId().equals(alice.getId())), "Alice must receive breach notification");
        assertTrue(allNotifs.stream().anyMatch(n -> n.getUserId().equals(owner.getId())), "Owner notification must be preserved");

        // Alice's alert state exists and is breached
        BudgetAlertStateEntity aliceState = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                alice.getId(), "group:" + groupBudgetId, "OVERRUN").orElseThrow();
        assertTrue(aliceState.getIsBreached());
    }
}

