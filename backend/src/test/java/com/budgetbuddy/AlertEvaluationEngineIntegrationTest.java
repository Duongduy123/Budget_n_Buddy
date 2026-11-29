package com.budgetbuddy;

import com.budgetbuddy.alert.AlertEvaluationJobEntity;
import com.budgetbuddy.budget.BudgetAlertStateEntity;
import com.budgetbuddy.budget.BudgetCategoryLimitEntity;
import com.budgetbuddy.budget.BudgetCategoryLimitId;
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
import com.budgetbuddy.budget.BudgetCategoryLimitRepository;
import com.budgetbuddy.budget.BudgetRepository;
import com.budgetbuddy.category.CategoryRepository;
import com.budgetbuddy.notification.NotificationRepository;
import com.budgetbuddy.transaction.TransactionRepository;
import com.budgetbuddy.auth.UserRepository;
import com.budgetbuddy.alert.AlertDecision;
import com.budgetbuddy.alert.AlertEvaluationPolicy;
import com.budgetbuddy.alert.AlertEvaluationResult;
import com.budgetbuddy.alert.AlertEvaluationService;
import com.budgetbuddy.alert.ThresholdAlertEvaluationPolicy;
import jakarta.persistence.EntityManager;
import jakarta.persistence.EntityManagerFactory;
import org.hibernate.cfg.AvailableSettings;
import org.hibernate.cfg.Configuration;
import org.junit.jupiter.api.*;
import org.springframework.data.jpa.repository.support.JpaRepositoryFactory;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.*;
import java.util.concurrent.*;
import java.util.function.Supplier;

import static org.junit.jupiter.api.Assertions.*;

/**
 * Focused PostgreSQL 16 Integration Tests for Slice 4C:
 * Alert Evaluation Engine for personal monthly budgets and category limits.
 *
 * Runs strictly against isolated "budgetbuddy_testdb" on port 5432 with Hibernate ddl-auto=validate.
 *
 * Covers all required scenarios:
 * 1. Correct monthly total spending
 * 2. Correct category-specific spending
 * 3. Isolation between users
 * 4. Isolation between calendar months
 * 5. Boundary timestamps [startOfMonth, startOfNextMonth)
 * 6. No alerts for inapplicable scopes (no budget or unbudgeted categories)
 * 7. First breach creates episode 1 and pending notification
 * 8. Repeated breach preserves episode 1 without duplicate notification
 * 9. Recovery clears breached state and sets recovered_at
 * 10. Subsequent breach creates episode 2 and notification for episode 2
 * 11. Exactly one notification per episode (unique constraint aligned)
 * 12. No duplicate notification on repeated evaluation
 * 13. Category scope identity remains deterministic and stable
 * 14. Valid Long monetary snapshots in notification record
 * 15. Failure rolls back alert-state and notification changes atomically
 * 16. Concurrent evaluation does not create duplicate episodes
 * 17. Underlying financial transactions and budgets remain unmodified
 * 18. Actual overrun produces alert_type OVERRUN
 * 19. Actual overrun notification matches actual-alert semantics (forecast_amount == null)
 * 20. Forecast remains a distinct alert type with separate state and notification
 * 21. No forecast formula invented or executed by default
 * 22. Deleting an active category limit recovers the old state
 * 23. Removing a category limit does not create a new notification
 * 24. Inapplicable total budget scope (totalLimit == null) recovers breached state
 */
public class AlertEvaluationEngineIntegrationTest {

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

    private AlertEvaluationService evaluationService;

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

        evaluationService = new AlertEvaluationService(
                budgetRepository,
                budgetCategoryLimitRepository,
                transactionRepository,
                budgetAlertStateRepository,
                notificationRepository,
                new ThresholdAlertEvaluationPolicy()
        );

        // Clean tables before each test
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
        inTx(() -> {
            action.run();
            return null;
        });
    }

    private UserEntity createTestUser(String name, String email) {
        return inTx(() -> {
            UserEntity user = new UserEntity(name, email, "hash");
            em.persist(user);
            em.flush();
            return user;
        });
    }

    private CategoryEntity createTestCategory(String name, Integer userId) {
        return inTx(() -> {
            CategoryEntity cat = new CategoryEntity(userId, name, true);
            em.persist(cat);
            em.flush();
            return cat;
        });
    }

    private BudgetEntity createTestBudget(Integer userId, LocalDate month, Long totalLimit) {
        return inTx(() -> {
            BudgetEntity b = new BudgetEntity(userId, month, totalLimit);
            em.persist(b);
            em.flush();
            return b;
        });
    }

    private BudgetCategoryLimitEntity addCategoryLimit(Integer budgetId, Integer categoryId, Long limit) {
        return inTx(() -> {
            BudgetCategoryLimitEntity l = new BudgetCategoryLimitEntity(budgetId, categoryId, limit);
            em.persist(l);
            em.flush();
            return l;
        });
    }

    private TransactionEntity createTestTx(Integer userId, Integer categoryId, Long amount, LocalDateTime date) {
        return inTx(() -> {
            TransactionEntity tx = new TransactionEntity(userId, categoryId, amount, date);
            em.persist(tx);
            em.flush();
            return tx;
        });
    }

    // ── 1. Correct monthly total spending ──────────────────────────────────────
    @Test
    @DisplayName("1. Correct monthly total spending aggregates all transactions in evaluated month")
    void test1_CorrectMonthlyTotalSpending() {
        UserEntity user = createTestUser("User 1", "user1@test.vn");
        CategoryEntity catA = createTestCategory("Ăn uống", null);
        CategoryEntity catB = createTestCategory("Đi lại", null);

        LocalDate month = LocalDate.of(2026, 11, 1);
        BudgetEntity budget = createTestBudget(user.getId(), month, 10_000_000L);

        // Three transactions in November totaling 6,500,000 VND
        createTestTx(user.getId(), catA.getId(), 2_000_000L, LocalDateTime.of(2026, 11, 5, 10, 0));
        createTestTx(user.getId(), catB.getId(), 1_500_000L, LocalDateTime.of(2026, 11, 15, 12, 0));
        createTestTx(user.getId(), catA.getId(), 3_000_000L, LocalDateTime.of(2026, 11, 25, 18, 0));

        AlertEvaluationResult result = inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month));

        assertTrue(result.isBudgetFound());
        assertEquals(1, result.getEvaluatedScopesCount());
        assertEquals(0, result.getBreachedScopesCount(), "6.5M is below 10M limit, should be safe");

        BudgetAlertStateEntity state = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "OVERRUN").orElseThrow();
        assertFalse(state.getIsBreached());
        assertEquals(0, state.getBreachEpisode());

        // Default evaluation must not create a FORECAST_OVERRUN alert state
        assertFalse(budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "FORECAST_OVERRUN").isPresent());
    }

    // ── 2. Correct category-specific spending ──────────────────────────────────
    @Test
    @DisplayName("2. Correct category-specific spending isolates spending to matching category")
    void test2_CorrectCategorySpecificSpending() {
        UserEntity user = createTestUser("User 2", "user2@test.vn");
        CategoryEntity dining = createTestCategory("Dining", null);
        CategoryEntity shopping = createTestCategory("Shopping", null);

        LocalDate month = LocalDate.of(2026, 11, 1);
        BudgetEntity budget = createTestBudget(user.getId(), month, 20_000_000L);
        addCategoryLimit(budget.getId(), dining.getId(), 5_000_000L);
        addCategoryLimit(budget.getId(), shopping.getId(), 8_000_000L);

        // Dining: 5,500,000 VND (> 5M limit -> breach)
        createTestTx(user.getId(), dining.getId(), 3_000_000L, LocalDateTime.of(2026, 11, 4, 12, 0));
        createTestTx(user.getId(), dining.getId(), 2_500_000L, LocalDateTime.of(2026, 11, 10, 19, 0));

        // Shopping: 4,000,000 VND (< 8M limit -> safe)
        createTestTx(user.getId(), shopping.getId(), 4_000_000L, LocalDateTime.of(2026, 11, 8, 14, 0));

        AlertEvaluationResult result = inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month));

        assertEquals(3, result.getEvaluatedScopesCount(), "1 total budget + 2 category limits");
        assertEquals(1, result.getBreachedScopesCount(), "Only dining category should breach");
        assertEquals(1, result.getNewEpisodesCount(), "Exactly 1 notification for dining breach");

        // Verify dining alert state has alert_type = OVERRUN
        String diningKey = "budget:" + budget.getId() + ":cat:" + dining.getId();
        BudgetAlertStateEntity diningState = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), diningKey, "OVERRUN").orElseThrow();
        assertTrue(diningState.getIsBreached());
        assertEquals(1, diningState.getBreachEpisode());

        // Verify shopping alert state has alert_type = OVERRUN
        String shoppingKey = "budget:" + budget.getId() + ":cat:" + shopping.getId();
        BudgetAlertStateEntity shoppingState = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), shoppingKey, "OVERRUN").orElseThrow();
        assertFalse(shoppingState.getIsBreached());
    }

    // ── 3. Isolation between users ─────────────────────────────────────────────
    @Test
    @DisplayName("3. Isolation between users: User B spending never affects User A")
    void test3_IsolationBetweenUsers() {
        UserEntity userA = createTestUser("User 3A", "user3a@test.vn");
        UserEntity userB = createTestUser("User 3B", "user3b@test.vn");
        CategoryEntity cat = createTestCategory("General", null);

        LocalDate month = LocalDate.of(2026, 11, 1);
        BudgetEntity budgetA = createTestBudget(userA.getId(), month, 5_000_000L);
        BudgetEntity budgetB = createTestBudget(userB.getId(), month, 5_000_000L);

        // User B spends 10,000,000 VND (breach for B)
        createTestTx(userB.getId(), cat.getId(), 10_000_000L, LocalDateTime.of(2026, 11, 10, 10, 0));

        // User A spends 1,000,000 VND (safe for A)
        createTestTx(userA.getId(), cat.getId(), 1_000_000L, LocalDateTime.of(2026, 11, 12, 10, 0));

        AlertEvaluationResult resA = inTx(() -> evaluationService.evaluateUserMonth(userA.getId(), month));
        assertEquals(0, resA.getBreachedScopesCount());
        assertEquals(0, resA.getNewEpisodesCount());

        AlertEvaluationResult resB = inTx(() -> evaluationService.evaluateUserMonth(userB.getId(), month));
        assertEquals(1, resB.getBreachedScopesCount());
        assertEquals(1, resB.getNewEpisodesCount());
    }

    // ── 4. Isolation between calendar months ───────────────────────────────────
    @Test
    @DisplayName("4. Isolation between calendar months: October transactions do not affect November")
    void test4_IsolationBetweenMonths() {
        UserEntity user = createTestUser("User 4", "user4@test.vn");
        CategoryEntity cat = createTestCategory("General 4", null);

        LocalDate nov = LocalDate.of(2026, 11, 1);
        BudgetEntity budgetNov = createTestBudget(user.getId(), nov, 5_000_000L);

        // Heavy spending in October (8,000,000 VND)
        createTestTx(user.getId(), cat.getId(), 8_000_000L, LocalDateTime.of(2026, 10, 25, 10, 0));

        // Light spending in November (2,000,000 VND)
        createTestTx(user.getId(), cat.getId(), 2_000_000L, LocalDateTime.of(2026, 11, 5, 10, 0));

        AlertEvaluationResult resNov = inTx(() -> evaluationService.evaluateUserMonth(user.getId(), nov));
        assertEquals(0, resNov.getBreachedScopesCount(), "November should not breach from October spending");
    }

    // ── 5. Boundary timestamps [startOfMonth, startOfNextMonth) ────────────────
    @Test
    @DisplayName("5. Boundary timestamps: exact start of month is included, exact start of next month is excluded")
    void test5_BoundaryTimestampsHalfOpen() {
        UserEntity user = createTestUser("User 5", "user5@test.vn");
        CategoryEntity cat = createTestCategory("General 5", null);

        LocalDate nov = LocalDate.of(2026, 11, 1);
        BudgetEntity budget = createTestBudget(user.getId(), nov, 10_000_000L);

        // 1. Exactly at start of November (2026-11-01T00:00:00) -> INCLUDED
        createTestTx(user.getId(), cat.getId(), 4_000_000L, LocalDateTime.of(2026, 11, 1, 0, 0, 0));

        // 2. Exactly at last second of November (2026-11-30T23:59:59) -> INCLUDED
        createTestTx(user.getId(), cat.getId(), 5_000_000L, LocalDateTime.of(2026, 11, 30, 23, 59, 59));

        // Total inside November = 9,000,000 VND (< 10M, safe)
        AlertEvaluationResult res1 = inTx(() -> evaluationService.evaluateUserMonth(user.getId(), nov));
        assertEquals(0, res1.getBreachedScopesCount());

        // 3. Exactly at start of December (2026-12-01T00:00:00) -> EXCLUDED from November
        createTestTx(user.getId(), cat.getId(), 2_000_000L, LocalDateTime.of(2026, 12, 1, 0, 0, 0));

        AlertEvaluationResult res2 = inTx(() -> evaluationService.evaluateUserMonth(user.getId(), nov));
        assertEquals(0, res2.getBreachedScopesCount(), "Dec 1 00:00:00 must be excluded, total remains 9M");

        // 4. One microsecond inside November -> triggers breach (9M + 1.5M = 10.5M >= 10M)
        createTestTx(user.getId(), cat.getId(), 1_500_000L, LocalDateTime.of(2026, 11, 15, 12, 0));
        AlertEvaluationResult res3 = inTx(() -> evaluationService.evaluateUserMonth(user.getId(), nov));
        assertEquals(1, res3.getBreachedScopesCount());
    }

    // ── 6. No alerts for inapplicable scopes ───────────────────────────────────
    @Test
    @DisplayName("6. Inapplicable scopes: user with no budget or transactions in unbudgeted categories emit no alerts")
    void test6_NoAlertsForInapplicableScopes() {
        UserEntity user = createTestUser("User 6", "user6@test.vn");
        CategoryEntity unbudgetedCat = createTestCategory("Unbudgeted", null);

        LocalDate nov = LocalDate.of(2026, 11, 1);

        // A. User has no budget row at all
        createTestTx(user.getId(), unbudgetedCat.getId(), 5_000_000L, LocalDateTime.of(2026, 11, 10, 10, 0));
        AlertEvaluationResult resNoBudget = inTx(() -> evaluationService.evaluateUserMonth(user.getId(), nov));
        assertFalse(resNoBudget.isBudgetFound());
        assertEquals(0, resNoBudget.getEvaluatedScopesCount());
        assertEquals(0, resNoBudget.getGeneratedNotifications().size());

        // B. User creates budget with NO category limits
        BudgetEntity budget = createTestBudget(user.getId(), nov, 10_000_000L);
        AlertEvaluationResult resWithBudget = inTx(() -> evaluationService.evaluateUserMonth(user.getId(), nov));
        assertTrue(resWithBudget.isBudgetFound());
        assertEquals(1, resWithBudget.getEvaluatedScopesCount(), "Only BUDGET scope evaluated, no category scopes");
    }

    // ── 7. First breach creates episode 1 ──────────────────────────────────────
    @Test
    @DisplayName("7. First breach transitions unbreached to breached: breach_episode = 1, alert_type = OVERRUN, persists PENDING notification")
    void test7_FirstBreachCreatesEpisode1() {
        UserEntity user = createTestUser("User 7", "user7@test.vn");
        CategoryEntity cat = createTestCategory("General 7", null);

        LocalDate month = LocalDate.of(2026, 11, 1);
        BudgetEntity budget = createTestBudget(user.getId(), month, 5_000_000L);

        createTestTx(user.getId(), cat.getId(), 6_000_000L, LocalDateTime.of(2026, 11, 10, 15, 0));
        LocalDateTime evalTime = LocalDateTime.of(2026, 11, 10, 23, 59, 0);

        AlertEvaluationResult result = inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month, evalTime));

        assertEquals(1, result.getBreachedScopesCount());
        assertEquals(1, result.getNewEpisodesCount());

        BudgetAlertStateEntity state = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "OVERRUN").orElseThrow();
        assertTrue(state.getIsBreached());
        assertEquals(1, state.getBreachEpisode());
        assertEquals(evalTime, state.getBreachedSince());
        assertEquals(evalTime, state.getLastEvaluatedAt());
        assertNull(state.getRecoveredAt());

        // Notification persisted with alert_state_id and actual overrun details
        NotificationEntity notification = notificationRepository.findByAlertStateIdAndBreachEpisode(
                state.getId(), 1).orElseThrow();
        assertEquals(user.getId(), notification.getUserId());
        assertEquals(state.getId(), notification.getAlertStateId());
        assertEquals("BUDGET_OVERRUN", notification.getNotificationType());
        assertEquals("PENDING", notification.getStatus());
        assertEquals("PUSH", notification.getChannel());
        assertEquals(0, notification.getAttemptCount());
        assertEquals(5, notification.getMaxAttempts());
        assertEquals(6_000_000L, notification.getObservedAmount());
        assertEquals(5_000_000L, notification.getThresholdAmount());
        assertNull(notification.getForecastAmount(), "Actual overrun must have null forecast_amount");
    }

    // ── 8. Repeated breach does not increment episode ──────────────────────────
    @Test
    @DisplayName("8. Repeated breach retains breach_episode and creates no duplicate notification")
    void test8_RepeatedBreachDoesNotIncrementEpisode() {
        UserEntity user = createTestUser("User 8", "user8@test.vn");
        CategoryEntity cat = createTestCategory("General 8", null);

        LocalDate month = LocalDate.of(2026, 11, 1);
        BudgetEntity budget = createTestBudget(user.getId(), month, 5_000_000L);

        // Breach day 1
        createTestTx(user.getId(), cat.getId(), 6_000_000L, LocalDateTime.of(2026, 11, 10, 15, 0));
        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month));

        // Additional spending on day 2 (remains breached)
        createTestTx(user.getId(), cat.getId(), 1_000_000L, LocalDateTime.of(2026, 11, 11, 10, 0));
        AlertEvaluationResult resDay2 = inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month));

        assertEquals(1, resDay2.getBreachedScopesCount());
        assertEquals(0, resDay2.getNewEpisodesCount(), "Must NOT generate duplicate notification for existing breach");

        BudgetAlertStateEntity state = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "OVERRUN").orElseThrow();
        assertEquals(1, state.getBreachEpisode(), "Episode must remain 1");
        assertTrue(state.getIsBreached());

        // Exactly one notification exists in total
        List<NotificationEntity> notifs = notificationRepository.findByUserIdOrderByCreatedAtDesc(user.getId());
        assertEquals(1, notifs.size());
    }

    // ── 9. Recovery clears breached state ──────────────────────────────────────
    @Test
    @DisplayName("9. Recovery: spending below limit marks is_breached = false and sets recovered_at")
    void test9_RecoveryClearsBreachedState() {
        UserEntity user = createTestUser("User 9", "user9@test.vn");
        CategoryEntity cat = createTestCategory("General 9", null);

        LocalDate month = LocalDate.of(2026, 11, 1);
        BudgetEntity budget = createTestBudget(user.getId(), month, 5_000_000L);

        // Breach
        TransactionEntity tx = createTestTx(user.getId(), cat.getId(), 6_000_000L, LocalDateTime.of(2026, 11, 10, 15, 0));
        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month));

        // Transaction is deleted or refunded -> spending drops to 0
        inTx(() -> {
            em.remove(em.find(TransactionEntity.class, tx.getId()));
            em.flush();
        });

        LocalDateTime recoveryTime = LocalDateTime.of(2026, 11, 12, 10, 0);
        AlertEvaluationResult recoveryRes = inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month, recoveryTime));

        assertEquals(0, recoveryRes.getBreachedScopesCount());
        assertEquals(0, recoveryRes.getNewEpisodesCount());

        BudgetAlertStateEntity state = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "OVERRUN").orElseThrow();
        assertFalse(state.getIsBreached(), "Must be recovered");
        assertEquals(recoveryTime, state.getRecoveredAt());
        assertEquals(1, state.getBreachEpisode(), "Preserves previous episode count");
    }

    // ── 10. Subsequent breach creates next episode ─────────────────────────────
    @Test
    @DisplayName("10. Subsequent breach creates episode 2 and generates notification for episode 2")
    void test10_SubsequentBreachCreatesNextEpisode() {
        UserEntity user = createTestUser("User 10", "user10@test.vn");
        CategoryEntity cat = createTestCategory("General 10", null);

        LocalDate month = LocalDate.of(2026, 11, 1);
        BudgetEntity budget = createTestBudget(user.getId(), month, 5_000_000L);

        // 1. Episode 1 breach
        createTestTx(user.getId(), cat.getId(), 6_000_000L, LocalDateTime.of(2026, 11, 5, 12, 0));
        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month));

        // 2. Recovery (user increases budget limit to 10M)
        inTx(() -> {
            BudgetEntity b = em.find(BudgetEntity.class, budget.getId());
            b.setTotalLimit(10_000_000L);
            em.merge(b);
            em.flush();
        });
        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month));

        BudgetAlertStateEntity recoveredState = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "OVERRUN").orElseThrow();
        assertFalse(recoveredState.getIsBreached());
        assertEquals(1, recoveredState.getBreachEpisode());

        // 3. Subsequent breach (new spending reaches 12,000,000 VND > 10M)
        createTestTx(user.getId(), cat.getId(), 6_000_000L, LocalDateTime.of(2026, 11, 20, 14, 0));
        AlertEvaluationResult res2 = inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month));

        assertEquals(1, res2.getBreachedScopesCount());
        assertEquals(1, res2.getNewEpisodesCount());

        BudgetAlertStateEntity rebreachedState = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "OVERRUN").orElseThrow();
        assertTrue(rebreachedState.getIsBreached());
        assertEquals(2, rebreachedState.getBreachEpisode(), "Must increment to episode 2");
        assertNull(rebreachedState.getRecoveredAt());

        // Notifications exist for episode 1 and episode 2
        NotificationEntity notifEp1 = notificationRepository.findByAlertStateIdAndBreachEpisode(
                rebreachedState.getId(), 1).orElseThrow();
        NotificationEntity notifEp2 = notificationRepository.findByAlertStateIdAndBreachEpisode(
                rebreachedState.getId(), 2).orElseThrow();
        assertNotNull(notifEp1);
        assertNotNull(notifEp2);
        assertEquals(2, notifEp2.getBreachEpisode());
    }

    // ── 11. Exactly one notification per episode ───────────────────────────────
    @Test
    @DisplayName("11. Database constraint uq_notifications_state_episode enforces exactly one notification per episode")
    void test11_ExactlyOneNotificationPerEpisode() {
        UserEntity user = createTestUser("User 11", "user11@test.vn");
        CategoryEntity cat = createTestCategory("General 11", null);

        LocalDate month = LocalDate.of(2026, 11, 1);
        BudgetEntity budget = createTestBudget(user.getId(), month, 5_000_000L);
        createTestTx(user.getId(), cat.getId(), 7_000_000L, LocalDateTime.of(2026, 11, 10, 10, 0));

        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month));

        BudgetAlertStateEntity state = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "OVERRUN").orElseThrow();

        // Attempting to manually persist duplicate notification for episode 1 must throw
        assertThrows(Exception.class, () -> {
            inTx(() -> {
                NotificationEntity dupe = new NotificationEntity(
                        user.getId(), state.getId(), 1, "BUDGET_OVERRUN", "Dupe", "Dupe message"
                );
                em.persist(dupe);
                em.flush();
            });
        });
    }

    // ── 12. No duplicate notification on repeated evaluation ───────────────────
    @Test
    @DisplayName("12. Repeated evaluations (e.g. 5 times consecutively) produce zero duplicate notifications")
    void test12_NoDuplicateNotificationOnRepeatedEvaluation() {
        UserEntity user = createTestUser("User 12", "user12@test.vn");
        CategoryEntity cat = createTestCategory("General 12", null);

        LocalDate month = LocalDate.of(2026, 11, 1);
        createTestBudget(user.getId(), month, 5_000_000L);
        createTestTx(user.getId(), cat.getId(), 7_000_000L, LocalDateTime.of(2026, 11, 10, 10, 0));

        // Evaluate 5 times consecutively
        for (int i = 0; i < 5; i++) {
            inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month));
        }

        List<NotificationEntity> notifications = notificationRepository.findByUserIdOrderByCreatedAtDesc(user.getId());
        assertEquals(1, notifications.size(), "Must have exactly 1 notification after 5 evaluations");
    }

    // ── 13. Category scope identity remains stable ─────────────────────────────
    @Test
    @DisplayName("13. Scope keys are deterministic: budget:{budgetId} and budget:{budgetId}:cat:{catId}")
    void test13_ScopeIdentityRemainsStable() {
        UserEntity user = createTestUser("User 13", "user13@test.vn");
        CategoryEntity cat = createTestCategory("Dining 13", null);

        LocalDate month = LocalDate.of(2026, 11, 1);
        BudgetEntity budget = createTestBudget(user.getId(), month, 10_000_000L);
        addCategoryLimit(budget.getId(), cat.getId(), 3_000_000L);

        createTestTx(user.getId(), cat.getId(), 4_000_000L, LocalDateTime.of(2026, 11, 10, 10, 0));

        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month));

        String expectedBudgetKey = "budget:" + budget.getId();
        String expectedCatKey = "budget:" + budget.getId() + ":cat:" + cat.getId();

        assertTrue(budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), expectedBudgetKey, "OVERRUN").isPresent());
        assertTrue(budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), expectedCatKey, "OVERRUN").isPresent());
    }

    // ── 14. Valid Long monetary snapshots ──────────────────────────────────────
    @Test
    @DisplayName("14. Notifications record accurate Long VND monetary snapshots and forecast amounts")
    void test14_ValidMonetarySnapshots() {
        UserEntity user = createTestUser("User 14", "user14@test.vn");
        CategoryEntity cat = createTestCategory("General 14", null);

        LocalDate month = LocalDate.of(2026, 11, 1);
        BudgetEntity budget = createTestBudget(user.getId(), month, 8_000_000L);

        // Test with custom policy providing forecast amount
        AlertEvaluationPolicy forecastPolicy = (scopeType, scopeKey, budgetId, categoryId, spent, limit, bMonth, evalTime) -> {
            long projected = spent * 2;
            return List.of(
                    AlertDecision.safe("OVERRUN", spent, limit),
                    AlertDecision.breach(
                            "FORECAST_OVERRUN",
                            "BUDGET_WARNING",
                            "Dự báo vượt",
                            "Dự báo vượt ngân sách",
                            spent,
                            limit,
                            projected
                    )
            );
        };

        createTestTx(user.getId(), cat.getId(), 5_000_000L, LocalDateTime.of(2026, 11, 10, 10, 0));

        inTx(() -> evaluationService.evaluateUserMonth(
                user.getId(), month, LocalDateTime.now(), forecastPolicy
        ));

        BudgetAlertStateEntity state = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "FORECAST_OVERRUN").orElseThrow();

        NotificationEntity notif = notificationRepository.findByAlertStateIdAndBreachEpisode(
                state.getId(), 1).orElseThrow();

        assertEquals(5_000_000L, notif.getObservedAmount());
        assertEquals(8_000_000L, notif.getThresholdAmount());
        assertEquals(10_000_000L, notif.getForecastAmount());
        assertEquals("BUDGET_WARNING", notif.getNotificationType());
    }

    // ── 15. Failure rolls back alert-state and notification changes ────────────
    @Test
    @DisplayName("15. Evaluation failure midway rolls back alert-state and notification changes atomically")
    void test15_FailureRollsBackAtomically() {
        UserEntity user = createTestUser("User 15", "user15@test.vn");
        CategoryEntity cat = createTestCategory("General 15", null);

        LocalDate month = LocalDate.of(2026, 11, 1);
        createTestBudget(user.getId(), month, 5_000_000L);
        createTestTx(user.getId(), cat.getId(), 7_000_000L, LocalDateTime.of(2026, 11, 10, 10, 0));

        // Service wrapped with a policy that throws midway
        AlertEvaluationPolicy throwingPolicy = (scopeType, scopeKey, budgetId, categoryId, spent, limit, bMonth, evalTime) -> {
            throw new IllegalStateException("Simulated mid-evaluation crash");
        };

        assertThrows(IllegalStateException.class, () -> {
            inTx(() -> evaluationService.evaluateUserMonth(
                    user.getId(), month, LocalDateTime.now(), throwingPolicy
            ));
        });

        // Verify zero alert states or notifications were committed
        em.clear();
        assertTrue(budgetAlertStateRepository.findByUserId(user.getId()).isEmpty());
        assertTrue(notificationRepository.findByUserIdOrderByCreatedAtDesc(user.getId()).isEmpty());
    }

    // ── 16. Concurrent evaluation does not create duplicate episodes ───────────
    @Test
    @DisplayName("16. Concurrent evaluations serialize safely via PostgreSQL locks, producing exactly 1 episode")
    void test16_ConcurrentEvaluationProducesSingleEpisode() throws Exception {
        UserEntity user = createTestUser("User 16", "user16@test.vn");
        CategoryEntity cat = createTestCategory("General 16", null);

        LocalDate month = LocalDate.of(2026, 11, 1);
        BudgetEntity budget = createTestBudget(user.getId(), month, 5_000_000L);
        createTestTx(user.getId(), cat.getId(), 7_000_000L, LocalDateTime.of(2026, 11, 10, 10, 0));

        int threadCount = 4;
        ExecutorService executor = Executors.newFixedThreadPool(threadCount);
        CountDownLatch startLatch = new CountDownLatch(1);
        CountDownLatch doneLatch = new CountDownLatch(threadCount);

        List<Throwable> errors = Collections.synchronizedList(new ArrayList<>());

        for (int i = 0; i < threadCount; i++) {
            executor.submit(() -> {
                try {
                    startLatch.await();
                    EntityManager threadEm = emf.createEntityManager();
                    JpaRepositoryFactory rf = new JpaRepositoryFactory(threadEm);
                    AlertEvaluationService threadService = new AlertEvaluationService(
                            rf.getRepository(BudgetRepository.class),
                            rf.getRepository(BudgetCategoryLimitRepository.class),
                            rf.getRepository(TransactionRepository.class),
                            rf.getRepository(BudgetAlertStateRepository.class),
                            rf.getRepository(NotificationRepository.class),
                            new ThresholdAlertEvaluationPolicy()
                    );

                    threadEm.getTransaction().begin();
                    threadService.evaluateUserMonth(user.getId(), month);
                    threadEm.getTransaction().commit();
                    threadEm.close();
                } catch (Throwable t) {
                    errors.add(t);
                } finally {
                    doneLatch.countDown();
                }
            });
        }

        startLatch.countDown();
        boolean completed = doneLatch.await(10, TimeUnit.SECONDS);
        executor.shutdown();

        assertTrue(completed, "All threads must complete within timeout");
        assertTrue(errors.isEmpty(), "Concurrent evaluations should not throw: " + errors);

        em.clear();
        BudgetAlertStateEntity state = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "OVERRUN").orElseThrow();
        assertEquals(1, state.getBreachEpisode(), "Breach episode must remain exactly 1");

        List<NotificationEntity> notifs = notificationRepository.findByUserIdOrderByCreatedAtDesc(user.getId());
        assertEquals(1, notifs.size(), "Must have exactly 1 notification even under concurrent evaluation");
    }

    // ── 17. Underlying financial transactions remain unmodified ────────────────
    @Test
    @DisplayName("17. Alert evaluation leaves financial transactions and budgets completely unmodified")
    void test17_UnderlyingFinancialTransactionsUnmodified() {
        UserEntity user = createTestUser("User 17", "user17@test.vn");
        CategoryEntity cat = createTestCategory("General 17", null);

        LocalDate month = LocalDate.of(2026, 11, 1);
        BudgetEntity budget = createTestBudget(user.getId(), month, 5_000_000L);
        LocalDateTime txDate = LocalDateTime.of(2026, 11, 10, 10, 0);
        TransactionEntity tx = createTestTx(user.getId(), cat.getId(), 7_000_000L, txDate);

        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month));

        em.clear();
        TransactionEntity reloadedTx = transactionRepository.findById(tx.getId()).orElseThrow();
        assertEquals(7_000_000L, reloadedTx.getAmount());
        assertEquals(cat.getId(), reloadedTx.getCategoryId());
        assertEquals(txDate, reloadedTx.getDate());
        assertNull(reloadedTx.getTripId());

        BudgetEntity reloadedBudget = budgetRepository.findById(budget.getId()).orElseThrow();
        assertEquals(5_000_000L, reloadedBudget.getTotalLimit());
        assertEquals(month, reloadedBudget.getMonth());
    }

    // ── 18. Actual overrun produces alert_type OVERRUN ─────────────────────────
    @Test
    @DisplayName("18. Actual overrun produces alert_type = OVERRUN (never FORECAST_OVERRUN)")
    void test18_ActualOverrunProducesAlertTypeOverrun() {
        UserEntity user = createTestUser("User 18", "user18@test.vn");
        CategoryEntity cat = createTestCategory("Category 18", null);

        LocalDate month = LocalDate.of(2026, 11, 1);
        BudgetEntity budget = createTestBudget(user.getId(), month, 4_000_000L);
        createTestTx(user.getId(), cat.getId(), 4_500_000L, LocalDateTime.of(2026, 11, 8, 10, 0));

        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month));

        // Must find OVERRUN
        BudgetAlertStateEntity overrunState = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "OVERRUN").orElseThrow();
        assertEquals("OVERRUN", overrunState.getAlertType());
        assertTrue(overrunState.getIsBreached());
        assertEquals(1, overrunState.getBreachEpisode());

        // Must NOT create FORECAST_OVERRUN
        assertFalse(budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "FORECAST_OVERRUN").isPresent());
    }

    // ── 19. Actual overrun notification matches actual-alert semantics ────────
    @Test
    @DisplayName("19. Actual overrun notification has notification_type BUDGET_OVERRUN and null forecast_amount")
    void test19_ActualOverrunNotificationMatchesSemantics() {
        UserEntity user = createTestUser("User 19", "user19@test.vn");
        CategoryEntity cat = createTestCategory("Category 19", null);

        LocalDate month = LocalDate.of(2026, 11, 1);
        BudgetEntity budget = createTestBudget(user.getId(), month, 3_000_000L);
        addCategoryLimit(budget.getId(), cat.getId(), 2_000_000L);

        // Spend 2_500_000 on category -> breaches category limit
        createTestTx(user.getId(), cat.getId(), 2_500_000L, LocalDateTime.of(2026, 11, 12, 10, 0));

        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month));

        String catScopeKey = "budget:" + budget.getId() + ":cat:" + cat.getId();
        BudgetAlertStateEntity catState = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), catScopeKey, "OVERRUN").orElseThrow();

        NotificationEntity notif = notificationRepository.findByAlertStateIdAndBreachEpisode(
                catState.getId(), 1).orElseThrow();

        assertEquals("CATEGORY_OVERRUN", notif.getNotificationType());
        assertEquals(2_500_000L, notif.getObservedAmount());
        assertEquals(2_000_000L, notif.getThresholdAmount());
        assertNull(notif.getForecastAmount(), "Actual overrun must strictly have forecast_amount = null");
    }

    // ── 20. Forecast remains a distinct alert type ─────────────────────────────
    @Test
    @DisplayName("20. Forecast remains a distinct alert type with independent state identity and notification")
    void test20_ForecastRemainsDistinctAlertType() {
        UserEntity user = createTestUser("User 20", "user20@test.vn");
        CategoryEntity cat = createTestCategory("Category 20", null);

        LocalDate month = LocalDate.of(2026, 11, 1);
        BudgetEntity budget = createTestBudget(user.getId(), month, 10_000_000L);

        // Observed spent is 4,000,000 (safe < 10M), but forecast calculator predicts 12,000,000 (> 10M)
        createTestTx(user.getId(), cat.getId(), 4_000_000L, LocalDateTime.of(2026, 11, 10, 10, 0));

        ThresholdAlertEvaluationPolicy policyWithForecast = new ThresholdAlertEvaluationPolicy(
                (spent, limit, m, time) -> 12_000_000L
        );

        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month, LocalDateTime.now(), policyWithForecast));

        // 1. OVERRUN state exists and is safe
        BudgetAlertStateEntity overrunState = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "OVERRUN").orElseThrow();
        assertFalse(overrunState.getIsBreached());

        // 2. FORECAST_OVERRUN state exists and is breached
        BudgetAlertStateEntity forecastState = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "FORECAST_OVERRUN").orElseThrow();
        assertTrue(forecastState.getIsBreached());
        assertEquals(1, forecastState.getBreachEpisode());

        // 3. Notification is linked to FORECAST_OVERRUN alert state
        NotificationEntity notif = notificationRepository.findByAlertStateIdAndBreachEpisode(
                forecastState.getId(), 1).orElseThrow();
        assertEquals(forecastState.getId(), notif.getAlertStateId());
        assertEquals("BUDGET_WARNING", notif.getNotificationType());
        assertEquals(4_000_000L, notif.getObservedAmount());
        assertEquals(10_000_000L, notif.getThresholdAmount());
        assertEquals(12_000_000L, notif.getForecastAmount());
    }

    // ── 21. No forecast formula invented or executed by default ────────────────
    @Test
    @DisplayName("21. No forecast formula is invented or executed by default")
    void test21_NoForecastFormulaExecutedByDefault() {
        ThresholdAlertEvaluationPolicy defaultPolicy = new ThresholdAlertEvaluationPolicy();
        assertNull(defaultPolicy.getForecastCalculator(), "Default policy must have null forecast calculator");

        UserEntity user = createTestUser("User 21", "user21@test.vn");
        CategoryEntity cat = createTestCategory("Category 21", null);

        LocalDate month = LocalDate.of(2026, 11, 1);
        BudgetEntity budget = createTestBudget(user.getId(), month, 5_000_000L);
        createTestTx(user.getId(), cat.getId(), 2_000_000L, LocalDateTime.of(2026, 11, 5, 10, 0));

        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month));

        // Only OVERRUN is evaluated and safe
        assertTrue(budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "OVERRUN").isPresent());
        // FORECAST_OVERRUN is not created
        assertFalse(budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "FORECAST_OVERRUN").isPresent());
    }

    // ── 22. Deleting an active category limit recovers old state ───────────────
    @Test
    @DisplayName("22. Deleting an active category limit recovers the breached state according to V1 lifecycle")
    void test22_DeletingActiveCategoryLimitRecoversOldState() {
        UserEntity user = createTestUser("User 22", "user22@test.vn");
        CategoryEntity cat = createTestCategory("Dining 22", null);

        LocalDate month = LocalDate.of(2026, 11, 1);
        BudgetEntity budget = createTestBudget(user.getId(), month, 20_000_000L);
        BudgetCategoryLimitEntity limit = addCategoryLimit(budget.getId(), cat.getId(), 2_000_000L);

        // Breach category limit
        createTestTx(user.getId(), cat.getId(), 3_000_000L, LocalDateTime.of(2026, 11, 10, 10, 0));
        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month));

        String catScopeKey = "budget:" + budget.getId() + ":cat:" + cat.getId();
        BudgetAlertStateEntity state = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), catScopeKey, "OVERRUN").orElseThrow();
        assertTrue(state.getIsBreached());
        assertEquals(1, state.getBreachEpisode());

        // User deletes the category limit from the budget
        inTx(() -> {
            BudgetCategoryLimitEntity toDelete = em.find(BudgetCategoryLimitEntity.class,
                    new BudgetCategoryLimitId(budget.getId(), cat.getId()));
            em.remove(toDelete);
            em.flush();
        });

        LocalDateTime recoveryTime = LocalDateTime.of(2026, 11, 15, 12, 0);
        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month, recoveryTime));

        // Verify state is recovered
        BudgetAlertStateEntity recovered = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), catScopeKey, "OVERRUN").orElseThrow();
        assertFalse(recovered.getIsBreached(), "Obsolete category scope must be marked recovered");
        assertEquals(recoveryTime, recovered.getRecoveredAt());
        assertEquals(1, recovered.getBreachEpisode(), "Breach episode must NOT be incremented");
    }

    // ── 23. Removing a category limit does not create a new notification ──────
    @Test
    @DisplayName("23. Removing a category limit does not create a new notification or delete previous notifications")
    void test23_RemovingCategoryLimitDoesNotCreateNotification() {
        UserEntity user = createTestUser("User 23", "user23@test.vn");
        CategoryEntity cat = createTestCategory("Dining 23", null);

        LocalDate month = LocalDate.of(2026, 11, 1);
        BudgetEntity budget = createTestBudget(user.getId(), month, 20_000_000L);
        addCategoryLimit(budget.getId(), cat.getId(), 2_000_000L);

        createTestTx(user.getId(), cat.getId(), 3_000_000L, LocalDateTime.of(2026, 11, 10, 10, 0));
        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month));

        assertEquals(1, notificationRepository.findByUserIdOrderByCreatedAtDesc(user.getId()).size());

        // Remove category limit
        inTx(() -> {
            BudgetCategoryLimitEntity toDelete = em.find(BudgetCategoryLimitEntity.class,
                    new BudgetCategoryLimitId(budget.getId(), cat.getId()));
            em.remove(toDelete);
            em.flush();
        });

        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month));

        // Notifications count must remain exactly 1 (no new notification created, previous preserved)
        List<NotificationEntity> notifs = notificationRepository.findByUserIdOrderByCreatedAtDesc(user.getId());
        assertEquals(1, notifs.size(), "No new notification should be generated on category removal");
        assertEquals(1, notifs.get(0).getBreachEpisode());
    }

    // ── 24. Inapplicable total budget scope recovers breached state ───────────
    @Test
    @DisplayName("24. Inapplicable total budget scope (totalLimit == null) recovers breached state without creating notification")
    void test24_InapplicableTotalBudgetScopeRecoversBreachedState() {
        UserEntity user = createTestUser("User 24", "user24@test.vn");
        CategoryEntity cat = createTestCategory("Category 24", null);

        LocalDate month = LocalDate.of(2026, 11, 1);
        BudgetEntity budget = createTestBudget(user.getId(), month, 5_000_000L);

        createTestTx(user.getId(), cat.getId(), 7_000_000L, LocalDateTime.of(2026, 11, 10, 10, 0));
        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month));

        String budgetScopeKey = "budget:" + budget.getId();
        BudgetAlertStateEntity breachedState = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), budgetScopeKey, "OVERRUN").orElseThrow();
        assertTrue(breachedState.getIsBreached());
        assertEquals(1, breachedState.getBreachEpisode());

        // In PostgreSQL V1 schema, budgets.total_limit is NOT NULL. If an in-memory / service budget has null limit
        // (inapplicable total budget limit), the engine must recover the existing breached state.
        BudgetRepository mockBudgetRepo = org.mockito.Mockito.mock(BudgetRepository.class);
        BudgetEntity inapplicableBudget = new BudgetEntity(user.getId(), month, 5_000_000L);
        try {
            var idField = BudgetEntity.class.getDeclaredField("id");
            idField.setAccessible(true);
            idField.set(inapplicableBudget, budget.getId());
            var limitField = BudgetEntity.class.getDeclaredField("totalLimit");
            limitField.setAccessible(true);
            limitField.set(inapplicableBudget, null);
        } catch (Exception e) {
            throw new RuntimeException(e);
        }

        org.mockito.Mockito.when(mockBudgetRepo.findByUserIdAndMonthWithLock(user.getId(), month))
                .thenReturn(Optional.of(inapplicableBudget));

        AlertEvaluationService serviceWithInapplicableBudget = new AlertEvaluationService(
                mockBudgetRepo,
                budgetCategoryLimitRepository,
                transactionRepository,
                budgetAlertStateRepository,
                notificationRepository,
                new ThresholdAlertEvaluationPolicy()
        );

        LocalDateTime recoveryTime = LocalDateTime.of(2026, 11, 16, 10, 0);
        inTx(() -> serviceWithInapplicableBudget.evaluateUserMonth(user.getId(), month, recoveryTime));

        BudgetAlertStateEntity recoveredState = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), budgetScopeKey, "OVERRUN").orElseThrow();
        assertFalse(recoveredState.getIsBreached(), "BUDGET state must be recovered when totalLimit becomes null");
        assertEquals(recoveryTime, recoveredState.getRecoveredAt());
        assertEquals(1, recoveredState.getBreachEpisode());

        // Notification count remains exactly 1
        assertEquals(1, notificationRepository.findByUserIdOrderByCreatedAtDesc(user.getId()).size());

        // Also verify V1 ON DELETE CASCADE when budget is deleted from DB
        inTx(() -> {
            BudgetEntity toDelete = em.find(BudgetEntity.class, budget.getId());
            em.remove(toDelete);
            em.flush();
        });

        em.clear();
        assertTrue(budgetAlertStateRepository.findByBudgetId(budget.getId()).isEmpty(),
                "PostgreSQL V1 ON DELETE CASCADE must delete alert states when budget is deleted");
        assertTrue(notificationRepository.findByUserIdOrderByCreatedAtDesc(user.getId()).isEmpty(),
                "PostgreSQL V1 ON DELETE CASCADE must delete notifications when alert state is cascade-deleted");
    }
}
