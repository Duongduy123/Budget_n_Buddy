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
import com.budgetbuddy.budget.BudgetRepository;
import com.budgetbuddy.category.CategoryRepository;
import com.budgetbuddy.event.GroupBudgetRepository;
import com.budgetbuddy.notification.NotificationRepository;
import com.budgetbuddy.push.PushSubscriptionRepository;
import com.budgetbuddy.transaction.TransactionRepository;
import com.budgetbuddy.auth.UserRepository;
import jakarta.persistence.EntityManager;
import jakarta.persistence.EntityManagerFactory;
import jakarta.persistence.PersistenceException;
import org.hibernate.cfg.AvailableSettings;
import org.hibernate.cfg.Configuration;
import org.junit.jupiter.api.*;
import org.springframework.data.jpa.repository.support.JpaRepositoryFactory;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.*;

/**
 * Focused PostgreSQL 16 Persistence Integration Test for Slice 4A:
 * - BudgetAlertStateEntity & BudgetAlertStateRepository
 * - NotificationEntity & NotificationRepository
 * - AlertEvaluationJobEntity & AlertEvaluationJobRepository
 * - PushSubscriptionEntity & PushSubscriptionRepository
 *
 * Runs strictly against the isolated test database ("budgetbuddy_testdb") with Hibernate ddl-auto=validate.
 */
public class AlertAndNotificationPersistenceIntegrationTest {

    private static final String SAFE_TEST_DB_NAME = "budgetbuddy_testdb";
    private static final String SAFE_TEST_DB_URL = "jdbc:postgresql://localhost:5432/" + SAFE_TEST_DB_NAME;
    private static final String USER = "budgetbuddy";
    private static final String PASS = "budgetbuddy_secret";

    private static EntityManagerFactory emf;
    private EntityManager em;

    private UserRepository userRepository;
    private CategoryRepository categoryRepository;
    private BudgetRepository budgetRepository;
    private GroupBudgetRepository groupBudgetRepository;
    private TransactionRepository transactionRepository;

    private BudgetAlertStateRepository budgetAlertStateRepository;
    private NotificationRepository notificationRepository;
    private AlertEvaluationJobRepository alertEvaluationJobRepository;
    private PushSubscriptionRepository pushSubscriptionRepository;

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

        // Slice 4A Entities:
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
        groupBudgetRepository = repoFactory.getRepository(GroupBudgetRepository.class);
        transactionRepository = repoFactory.getRepository(TransactionRepository.class);

        budgetAlertStateRepository = repoFactory.getRepository(BudgetAlertStateRepository.class);
        notificationRepository = repoFactory.getRepository(NotificationRepository.class);
        alertEvaluationJobRepository = repoFactory.getRepository(AlertEvaluationJobRepository.class);
        pushSubscriptionRepository = repoFactory.getRepository(PushSubscriptionRepository.class);

        // Clean tables in safe dependency order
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

    private UserEntity createTestUser(String name, String email) {
        UserEntity user = new UserEntity(name, email, "hashed_pw");
        return userRepository.save(user);
    }

    private CategoryEntity createTestCategory(String name) {
        CategoryEntity cat = new CategoryEntity(name, true);
        return categoryRepository.save(cat);
    }

    private BudgetEntity createTestBudget(Integer userId, LocalDate month, Long limit) {
        BudgetEntity budget = new BudgetEntity(userId, month, limit);
        return budgetRepository.save(budget);
    }

    private GroupBudgetEntity createTestGroupBudget(Integer ownerId, Long limit) {
        GroupBudgetEntity gb = new GroupBudgetEntity(ownerId, limit);
        gb.setName("Test group"); // V16: name and tag are required
        gb.setTag("OTHER");
        return groupBudgetRepository.save(gb);
    }

    // 1. Hibernate schema validation for all four entities
    @Test
    @DisplayName("1. Hibernate schema validation confirms exact PostgreSQL 16 V1 mapping for all 4 entities")
    void testHibernateSchemaValidation() {
        assertNotNull(emf);
    }

    // 2. Persist and reload BudgetAlertState
    @Test
    @DisplayName("2. Persist and reload BudgetAlertStateEntity with database-managed audit timestamps")
    void testPersistAndReloadBudgetAlertState() {
        em.getTransaction().begin();
        UserEntity user = createTestUser("Alert User", "alert_user@test.vn");
        BudgetEntity budget = createTestBudget(user.getId(), LocalDate.of(2026, 11, 1), 10000000L);

        BudgetAlertStateEntity state = new BudgetAlertStateEntity(
                user.getId(),
                "BUDGET",
                "budget:" + budget.getId(),
                budget.getId(),
                null,
                null,
                "FORECAST_OVERRUN"
        );
        state.setIsBreached(true);
        state.setBreachEpisode(1);
        LocalDateTime evaluatedTime = LocalDateTime.now().minusMinutes(5);
        state.setLastEvaluatedAt(evaluatedTime);
        state.setBreachedSince(evaluatedTime);

        BudgetAlertStateEntity saved = budgetAlertStateRepository.save(state);
        em.getTransaction().commit();
        em.clear();

        Optional<BudgetAlertStateEntity> reloaded = budgetAlertStateRepository.findById(saved.getId());
        assertTrue(reloaded.isPresent());
        BudgetAlertStateEntity entity = reloaded.get();
        assertEquals(user.getId(), entity.getUserId());
        assertEquals("BUDGET", entity.getScopeType());
        assertEquals("budget:" + budget.getId(), entity.getScopeKey());
        assertEquals(budget.getId(), entity.getBudgetId());
        assertNull(entity.getCategoryId());
        assertNull(entity.getGroupBudgetId());
        assertEquals("FORECAST_OVERRUN", entity.getAlertType());
        assertTrue(entity.getIsBreached());
        assertEquals(1, entity.getBreachEpisode());
        assertNotNull(entity.getCreatedAt());
        assertNotNull(entity.getUpdatedAt());
        assertNotNull(entity.getLastEvaluatedAt());
        assertNotNull(entity.getBreachedSince());
    }

    // 3. Valid BUDGET/CATEGORY/GROUP scope combinations
    @Test
    @DisplayName("3. Valid BUDGET, CATEGORY, and GROUP scope combinations persist successfully")
    void testValidAlertScopeCombinations() {
        em.getTransaction().begin();
        UserEntity user = createTestUser("Scope User", "scope_user@test.vn");
        CategoryEntity category = createTestCategory("Ăn uống");
        BudgetEntity budget = createTestBudget(user.getId(), LocalDate.of(2026, 11, 1), 12000000L);
        GroupBudgetEntity groupBudget = createTestGroupBudget(user.getId(), 20000000L);

        // Scope 1: BUDGET (budget_id NOT NULL, category_id NULL, group_budget_id NULL)
        BudgetAlertStateEntity budgetScope = new BudgetAlertStateEntity(
                user.getId(), "BUDGET", "budget:" + budget.getId(),
                budget.getId(), null, null, "FORECAST_OVERRUN"
        );
        budgetAlertStateRepository.save(budgetScope);

        // Scope 2: CATEGORY (budget_id NOT NULL, category_id NOT NULL, group_budget_id NULL)
        BudgetAlertStateEntity categoryScope = new BudgetAlertStateEntity(
                user.getId(), "CATEGORY", "category:" + category.getId(),
                budget.getId(), null, category.getId(), "FORECAST_OVERRUN"
        );
        budgetAlertStateRepository.save(categoryScope);

        // Scope 3: GROUP (budget_id NULL, category_id NULL, group_budget_id NOT NULL)
        BudgetAlertStateEntity groupScope = new BudgetAlertStateEntity(
                user.getId(), "GROUP", "group:" + groupBudget.getId(),
                null, groupBudget.getId(), null, "FORECAST_OVERRUN"
        );
        budgetAlertStateRepository.save(groupScope);

        em.getTransaction().commit();
        em.clear();

        List<BudgetAlertStateEntity> userStates = budgetAlertStateRepository.findByUserId(user.getId());
        assertEquals(3, userStates.size());
    }

    // 4. Reject invalid alert scope/FK combinations
    @Test
    @DisplayName("4. Database constraint chk_alert_scope_fk_shape rejects mismatched scope and FK shapes")
    void testRejectInvalidAlertScopeCombinations() {
        em.getTransaction().begin();
        UserEntity user = createTestUser("Invalid Scope", "inv_scope@test.vn");
        BudgetEntity budget = createTestBudget(user.getId(), LocalDate.of(2026, 11, 1), 5000000L);
        CategoryEntity cat = createTestCategory("Mua sắm");

        // Scope BUDGET but category_id IS NOT NULL -> violates chk_alert_scope_fk_shape
        BudgetAlertStateEntity invalidBudget = new BudgetAlertStateEntity(
                user.getId(), "BUDGET", "bad_budget_scope",
                budget.getId(), null, cat.getId(), "FORECAST_OVERRUN"
        );

        assertThrows(PersistenceException.class, () -> {
            budgetAlertStateRepository.save(invalidBudget);
            em.flush();
        });
        em.getTransaction().rollback();

        // Scope CATEGORY but category_id IS NULL -> violates chk_alert_scope_fk_shape
        em.getTransaction().begin();
        BudgetAlertStateEntity invalidCategory = new BudgetAlertStateEntity(
                user.getId(), "CATEGORY", "bad_cat_scope",
                budget.getId(), null, null, "FORECAST_OVERRUN"
        );
        assertThrows(PersistenceException.class, () -> {
            budgetAlertStateRepository.save(invalidCategory);
            em.flush();
        });
        em.getTransaction().rollback();

        // Scope GROUP but group_budget_id IS NULL -> violates chk_alert_scope_fk_shape
        em.getTransaction().begin();
        BudgetAlertStateEntity invalidGroup = new BudgetAlertStateEntity(
                user.getId(), "GROUP", "bad_group_scope",
                null, null, null, "FORECAST_OVERRUN"
        );
        assertThrows(PersistenceException.class, () -> {
            budgetAlertStateRepository.save(invalidGroup);
            em.flush();
        });
        em.getTransaction().rollback();

        // Invalid scope type string -> violates chk_alert_scope_type
        em.getTransaction().begin();
        BudgetAlertStateEntity invalidType = new BudgetAlertStateEntity(
                user.getId(), "INVALID_TYPE", "bad_type",
                budget.getId(), null, null, "FORECAST_OVERRUN"
        );
        assertThrows(PersistenceException.class, () -> {
            budgetAlertStateRepository.save(invalidType);
            em.flush();
        });
        em.getTransaction().rollback();
    }

    // 5. Alert scope uniqueness
    @Test
    @DisplayName("5. UNIQUE constraint uq_alert_states_user_scope_type rejects duplicate user_id, scope_key, alert_type")
    void testAlertScopeUniqueness() {
        em.getTransaction().begin();
        UserEntity user = createTestUser("Unique Alert", "uniq_alert@test.vn");
        BudgetEntity budget = createTestBudget(user.getId(), LocalDate.of(2026, 11, 1), 6000000L);

        BudgetAlertStateEntity alert1 = new BudgetAlertStateEntity(
                user.getId(), "BUDGET", "budget:" + budget.getId(),
                budget.getId(), null, null, "FORECAST_OVERRUN"
        );
        budgetAlertStateRepository.save(alert1);
        em.flush();

        BudgetAlertStateEntity alert2 = new BudgetAlertStateEntity(
                user.getId(), "BUDGET", "budget:" + budget.getId(),
                budget.getId(), null, null, "FORECAST_OVERRUN"
        );

        assertThrows(PersistenceException.class, () -> {
            budgetAlertStateRepository.save(alert2);
            em.flush();
        });
        em.getTransaction().rollback();
    }

    // 6. Nonnegative breach_episode
    @Test
    @DisplayName("6. Database constraint chk_alert_breach_episode rejects breach_episode < 0")
    void testNonnegativeBreachEpisode() {
        em.getTransaction().begin();
        UserEntity user = createTestUser("Breach User", "breach_ep@test.vn");
        BudgetEntity budget = createTestBudget(user.getId(), LocalDate.of(2026, 11, 1), 7000000L);

        BudgetAlertStateEntity negativeEpisode = new BudgetAlertStateEntity(
                user.getId(), "BUDGET", "budget:" + budget.getId(),
                budget.getId(), null, null, "FORECAST_OVERRUN"
        );
        negativeEpisode.setBreachEpisode(-1);

        assertThrows(PersistenceException.class, () -> {
            budgetAlertStateRepository.save(negativeEpisode);
            em.flush();
        });
        em.getTransaction().rollback();
    }

    // 7. Persist Notification with valid alert state
    @Test
    @DisplayName("7. Persist and reload NotificationEntity linked to a valid alert state")
    void testPersistNotificationWithValidAlertState() {
        em.getTransaction().begin();
        UserEntity user = createTestUser("Notif User", "notif_user@test.vn");
        BudgetEntity budget = createTestBudget(user.getId(), LocalDate.of(2026, 11, 1), 8000000L);

        BudgetAlertStateEntity alertState = new BudgetAlertStateEntity(
                user.getId(), "BUDGET", "budget:" + budget.getId(),
                budget.getId(), null, null, "FORECAST_OVERRUN"
        );
        alertState = budgetAlertStateRepository.save(alertState);
        em.flush();

        NotificationEntity notif = new NotificationEntity(
                user.getId(),
                alertState.getId(),
                1,
                "BUDGET_OVERRUN_WARNING",
                "Cảnh báo vượt ngân sách",
                "Ngân sách tháng 11 của bạn dự kiến sẽ vượt 15% hạn mức."
        );
        notif.setBudgetId(budget.getId());
        notif.setObservedAmount(7500000L);
        notif.setThresholdAmount(8000000L);
        notif.setForecastAmount(9200000L);

        NotificationEntity saved = notificationRepository.save(notif);
        em.getTransaction().commit();
        em.clear();

        Optional<NotificationEntity> found = notificationRepository.findById(saved.getId());
        assertTrue(found.isPresent());
        NotificationEntity entity = found.get();
        assertEquals(user.getId(), entity.getUserId());
        assertEquals(alertState.getId(), entity.getAlertStateId());
        assertEquals(1, entity.getBreachEpisode());
        assertEquals("PENDING", entity.getStatus());
        assertEquals("PUSH", entity.getChannel());
        assertEquals(0, entity.getAttemptCount());
        assertEquals(5, entity.getMaxAttempts());
        assertEquals(7500000L, entity.getObservedAmount());
        assertEquals(8000000L, entity.getThresholdAmount());
        assertEquals(9200000L, entity.getForecastAmount());
        assertNotNull(entity.getCreatedAt());
        assertNotNull(entity.getUpdatedAt());
        assertNull(entity.getSentAt());
        assertNull(entity.getReadAt());
    }

    // 8. Notification uniqueness per alert-state episode
    @Test
    @DisplayName("8. UNIQUE constraint uq_notifications_state_episode enforces at most one notification per alert episode")
    void testNotificationUniquenessPerAlertStateEpisode() {
        em.getTransaction().begin();
        UserEntity user = createTestUser("Episode Uniq", "ep_uniq@test.vn");
        BudgetEntity budget = createTestBudget(user.getId(), LocalDate.of(2026, 11, 1), 5000000L);

        BudgetAlertStateEntity alertState = budgetAlertStateRepository.save(new BudgetAlertStateEntity(
                user.getId(), "BUDGET", "budget:" + budget.getId(),
                budget.getId(), null, null, "FORECAST_OVERRUN"
        ));
        em.flush();

        NotificationEntity notif1 = new NotificationEntity(
                user.getId(), alertState.getId(), 1,
                "OVERRUN", "Cảnh báo 1", "Tin nhắn 1"
        );
        notificationRepository.save(notif1);
        em.flush();

        NotificationEntity notif2 = new NotificationEntity(
                user.getId(), alertState.getId(), 1, // duplicate breach_episode for same alert_state_id
                "OVERRUN", "Cảnh báo 2", "Tin nhắn 2"
        );

        assertThrows(PersistenceException.class, () -> {
            notificationRepository.save(notif2);
            em.flush();
        });
        em.getTransaction().rollback();
    }

    // 9. Reject invalid notification status
    @Test
    @DisplayName("9. Database constraint chk_notifications_status rejects invalid statuses (e.g. PROCESSING)")
    void testRejectInvalidNotificationStatus() {
        em.getTransaction().begin();
        UserEntity user = createTestUser("Status User", "status_user@test.vn");
        BudgetEntity budget = createTestBudget(user.getId(), LocalDate.of(2026, 11, 1), 5000000L);

        BudgetAlertStateEntity alertState = budgetAlertStateRepository.save(new BudgetAlertStateEntity(
                user.getId(), "BUDGET", "budget:" + budget.getId(),
                budget.getId(), null, null, "FORECAST_OVERRUN"
        ));
        em.flush();

        NotificationEntity invalidStatus = new NotificationEntity(
                user.getId(), alertState.getId(), 1,
                "OVERRUN", "Title", "Message"
        );
        invalidStatus.setStatus("PROCESSING"); // Disallowed by V1 check constraint

        assertThrows(PersistenceException.class, () -> {
            notificationRepository.save(invalidStatus);
            em.flush();
        });
        em.getTransaction().rollback();
    }

    // 10. Attempt count and max_attempts constraints
    @Test
    @DisplayName("10. Delivery attempt constraints enforce max_attempts <= 5, attempt_count >= 0 and attempt_count <= max_attempts")
    void testAttemptCountAndMaxAttemptsConstraints() {
        em.getTransaction().begin();
        UserEntity user = createTestUser("Attempts User", "attempts@test.vn");
        BudgetEntity budget = createTestBudget(user.getId(), LocalDate.of(2026, 11, 1), 5000000L);

        BudgetAlertStateEntity alertState = budgetAlertStateRepository.save(new BudgetAlertStateEntity(
                user.getId(), "BUDGET", "budget:" + budget.getId(),
                budget.getId(), null, null, "FORECAST_OVERRUN"
        ));
        em.flush();

        // 1. max_attempts > 5 (violates chk_notification_max_attempts_cap)
        NotificationEntity overCap = new NotificationEntity(user.getId(), alertState.getId(), 1, "T", "T", "M");
        overCap.setMaxAttempts(6);
        assertThrows(PersistenceException.class, () -> {
            notificationRepository.save(overCap);
            em.flush();
        });
        em.getTransaction().rollback();

        // 2. attempt_count > max_attempts (violates chk_notification_attempt_limit)
        em.getTransaction().begin();
        NotificationEntity overLimit = new NotificationEntity(user.getId(), alertState.getId(), 1, "T", "T", "M");
        overLimit.setMaxAttempts(3);
        overLimit.setAttemptCount(4);
        assertThrows(PersistenceException.class, () -> {
            notificationRepository.save(overLimit);
            em.flush();
        });
        em.getTransaction().rollback();

        // 3. attempt_count < 0 (violates chk_notifications_attempts)
        em.getTransaction().begin();
        NotificationEntity negativeAttempts = new NotificationEntity(user.getId(), alertState.getId(), 1, "T", "T", "M");
        negativeAttempts.setAttemptCount(-1);
        assertThrows(PersistenceException.class, () -> {
            notificationRepository.save(negativeAttempts);
            em.flush();
        });
        em.getTransaction().rollback();
    }

    // 11. Nullable monetary snapshots and optional references
    @Test
    @DisplayName("11. NotificationEntity supports nullable monetary snapshots and optional contextual references")
    void testNullableMonetarySnapshotsAndOptionalReferences() {
        em.getTransaction().begin();
        UserEntity user = createTestUser("Null Mon User", "nullmon@test.vn");
        BudgetEntity budget = createTestBudget(user.getId(), LocalDate.of(2026, 11, 1), 5000000L);

        BudgetAlertStateEntity alertState = budgetAlertStateRepository.save(new BudgetAlertStateEntity(
                user.getId(), "BUDGET", "budget:" + budget.getId(),
                budget.getId(), null, null, "FORECAST_OVERRUN"
        ));
        em.flush();

        // All nullable monetary fields and optional foreign keys left null
        NotificationEntity bareNotification = new NotificationEntity(
                user.getId(), alertState.getId(), 0, "SYSTEM_INFO", "Thông báo", "Nội dung"
        );
        NotificationEntity saved = notificationRepository.save(bareNotification);
        em.getTransaction().commit();
        em.clear();

        NotificationEntity reloaded = notificationRepository.findById(saved.getId()).orElseThrow();
        assertNull(reloaded.getObservedAmount());
        assertNull(reloaded.getThresholdAmount());
        assertNull(reloaded.getForecastAmount());
        assertNull(reloaded.getBudgetId());
        assertNull(reloaded.getGroupBudgetId());
        assertNull(reloaded.getCategoryId());
        assertNull(reloaded.getSourceTransactionId());
        assertNull(reloaded.getProviderMessageId());
        assertNull(reloaded.getLastError());
    }

    // 12. Persist AlertEvaluationJob
    @Test
    @DisplayName("12. Persist and reload AlertEvaluationJobEntity with defaults")
    void testPersistAlertEvaluationJob() {
        em.getTransaction().begin();
        UserEntity user = createTestUser("Job User", "job_user@test.vn");
        LocalDate month = LocalDate.of(2026, 12, 1);

        AlertEvaluationJobEntity job = new AlertEvaluationJobEntity(user.getId(), month);
        AlertEvaluationJobEntity saved = alertEvaluationJobRepository.save(job);
        em.getTransaction().commit();
        em.clear();

        Optional<AlertEvaluationJobEntity> found = alertEvaluationJobRepository.findById(saved.getId());
        assertTrue(found.isPresent());
        AlertEvaluationJobEntity entity = found.get();
        assertEquals(user.getId(), entity.getUserId());
        assertEquals(month, entity.getBudgetMonth());
        assertEquals(1, entity.getRequestedVersion());
        assertEquals(0, entity.getProcessedVersion());
        assertEquals("PENDING", entity.getStatus());
        assertEquals(0, entity.getAttemptCount());
        assertNotNull(entity.getCreatedAt());
        assertNotNull(entity.getUpdatedAt());
    }

    // 13. Reject non-first-day budget_month
    @Test
    @DisplayName("13. Database constraint chk_aeb_month_first_day rejects non-first-day budget_month")
    void testRejectNonFirstDayBudgetMonth() {
        em.getTransaction().begin();
        UserEntity user = createTestUser("Day Job", "day_job@test.vn");
        LocalDate midMonth = LocalDate.of(2026, 12, 15); // Day is 15, not 1!

        AlertEvaluationJobEntity midMonthJob = new AlertEvaluationJobEntity(user.getId(), midMonth);

        assertThrows(PersistenceException.class, () -> {
            alertEvaluationJobRepository.save(midMonthJob);
            em.flush();
        });
        em.getTransaction().rollback();
    }

    // 14. Enforce unique (user_id, budget_month)
    @Test
    @DisplayName("14. UNIQUE constraint uq_alert_jobs_user_month rejects multiple jobs for same user and month")
    void testEnforceUniqueUserAndBudgetMonthForJob() {
        em.getTransaction().begin();
        UserEntity user = createTestUser("Uniq Job", "uniq_job@test.vn");
        LocalDate month = LocalDate.of(2026, 12, 1);

        AlertEvaluationJobEntity job1 = new AlertEvaluationJobEntity(user.getId(), month);
        alertEvaluationJobRepository.save(job1);
        em.flush();

        AlertEvaluationJobEntity job2 = new AlertEvaluationJobEntity(user.getId(), month);

        assertThrows(PersistenceException.class, () -> {
            alertEvaluationJobRepository.save(job2);
            em.flush();
        });
        em.getTransaction().rollback();
    }

    // 15. Reject invalid requested/processed versions
    @Test
    @DisplayName("15. Version constraints enforce requested_version >= 1 and 0 <= processed_version <= requested_version")
    void testRejectInvalidRequestedAndProcessedVersions() {
        em.getTransaction().begin();
        UserEntity user = createTestUser("Version User", "ver_user@test.vn");
        LocalDate month = LocalDate.of(2026, 12, 1);

        // 1. requested_version < 1 (violates chk_aeb_requested_version)
        AlertEvaluationJobEntity zeroReq = new AlertEvaluationJobEntity(user.getId(), month, 0, 0, "PENDING");
        assertThrows(PersistenceException.class, () -> {
            alertEvaluationJobRepository.save(zeroReq);
            em.flush();
        });
        em.getTransaction().rollback();

        // 2. processed_version > requested_version (violates chk_processed_version)
        em.getTransaction().begin();
        AlertEvaluationJobEntity procExceedsReq = new AlertEvaluationJobEntity(user.getId(), month, 2, 3, "PENDING");
        assertThrows(PersistenceException.class, () -> {
            alertEvaluationJobRepository.save(procExceedsReq);
            em.flush();
        });
        em.getTransaction().rollback();

        // 3. processed_version < 0 (violates chk_processed_version)
        em.getTransaction().begin();
        AlertEvaluationJobEntity negativeProc = new AlertEvaluationJobEntity(user.getId(), month, 2, -1, "PENDING");
        assertThrows(PersistenceException.class, () -> {
            alertEvaluationJobRepository.save(negativeProc);
            em.flush();
        });
        em.getTransaction().rollback();

        // 4. attempt_count < 0 (violates chk_aeb_attempt_count)
        em.getTransaction().begin();
        AlertEvaluationJobEntity negAttempts = new AlertEvaluationJobEntity(user.getId(), month);
        negAttempts.setAttemptCount(-1);
        assertThrows(PersistenceException.class, () -> {
            alertEvaluationJobRepository.save(negAttempts);
            em.flush();
        });
        em.getTransaction().rollback();
    }

    // 16. Persist PushSubscription with synthetic values & verify toString redaction
    @Test
    @DisplayName("16. Persist PushSubscriptionEntity with synthetic values and verify sensitive field masking in toString()")
    void testPersistPushSubscriptionWithSyntheticValues() {
        em.getTransaction().begin();
        UserEntity user = createTestUser("Push User", "push_user@test.vn");

        String syntheticToken = "fcm-synthetic-device-token-12345";

        PushSubscriptionEntity sub = new PushSubscriptionEntity(
                user.getId(),
                syntheticToken,
                "WEB",
                "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"
        );

        PushSubscriptionEntity saved = pushSubscriptionRepository.save(sub);
        em.getTransaction().commit();
        em.clear();

        PushSubscriptionEntity reloaded = pushSubscriptionRepository.findById(saved.getId()).orElseThrow();
        assertEquals(user.getId(), reloaded.getUserId());
        assertEquals(syntheticToken, reloaded.getFcmToken());
        assertEquals("WEB", reloaded.getDeviceType());
        assertEquals("Mozilla/5.0 (Windows NT 10.0; Win64; x64)", reloaded.getUserAgent());
        assertNotNull(reloaded.getCreatedAt());
        assertNotNull(reloaded.getUpdatedAt());

        // Verify security toString redaction
        String stringRep = reloaded.toString();
        assertFalse(stringRep.contains(syntheticToken), "toString() must NOT contain raw token");
        assertTrue(stringRep.contains("[REDACTED]"), "toString() must mask sensitive token with [REDACTED]");
    }

    // 17. Enforce unique push endpoint
    @Test
    @DisplayName("17. UNIQUE constraint uq_push_subscriptions_endpoint enforces endpoint uniqueness")
    void testEnforceUniquePushEndpoint() {
        em.getTransaction().begin();
        UserEntity user1 = createTestUser("Push User 1", "push1@test.vn");
        UserEntity user2 = createTestUser("Push User 2", "push2@test.vn");

        String sharedEndpoint = "https://push.example.com/unique-endpoint-target";

        PushSubscriptionEntity sub1 = new PushSubscriptionEntity(user1.getId(), sharedEndpoint, "WEB", null);
        pushSubscriptionRepository.save(sub1);
        em.flush();

        PushSubscriptionEntity sub2 = new PushSubscriptionEntity(user2.getId(), sharedEndpoint, "WEB", null);

        assertThrows(PersistenceException.class, () -> {
            pushSubscriptionRepository.save(sub2);
            em.flush();
        });
        em.getTransaction().rollback();
    }

    // 18. Verify relevant FK deletion behavior
    @Test
    @DisplayName("18. Referential deletion behavior: User CASCADE deletes alerts/notifs/jobs/subscriptions; contextual FKs SET NULL")
    void testReferentialDeletionBehavior() {
        em.getTransaction().begin();
        UserEntity user = createTestUser("Cascade User", "cascade@test.vn");
        CategoryEntity category = createTestCategory("Ăn uống");
        BudgetEntity budget = createTestBudget(user.getId(), LocalDate.of(2026, 11, 1), 5000000L);
        GroupBudgetEntity groupBudget = createTestGroupBudget(user.getId(), 10000000L);

        TransactionEntity tx = new TransactionEntity(
                user.getId(), category.getId(), 250000L, LocalDateTime.now(), "Ăn trưa", "MANUAL", null
        );
        tx = transactionRepository.save(tx);

        BudgetAlertStateEntity alertState = budgetAlertStateRepository.save(new BudgetAlertStateEntity(
                user.getId(), "BUDGET", "budget:" + budget.getId(),
                budget.getId(), null, null, "FORECAST_OVERRUN"
        ));

        NotificationEntity notif = new NotificationEntity(
                user.getId(), alertState.getId(), 1, "OVERRUN", "Title", "Message"
        );
        notif.setBudgetId(budget.getId());
        notif.setGroupBudgetId(groupBudget.getId());
        notif.setCategoryId(category.getId());
        notif.setSourceTransactionId(tx.getId());
        notif = notificationRepository.save(notif);

        AlertEvaluationJobEntity job = alertEvaluationJobRepository.save(
                new AlertEvaluationJobEntity(user.getId(), LocalDate.of(2026, 11, 1))
        );

        PushSubscriptionEntity sub = pushSubscriptionRepository.save(
                new PushSubscriptionEntity(user.getId(), "https://push.com/cascade-endpoint", "WEB", null)
        );

        em.getTransaction().commit();
        em.clear();

        // Test ON DELETE SET NULL on notifications when source transaction is deleted
        em.getTransaction().begin();
        transactionRepository.deleteById(tx.getId());
        em.getTransaction().commit();
        em.clear();

        NotificationEntity notifAfterTxDelete = notificationRepository.findById(notif.getId()).orElseThrow();
        assertNull(notifAfterTxDelete.getSourceTransactionId(), "Deleting transaction must SET NULL on notification");
        assertEquals(alertState.getId(), notifAfterTxDelete.getAlertStateId());

        // Test ON DELETE CASCADE when User is deleted
        em.getTransaction().begin();
        userRepository.deleteById(user.getId());
        em.getTransaction().commit();
        em.clear();

        assertFalse(budgetAlertStateRepository.findById(alertState.getId()).isPresent());
        assertFalse(notificationRepository.findById(notif.getId()).isPresent());
        assertFalse(alertEvaluationJobRepository.findById(job.getId()).isPresent());
        assertFalse(pushSubscriptionRepository.findById(sub.getId()).isPresent());
    }

    // 19. Database-authoritative audit timestamps
    @Test
    @DisplayName("19. Database-authoritative audit triggers populate created_at and advance updated_at on modification")
    void testDatabaseAuthoritativeAuditTimestamps() throws InterruptedException {
        em.getTransaction().begin();
        UserEntity user = createTestUser("Audit User", "audit_notif@test.vn");

        PushSubscriptionEntity sub = new PushSubscriptionEntity(
                user.getId(), "https://push.com/audit-endpoint", "WEB", "Agent"
        );
        sub = pushSubscriptionRepository.save(sub);
        em.getTransaction().commit();
        em.clear();

        PushSubscriptionEntity inserted = pushSubscriptionRepository.findById(sub.getId()).orElseThrow();
        LocalDateTime initialCreatedAt = inserted.getCreatedAt();
        LocalDateTime initialUpdatedAt = inserted.getUpdatedAt();
        assertNotNull(initialCreatedAt);
        assertNotNull(initialUpdatedAt);

        // Wait brief interval to prove updated_at advances
        Thread.sleep(50);

        em.getTransaction().begin();
        inserted.setUserAgent("Updated Agent 2.0");
        pushSubscriptionRepository.save(inserted);
        em.getTransaction().commit();
        em.clear();

        PushSubscriptionEntity updated = pushSubscriptionRepository.findById(sub.getId()).orElseThrow();
        assertEquals(initialCreatedAt, updated.getCreatedAt(), "created_at must be immutable");
        assertTrue(updated.getUpdatedAt().isAfter(initialUpdatedAt), "updated_at must advance on update");
    }

    // 20. Persist and reload nullable lease/retry/read timestamps
    @Test
    @DisplayName("20. Persist and reload nullable lease, retry, evaluation, and read timestamps across all entities")
    void testPersistAndReloadNullableTimestamps() {
        em.getTransaction().begin();
        UserEntity user = createTestUser("Timestamps User", "time_user@test.vn");
        BudgetEntity budget = createTestBudget(user.getId(), LocalDate.of(2026, 11, 1), 5000000L);

        LocalDateTime t1 = LocalDateTime.of(2026, 11, 1, 10, 0, 0);
        LocalDateTime t2 = LocalDateTime.of(2026, 11, 1, 10, 15, 0);
        LocalDateTime t3 = LocalDateTime.of(2026, 11, 1, 10, 30, 0);
        LocalDateTime t4 = LocalDateTime.of(2026, 11, 1, 10, 45, 0);

        // BudgetAlertStateEntity timestamps
        BudgetAlertStateEntity alert = new BudgetAlertStateEntity(
                user.getId(), "BUDGET", "budget:" + budget.getId(),
                budget.getId(), null, null, "FORECAST_OVERRUN"
        );
        alert.setBreachedSince(t1);
        alert.setRecoveredAt(t2);
        alert.setLastEvaluatedAt(t3);
        alert = budgetAlertStateRepository.save(alert);

        // NotificationEntity timestamps
        NotificationEntity notif = new NotificationEntity(
                user.getId(), alert.getId(), 1, "WARNING", "Title", "Msg"
        );
        notif.setNextAttemptAt(t1);
        notif.setProcessingLeaseUntil(t2);
        notif.setSentAt(t3);
        notif.setReadAt(t4);
        notif = notificationRepository.save(notif);

        // AlertEvaluationJobEntity timestamps
        AlertEvaluationJobEntity job = new AlertEvaluationJobEntity(user.getId(), LocalDate.of(2026, 11, 1));
        job.setAvailableAt(t1);
        job.setLockedUntil(t2);
        job = alertEvaluationJobRepository.save(job);

        // PushSubscriptionEntity timestamps
        PushSubscriptionEntity sub = new PushSubscriptionEntity(
                user.getId(), "https://push.com/time-endpoint", "WEB", null
        );
        sub.setLastSuccessAt(t3);
        sub = pushSubscriptionRepository.save(sub);

        em.getTransaction().commit();
        em.clear();

        // Reload and verify
        BudgetAlertStateEntity reloadedAlert = budgetAlertStateRepository.findById(alert.getId()).orElseThrow();
        assertEquals(t1, reloadedAlert.getBreachedSince());
        assertEquals(t2, reloadedAlert.getRecoveredAt());
        assertEquals(t3, reloadedAlert.getLastEvaluatedAt());

        NotificationEntity reloadedNotif = notificationRepository.findById(notif.getId()).orElseThrow();
        assertEquals(t1, reloadedNotif.getNextAttemptAt());
        assertEquals(t2, reloadedNotif.getProcessingLeaseUntil());
        assertEquals(t3, reloadedNotif.getSentAt());
        assertEquals(t4, reloadedNotif.getReadAt());

        AlertEvaluationJobEntity reloadedJob = alertEvaluationJobRepository.findById(job.getId()).orElseThrow();
        assertEquals(t1, reloadedJob.getAvailableAt());
        assertEquals(t2, reloadedJob.getLockedUntil());

        PushSubscriptionEntity reloadedSub = pushSubscriptionRepository.findById(sub.getId()).orElseThrow();
        assertEquals(t3, reloadedSub.getLastSuccessAt());
    }
}
