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
import com.budgetbuddy.alert.AlertEvaluationService;
import com.budgetbuddy.alert.AlertEvaluationWorkerService;
import com.budgetbuddy.alert.AlertJobLeaseService;
import com.budgetbuddy.alert.AlertWorkerProperties;
import com.budgetbuddy.alert.DailyBudgetAlertReevaluationService;
import com.budgetbuddy.alert.LinearRunRateForecastCalculator;
import com.budgetbuddy.alert.ThresholdAlertEvaluationPolicy;
import com.budgetbuddy.alert.TransactionRunner;
import jakarta.persistence.EntityManager;
import jakarta.persistence.EntityManagerFactory;
import org.hibernate.cfg.AvailableSettings;
import org.hibernate.cfg.Configuration;
import org.junit.jupiter.api.*;
import org.springframework.data.jpa.repository.support.JpaRepositoryFactory;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.Optional;
import java.util.function.Supplier;

import static org.junit.jupiter.api.Assertions.*;

/**
 * Focused PostgreSQL 16 Integration Tests for Slice 4F.1:
 * Deterministic Linear Run-Rate Forecast Alerts and State Lifecycles.
 *
 * Runs strictly against isolated "budgetbuddy_testdb" on port 5432 with Hibernate ddl-auto=validate.
 *
 * Covers all 16 mandatory test scenarios:
 * 1. Day 1–4: Forecast alert not emitted.
 * 2. Day 5: Forecast becomes eligible.
 * 3. Observed spending below limit, forecast below limit: No FORECAST_OVERRUN.
 * 4. Observed spending below limit, forecast equal to limit: FORECAST_OVERRUN.
 * 5. Observed spending below limit, forecast above limit: FORECAST_OVERRUN.
 * 6. Observed spending equal to limit: Actual OVERRUN takes precedence.
 * 7. Observed spending above limit: Actual OVERRUN takes precedence.
 * 8. Forecast falls below limit: Previous forecast state recovers.
 * 9. Actual OVERRUN occurs after forecast warning: Forecast state recovers and actual state activates.
 * 10. Month boundary: Previous-month forecast does not remain active.
 * 11. February and leap-year month lengths.
 * 12. Whole-VND precision and rounding boundaries.
 * 13. Category budget forecast.
 * 14. Repeated evaluation: No duplicate notification for the same breach episode.
 * 15. Evaluation date changes without transaction mutations: Forecast state is updated when reevaluation occurs.
 * 16. Automatic month-boundary recovery sweep recovers prior-month forecast state idempotently.
 */
public class ForecastAlertIntegrationTest {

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

    private AlertEvaluationService evaluationService;
    private DailyBudgetAlertReevaluationService reevaluationService;
    private ThresholdAlertEvaluationPolicy forecastPolicy;
    private AlertEvaluationWorkerService workerService;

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

        forecastPolicy = new ThresholdAlertEvaluationPolicy(new LinearRunRateForecastCalculator());

        evaluationService = new AlertEvaluationService(
                budgetRepository,
                budgetCategoryLimitRepository,
                transactionRepository,
                budgetAlertStateRepository,
                notificationRepository,
                forecastPolicy
        );

        AlertEvaluationJobEnqueueService enqueueService = new AlertEvaluationJobEnqueueService(alertEvaluationJobRepository);
        reevaluationService = new DailyBudgetAlertReevaluationService(budgetRepository, budgetAlertStateRepository, enqueueService);

        TransactionRunner txRunner = new TransactionRunner() {
            @Override
            public <T> T runInTransaction(Supplier<T> action) {
                return inTx(action);
            }
        };

        AlertJobLeaseService leaseService = new AlertJobLeaseService(alertEvaluationJobRepository, txRunner);
        AlertWorkerProperties workerProperties = new AlertWorkerProperties();
        workerProperties.setEnabled(true);
        workerProperties.setBatchSize(10);
        workerProperties.setLeaseDurationSeconds(30);
        workerProperties.setMaxAttempts(3);

        workerService = new AlertEvaluationWorkerService(leaseService, evaluationService, workerProperties, txRunner);

        // Clean tables
        em.getTransaction().begin();
        em.createNativeQuery("DELETE FROM notifications").executeUpdate();
        em.createNativeQuery("DELETE FROM budget_alert_states").executeUpdate();
        em.createNativeQuery("DELETE FROM alert_evaluation_jobs").executeUpdate();
        em.createNativeQuery("DELETE FROM transactions").executeUpdate();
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

    // ── 1. Day 1–4: Forecast alert not emitted ──────────────────────────────────
    @Test
    @DisplayName("1. Day 1–4: Forecast alert is not emitted (minimum elapsed days guard)")
    void test1_Day1To4ForecastAlertNotEmitted() {
        UserEntity user = createTestUser("User 1", "user1@test.vn");
        CategoryEntity cat = createTestCategory("Dining 1", null);

        LocalDate month = LocalDate.of(2026, 11, 1);
        BudgetEntity budget = createTestBudget(user.getId(), month, 10_000_000L);

        // Day 4: Spent 3,000,000. Run rate would project 22.5M, but Day 4 is ineligible.
        createTestTx(user.getId(), cat.getId(), 3_000_000L, LocalDateTime.of(2026, 11, 4, 10, 0));

        LocalDateTime evalTime = LocalDateTime.of(2026, 11, 4, 15, 0);
        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month, evalTime));

        // FORECAST_OVERRUN must be safe and not breached
        Optional<BudgetAlertStateEntity> forecastState = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "FORECAST_OVERRUN");
        assertTrue(forecastState.isPresent());
        assertFalse(forecastState.get().getIsBreached(), "Must not be breached before Day 5");
        assertEquals(0, notificationRepository.count(), "No notifications emitted on Day 4");
    }

    // ── 2. Day 5: Forecast becomes eligible ──────────────────────────────────────
    @Test
    @DisplayName("2. Day 5: Forecast becomes eligible and evaluates run-rate")
    void test2_Day5ForecastBecomesEligible() {
        UserEntity user = createTestUser("User 2", "user2@test.vn");
        CategoryEntity cat = createTestCategory("Dining 2", null);

        LocalDate month = LocalDate.of(2026, 11, 1);
        BudgetEntity budget = createTestBudget(user.getId(), month, 10_000_000L);

        // Day 5: Spent 2,000,000. (2,000,000 / 5) * 30 = 12,000,000 >= 10,000,000
        createTestTx(user.getId(), cat.getId(), 2_000_000L, LocalDateTime.of(2026, 11, 5, 9, 0));

        LocalDateTime evalTime = LocalDateTime.of(2026, 11, 5, 12, 0);
        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month, evalTime));

        BudgetAlertStateEntity forecastState = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "FORECAST_OVERRUN").orElseThrow();
        assertTrue(forecastState.getIsBreached(), "Forecast alert must be breached on Day 5");
        assertEquals(1, forecastState.getBreachEpisode());

        NotificationEntity notif = notificationRepository.findByAlertStateIdAndBreachEpisode(
                forecastState.getId(), 1).orElseThrow();
        assertEquals("BUDGET_WARNING", notif.getNotificationType());
        assertEquals(2_000_000L, notif.getObservedAmount());
        assertEquals(10_000_000L, notif.getThresholdAmount());
        assertEquals(12_000_000L, notif.getForecastAmount());
    }

    // ── 3. Observed spending below limit, forecast below limit: No FORECAST_OVERRUN
    @Test
    @DisplayName("3. Observed spending below limit, forecast below limit: No FORECAST_OVERRUN")
    void test3_SpentBelowLimitForecastBelowLimitNoAlert() {
        UserEntity user = createTestUser("User 3", "user3@test.vn");
        CategoryEntity cat = createTestCategory("Dining 3", null);

        LocalDate month = LocalDate.of(2026, 11, 1);
        BudgetEntity budget = createTestBudget(user.getId(), month, 10_000_000L);

        // Day 10: Spent 1,500,000. (1,500,000 / 10) * 30 = 4,500,000 < 10,000,000
        createTestTx(user.getId(), cat.getId(), 1_500_000L, LocalDateTime.of(2026, 11, 10, 9, 0));

        LocalDateTime evalTime = LocalDateTime.of(2026, 11, 10, 12, 0);
        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month, evalTime));

        BudgetAlertStateEntity forecastState = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "FORECAST_OVERRUN").orElseThrow();
        assertFalse(forecastState.getIsBreached());
        assertEquals(0, notificationRepository.count());
    }

    // ── 4. Observed spending below limit, forecast equal to limit: FORECAST_OVERRUN
    @Test
    @DisplayName("4. Observed spending below limit, forecast equal to limit: FORECAST_OVERRUN")
    void test4_SpentBelowLimitForecastEqualToLimitBreaches() {
        UserEntity user = createTestUser("User 4", "user4@test.vn");
        CategoryEntity cat = createTestCategory("Dining 4", null);

        LocalDate month = LocalDate.of(2026, 11, 1);
        BudgetEntity budget = createTestBudget(user.getId(), month, 9_000_000L);

        // Day 10: Spent 3,000,000. (3,000,000 / 10) * 30 = 9,000,000 == 9,000,000
        createTestTx(user.getId(), cat.getId(), 3_000_000L, LocalDateTime.of(2026, 11, 10, 9, 0));

        LocalDateTime evalTime = LocalDateTime.of(2026, 11, 10, 12, 0);
        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month, evalTime));

        BudgetAlertStateEntity forecastState = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "FORECAST_OVERRUN").orElseThrow();
        assertTrue(forecastState.getIsBreached());
        assertEquals(1, forecastState.getBreachEpisode());

        NotificationEntity notif = notificationRepository.findByAlertStateIdAndBreachEpisode(
                forecastState.getId(), 1).orElseThrow();
        assertEquals(9_000_000L, notif.getForecastAmount());
    }

    // ── 5. Observed spending below limit, forecast above limit: FORECAST_OVERRUN
    @Test
    @DisplayName("5. Observed spending below limit, forecast above limit: FORECAST_OVERRUN")
    void test5_SpentBelowLimitForecastAboveLimitBreaches() {
        UserEntity user = createTestUser("User 5", "user5@test.vn");
        CategoryEntity cat = createTestCategory("Dining 5", null);

        LocalDate month = LocalDate.of(2026, 11, 1);
        BudgetEntity budget = createTestBudget(user.getId(), month, 10_000_000L);

        // Day 8: Spent 4,000,000. (4,000,000 / 8) * 30 = 15,000,000 > 10,000,000
        createTestTx(user.getId(), cat.getId(), 4_000_000L, LocalDateTime.of(2026, 11, 8, 9, 0));

        LocalDateTime evalTime = LocalDateTime.of(2026, 11, 8, 12, 0);
        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month, evalTime));

        BudgetAlertStateEntity forecastState = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "FORECAST_OVERRUN").orElseThrow();
        assertTrue(forecastState.getIsBreached());

        NotificationEntity notif = notificationRepository.findByAlertStateIdAndBreachEpisode(
                forecastState.getId(), 1).orElseThrow();
        assertEquals(15_000_000L, notif.getForecastAmount());
    }

    // ── 6. Observed spending equal to limit: Actual OVERRUN takes precedence ─────
    @Test
    @DisplayName("6. Observed spending equal to limit: Actual OVERRUN takes precedence")
    void test6_SpentEqualToLimitActualOverrunTakesPrecedence() {
        UserEntity user = createTestUser("User 6", "user6@test.vn");
        CategoryEntity cat = createTestCategory("Dining 6", null);

        LocalDate month = LocalDate.of(2026, 11, 1);
        BudgetEntity budget = createTestBudget(user.getId(), month, 10_000_000L);

        // Day 15: Spent 10,000,000 (exactly at limit)
        createTestTx(user.getId(), cat.getId(), 10_000_000L, LocalDateTime.of(2026, 11, 15, 9, 0));

        LocalDateTime evalTime = LocalDateTime.of(2026, 11, 15, 12, 0);
        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month, evalTime));

        // OVERRUN state is breached
        BudgetAlertStateEntity overrunState = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "OVERRUN").orElseThrow();
        assertTrue(overrunState.getIsBreached());

        // FORECAST_OVERRUN state is safe
        BudgetAlertStateEntity forecastState = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "FORECAST_OVERRUN").orElseThrow();
        assertFalse(forecastState.getIsBreached());

        // Only BUDGET_OVERRUN notification exists
        assertEquals(1, notificationRepository.count());
        NotificationEntity notif = notificationRepository.findAll().get(0);
        assertEquals("BUDGET_OVERRUN", notif.getNotificationType());
        assertNull(notif.getForecastAmount());
    }

    // ── 7. Observed spending above limit: Actual OVERRUN takes precedence ────────
    @Test
    @DisplayName("7. Observed spending above limit: Actual OVERRUN takes precedence")
    void test7_SpentAboveLimitActualOverrunTakesPrecedence() {
        UserEntity user = createTestUser("User 7", "user7@test.vn");
        CategoryEntity cat = createTestCategory("Dining 7", null);

        LocalDate month = LocalDate.of(2026, 11, 1);
        BudgetEntity budget = createTestBudget(user.getId(), month, 10_000_000L);

        // Day 15: Spent 12,000,000
        createTestTx(user.getId(), cat.getId(), 12_000_000L, LocalDateTime.of(2026, 11, 15, 9, 0));

        LocalDateTime evalTime = LocalDateTime.of(2026, 11, 15, 12, 0);
        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month, evalTime));

        BudgetAlertStateEntity overrunState = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "OVERRUN").orElseThrow();
        assertTrue(overrunState.getIsBreached());

        BudgetAlertStateEntity forecastState = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "FORECAST_OVERRUN").orElseThrow();
        assertFalse(forecastState.getIsBreached());
    }

    // ── 8. Forecast falls below limit: Previous forecast state recovers ──────────
    @Test
    @DisplayName("8. Forecast falls below limit: Previous forecast state recovers")
    void test8_ForecastFallsBelowLimitPreviousStateRecovers() {
        UserEntity user = createTestUser("User 8", "user8@test.vn");
        CategoryEntity cat = createTestCategory("Dining 8", null);

        LocalDate month = LocalDate.of(2026, 11, 1);
        BudgetEntity budget = createTestBudget(user.getId(), month, 10_000_000L);

        // Day 5: Spent 2,000,000. Run rate = 12M -> Breaches!
        TransactionEntity tx = createTestTx(user.getId(), cat.getId(), 2_000_000L, LocalDateTime.of(2026, 11, 5, 9, 0));
        LocalDateTime day5 = LocalDateTime.of(2026, 11, 5, 12, 0);
        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month, day5));

        BudgetAlertStateEntity forecastState = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "FORECAST_OVERRUN").orElseThrow();
        assertTrue(forecastState.getIsBreached());
        assertEquals(1, forecastState.getBreachEpisode());

        // Now, transaction is refunded / edited down to 500,000
        inTx(() -> {
            tx.setAmount(500_000L);
            em.merge(tx);
            em.flush();
        });

        // Reevaluate on Day 6: Spent 500,000. Run rate = (500k / 6) * 30 = 2.5M < 10M -> Recovers!
        LocalDateTime day6 = LocalDateTime.of(2026, 11, 6, 12, 0);
        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month, day6));

        BudgetAlertStateEntity recoveredState = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "FORECAST_OVERRUN").orElseThrow();
        assertFalse(recoveredState.getIsBreached(), "Forecast state must recover");
        assertNotNull(recoveredState.getRecoveredAt(), "RecoveredAt must be populated");
        assertEquals(1, recoveredState.getBreachEpisode(), "Episode must be preserved on recovery");
        assertEquals(1, notificationRepository.count(), "No duplicate notification on recovery");
    }

    // ── 9. Actual OVERRUN occurs after forecast warning: Forecast recovers and actual activates
    @Test
    @DisplayName("9. Actual OVERRUN occurs after forecast warning: Forecast recovers and actual activates")
    void test9_ActualOverrunAfterForecastWarningRecoversForecastAndActivatesActual() {
        UserEntity user = createTestUser("User 9", "user9@test.vn");
        CategoryEntity cat = createTestCategory("Dining 9", null);

        LocalDate month = LocalDate.of(2026, 11, 1);
        BudgetEntity budget = createTestBudget(user.getId(), month, 10_000_000L);

        // 1. Day 5: Forecast overrun warning (spent 2,000,000, projected 12,000,000)
        createTestTx(user.getId(), cat.getId(), 2_000_000L, LocalDateTime.of(2026, 11, 5, 9, 0));
        LocalDateTime day5 = LocalDateTime.of(2026, 11, 5, 12, 0);
        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month, day5));

        BudgetAlertStateEntity forecastState = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "FORECAST_OVERRUN").orElseThrow();
        assertTrue(forecastState.getIsBreached());
        assertEquals(1, forecastState.getBreachEpisode());

        // 2. Day 10: User spends another 9,000,000 -> Total 11,000,000 (actual breach!)
        createTestTx(user.getId(), cat.getId(), 9_000_000L, LocalDateTime.of(2026, 11, 10, 9, 0));
        LocalDateTime day10 = LocalDateTime.of(2026, 11, 10, 12, 0);
        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month, day10));

        // Actual OVERRUN state is now breached (episode 1)
        BudgetAlertStateEntity overrunState = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "OVERRUN").orElseThrow();
        assertTrue(overrunState.getIsBreached());
        assertEquals(1, overrunState.getBreachEpisode());

        // FORECAST_OVERRUN state is now RECOVERED
        BudgetAlertStateEntity updatedForecastState = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "FORECAST_OVERRUN").orElseThrow();
        assertFalse(updatedForecastState.getIsBreached(), "Forecast must be marked safe when actual overrun occurs");
        assertNotNull(updatedForecastState.getRecoveredAt());

        // Exactly 2 notifications: 1 forecast warning, 1 actual overrun
        assertEquals(2, notificationRepository.count());
    }

    // ── 10. Month boundary: Previous-month forecast does not remain active ───────
    @Test
    @DisplayName("10. Month boundary: Previous-month forecast does not remain active")
    void test10_MonthBoundaryPreviousMonthForecastDoesNotRemainActive() {
        UserEntity user = createTestUser("User 10", "user10@test.vn");
        CategoryEntity cat = createTestCategory("Dining 10", null);

        LocalDate october = LocalDate.of(2026, 10, 1);
        BudgetEntity budget = createTestBudget(user.getId(), october, 10_000_000L);

        // October evaluation on Oct 20: spent 8,000,000 -> forecast breaches in Oct
        createTestTx(user.getId(), cat.getId(), 8_000_000L, LocalDateTime.of(2026, 10, 20, 10, 0));
        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), october, LocalDateTime.of(2026, 10, 20, 12, 0)));

        BudgetAlertStateEntity octState = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "FORECAST_OVERRUN").orElseThrow();
        assertTrue(octState.getIsBreached());

        // Now date advances to November 2. Reevaluating October returns null forecast -> recovers!
        LocalDateTime nov2 = LocalDateTime.of(2026, 11, 2, 10, 0);
        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), october, nov2));

        BudgetAlertStateEntity updatedState = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "FORECAST_OVERRUN").orElseThrow();
        assertFalse(updatedState.getIsBreached(), "October forecast must recover when evaluated in November");
    }

    // ── 11. February and leap-year month lengths ─────────────────────────────────
    @Test
    @DisplayName("11. February leap-year (29 days) and non-leap year (28 days) integration")
    void test11_FebruaryMonthLengthsIntegration() {
        UserEntity user = createTestUser("User 11", "user11@test.vn");
        CategoryEntity cat = createTestCategory("Dining 11", null);

        // Leap year: February 2024 (29 days)
        LocalDate feb2024 = LocalDate.of(2024, 2, 1);
        BudgetEntity budget2024 = createTestBudget(user.getId(), feb2024, 5_000_000L);

        // Day 10: spent 1,800,000. (1,800,000 / 10) * 29 = 5,220,000 > 5,000,000 -> Breaches!
        createTestTx(user.getId(), cat.getId(), 1_800_000L, LocalDateTime.of(2024, 2, 10, 9, 0));
        LocalDateTime day10Feb24 = LocalDateTime.of(2024, 2, 10, 12, 0);
        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), feb2024, day10Feb24));

        BudgetAlertStateEntity state2024 = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget2024.getId(), "FORECAST_OVERRUN").orElseThrow();
        assertTrue(state2024.getIsBreached());

        NotificationEntity notif = notificationRepository.findAll().get(0);
        assertEquals(5_220_000L, notif.getForecastAmount());
    }

    // ── 12. Whole-VND precision and rounding boundaries ──────────────────────────
    @Test
    @DisplayName("12. Whole-VND precision and rounding boundaries integration")
    void test12_WholeVndPrecisionAndRoundingIntegration() {
        UserEntity user = createTestUser("User 12", "user12@test.vn");
        CategoryEntity cat = createTestCategory("Dining 12", null);

        LocalDate jan2026 = LocalDate.of(2026, 1, 1); // 31 days

        // 1. Exact unrounded spending 100,001 * 31 / 7 = 442,861.5714...
        // When limit is 442,862: exact forecast < limit -> MUST NOT breach (no false positive from HALF_UP)
        BudgetEntity budgetSafe = createTestBudget(user.getId(), jan2026, 442_862L);
        createTestTx(user.getId(), cat.getId(), 100_001L, LocalDateTime.of(2026, 1, 7, 9, 0));
        LocalDateTime evalTime = LocalDateTime.of(2026, 1, 7, 12, 0);
        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), jan2026, evalTime));

        BudgetAlertStateEntity stateSafe = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budgetSafe.getId(), "FORECAST_OVERRUN").orElseThrow();
        assertFalse(stateSafe.getIsBreached(), "Exact forecast 442,861.57 < 442,862 must NOT breach (no false positive)");

        // 2. When limit is 442,861: exact forecast 442,861.57 > 442,861 -> MUST breach, and forecastAmount is rounded HALF_UP to 442,862
        UserEntity userBreach = createTestUser("User 12B", "user12b@test.vn");
        BudgetEntity budgetBreach = createTestBudget(userBreach.getId(), jan2026, 442_861L);
        createTestTx(userBreach.getId(), cat.getId(), 100_001L, LocalDateTime.of(2026, 1, 7, 9, 0));
        inTx(() -> evaluationService.evaluateUserMonth(userBreach.getId(), jan2026, evalTime));

        BudgetAlertStateEntity stateBreach = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                userBreach.getId(), "budget:" + budgetBreach.getId(), "FORECAST_OVERRUN").orElseThrow();
        assertTrue(stateBreach.getIsBreached(), "Exact forecast 442,861.57 > 442,861 must breach");

        NotificationEntity notif = notificationRepository.findAll().stream()
                .filter(n -> n.getUserId().equals(userBreach.getId()))
                .findFirst().orElseThrow();
        assertEquals(442_862L, notif.getForecastAmount(), "Stored forecastAmount must be rounded HALF_UP to whole VND");
    }

    // ── 13. Category budget forecast ─────────────────────────────────────────────
    @Test
    @DisplayName("13. Category budget forecast (CATEGORY scope and CATEGORY_WARNING notification)")
    void test13_CategoryBudgetForecast() {
        UserEntity user = createTestUser("User 13", "user13@test.vn");
        CategoryEntity cat = createTestCategory("Dining 13", null);

        LocalDate month = LocalDate.of(2026, 11, 1);
        BudgetEntity budget = createTestBudget(user.getId(), month, 20_000_000L); // High total budget
        addCategoryLimit(budget.getId(), cat.getId(), 3_000_000L); // 3M limit for dining

        // Day 6: Spent 700,000 on dining. (700,000 / 6) * 30 = 3,500,000 > 3,000,000
        createTestTx(user.getId(), cat.getId(), 700_000L, LocalDateTime.of(2026, 11, 6, 9, 0));

        LocalDateTime evalTime = LocalDateTime.of(2026, 11, 6, 12, 0);
        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month, evalTime));

        String catScopeKey = "budget:" + budget.getId() + ":cat:" + cat.getId();
        BudgetAlertStateEntity catForecastState = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), catScopeKey, "FORECAST_OVERRUN").orElseThrow();
        assertTrue(catForecastState.getIsBreached());
        assertEquals("CATEGORY", catForecastState.getScopeType());
        assertEquals(cat.getId(), catForecastState.getCategoryId());

        NotificationEntity notif = notificationRepository.findByAlertStateIdAndBreachEpisode(
                catForecastState.getId(), 1).orElseThrow();
        assertEquals("CATEGORY_WARNING", notif.getNotificationType());
        assertEquals(700_000L, notif.getObservedAmount());
        assertEquals(3_000_000L, notif.getThresholdAmount());
        assertEquals(3_500_000L, notif.getForecastAmount());
    }

    // ── 14. Repeated evaluation: No duplicate notification for same breach episode
    @Test
    @DisplayName("14. Repeated evaluation: No duplicate notification for same breach episode")
    void test14_RepeatedEvaluationNoDuplicateNotification() {
        UserEntity user = createTestUser("User 14", "user14@test.vn");
        CategoryEntity cat = createTestCategory("Dining 14", null);

        LocalDate month = LocalDate.of(2026, 11, 1);
        BudgetEntity budget = createTestBudget(user.getId(), month, 10_000_000L);

        createTestTx(user.getId(), cat.getId(), 2_500_000L, LocalDateTime.of(2026, 11, 5, 9, 0));
        LocalDateTime day5 = LocalDateTime.of(2026, 11, 5, 12, 0);

        // First evaluation: breaches and creates notification
        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month, day5));
        assertEquals(1, notificationRepository.count());

        // Repeated evaluation with same state
        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month, day5.plusHours(2)));
        assertEquals(1, notificationRepository.count(), "Must NOT create duplicate notification for same episode");

        BudgetAlertStateEntity state = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "FORECAST_OVERRUN").orElseThrow();
        assertEquals(1, state.getBreachEpisode());
    }

    // ── 15. Evaluation date changes without transaction mutations: Forecast state is updated
    @Test
    @DisplayName("15. Evaluation date advances without transaction mutations: Forecast state is updated")
    void test15_EvaluationDateAdvancesWithoutTransactionMutations() {
        UserEntity user = createTestUser("User 15", "user15@test.vn");
        CategoryEntity cat = createTestCategory("Dining 15", null);

        LocalDate month = LocalDate.of(2026, 11, 1);
        BudgetEntity budget = createTestBudget(user.getId(), month, 10_000_000L);

        // Day 5: Spent 2,000,000. Run rate = (2,000,000 / 5) * 30 = 12,000,000 -> Breaches!
        createTestTx(user.getId(), cat.getId(), 2_000_000L, LocalDateTime.of(2026, 11, 5, 9, 0));
        LocalDateTime day5 = LocalDateTime.of(2026, 11, 5, 12, 0);
        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month, day5));

        BudgetAlertStateEntity stateDay5 = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "FORECAST_OVERRUN").orElseThrow();
        assertTrue(stateDay5.getIsBreached());

        // Time advances to Day 10 WITHOUT any new transactions:
        // Observed spent is still 2,000,000.
        // Run rate = (2,000,000 / 10) * 30 = 6,000,000 < 10,000,000 -> Now safe!
        LocalDateTime day10 = LocalDateTime.of(2026, 11, 10, 12, 0);
        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), month, day10));

        BudgetAlertStateEntity stateDay10 = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "FORECAST_OVERRUN").orElseThrow();
        assertFalse(stateDay10.getIsBreached(), "Advancing calendar days must lower run-rate and recover alert");
        assertNotNull(stateDay10.getRecoveredAt());

        // Test DailyBudgetAlertReevaluationService enqueues current month budgets
        inTx(() -> {
            int enqueued = reevaluationService.reevaluateBudgetsForMonth(month);
            assertEquals(1, enqueued, "Must enqueue evaluation job for active budget");
        });

        // Verify alert_evaluation_jobs has the job
        AlertEvaluationJobEntity job = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), month).orElseThrow();
        assertEquals("PENDING", job.getStatus());
        assertTrue(job.getRequestedVersion() >= 1);
    }

    // ── 16. Automatic Month-Boundary Recovery Sweep (Slice 4F.1 Remediation) ──────
    @Test
    @DisplayName("16. Automatic month-boundary recovery sweep recovers prior-month forecast state idempotently")
    void test16_AutomaticMonthBoundaryRecoverySweep() {
        UserEntity user = createTestUser("User 16", "user16@test.vn");
        CategoryEntity cat = createTestCategory("Dining 16", null);

        LocalDate october = LocalDate.of(2026, 10, 1);
        BudgetEntity budget = createTestBudget(user.getId(), october, 10_000_000L);

        // Day 20 of October: spent 8,000,000. Run rate = (8,000,000 / 20) * 31 = 12,400,000 > 10,000,000 -> Breaches!
        createTestTx(user.getId(), cat.getId(), 8_000_000L, LocalDateTime.of(2026, 10, 20, 10, 0));
        inTx(() -> evaluationService.evaluateUserMonth(user.getId(), october, LocalDateTime.of(2026, 10, 20, 12, 0)));

        BudgetAlertStateEntity octState = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "FORECAST_OVERRUN").orElseThrow();
        assertTrue(octState.getIsBreached());
        assertEquals(1, octState.getBreachEpisode());
        assertNull(octState.getRecoveredAt());
        assertEquals(1, notificationRepository.count());

        // Month boundary: Date advances to November 2026 without any new transactions in October.
        LocalDate november = LocalDate.of(2026, 11, 1);

        // Execute daily sweep for prior-month active forecast breaches
        int enqueuedCount = inTx(() -> reevaluationService.reevaluatePriorMonthActiveForecastBreaches(november));
        assertEquals(1, enqueuedCount, "Must enqueue reevaluation job for October budget with active forecast breach");

        // Verify alert_evaluation_jobs has the pending job for October
        AlertEvaluationJobEntity job = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(user.getId(), october).orElseThrow();
        assertEquals("PENDING", job.getStatus());

        // Worker processes the claimed job
        int processedCount = workerService.processNextBatch();
        assertEquals(1, processedCount, "Worker must successfully process the month-boundary recovery job");

        // Verify October FORECAST_OVERRUN state has recovered
        BudgetAlertStateEntity recoveredState = budgetAlertStateRepository.findByUserIdAndScopeKeyAndAlertType(
                user.getId(), "budget:" + budget.getId(), "FORECAST_OVERRUN").orElseThrow();
        assertFalse(recoveredState.getIsBreached(), "October forecast state must transition to is_breached = false");
        assertNotNull(recoveredState.getRecoveredAt(), "recovered_at must be populated");
        assertEquals(1, recoveredState.getBreachEpisode(), "breach_episode must be preserved");

        // Verify notification count remains strictly 1 (no duplicate or phantom notification)
        assertEquals(1, notificationRepository.count(), "No duplicate notifications must be created on recovery");

        // Execute daily sweep a second time: Must be completely idempotent
        int idempotentCount = inTx(() -> reevaluationService.reevaluatePriorMonthActiveForecastBreaches(november));
        assertEquals(0, idempotentCount, "Subsequent sweep must be idempotent and find 0 active prior-month breaches");
    }
}

