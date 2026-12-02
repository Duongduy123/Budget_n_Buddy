package com.budgetbuddy;

import com.budgetbuddy.transaction.dto.ParsedExpenseDto;
import com.budgetbuddy.alert.AlertEvaluationJobEntity;
import com.budgetbuddy.budget.BudgetCategoryLimitEntity;
import com.budgetbuddy.budget.BudgetCategoryLimitId;
import com.budgetbuddy.budget.BudgetEntity;
import com.budgetbuddy.category.CategoryEntity;
import com.budgetbuddy.transaction.TransactionEntity;
import com.budgetbuddy.auth.UserEntity;
import com.budgetbuddy.alert.AlertEvaluationJobRepository;
import com.budgetbuddy.budget.BudgetCategoryLimitRepository;
import com.budgetbuddy.budget.BudgetRepository;
import com.budgetbuddy.category.CategoryRepository;
import com.budgetbuddy.transaction.TransactionRepository;
import com.budgetbuddy.auth.UserRepository;
import com.budgetbuddy.alert.AlertEvaluationJobEnqueueService;
import com.budgetbuddy.budget.BudgetService;
import com.budgetbuddy.transaction.ExpenseParserService;
import com.budgetbuddy.transaction.TransactionService;
import jakarta.persistence.EntityManager;
import jakarta.persistence.EntityManagerFactory;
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
 * Focused PostgreSQL 16 Persistence Integration Test for Slice 2:
 * - BudgetEntity & BudgetRepository
 * - BudgetCategoryLimitEntity, composite key & BudgetCategoryLimitRepository
 * - TransactionEntity & TransactionRepository
 * - Financial amounts in whole VND (Long) without float conversion
 * - Category ownership validation
 *
 * Runs against the isolated test database ("budgetbuddy_testdb") with Hibernate ddl-auto=validate
 * scoped strictly to Slice 1 & Slice 2 entities (users, categories, budgets, budget_category_limits, transactions).
 */
public class BudgetAndTransactionPersistenceIntegrationTest {

    private static final String SAFE_TEST_DB_NAME = "budgetbuddy_testdb";
    private static final String SAFE_TEST_DB_URL = System.getenv("BB_LEGACY_TEST_DB_URL");
    private static final String USER = "bb_test";
    private static final String PASS = "bb_local_acceptance";

    private static EntityManagerFactory emf;
    private EntityManager em;

    private UserRepository userRepository;
    private CategoryRepository categoryRepository;
    private BudgetRepository budgetRepository;
    private BudgetCategoryLimitRepository budgetCategoryLimitRepository;
    private TransactionRepository transactionRepository;

    private BudgetService budgetService;
    private TransactionService transactionService;

    @BeforeAll
    static void setUpAll() {
        // Enforce safety guard
        FlywayMigrationIntegrationTest.assertSafeTestDatabase(SAFE_TEST_DB_URL, USER, PASS);

        // Bootstrap focused Hibernate SessionFactory with ddl-auto=validate
        // proving schema conformance of User, Category, Budget, BudgetCategoryLimit, and Transaction
        Configuration configuration = new Configuration();
        configuration.addAnnotatedClass(UserEntity.class);
        configuration.addAnnotatedClass(CategoryEntity.class);
        configuration.addAnnotatedClass(BudgetEntity.class);
        configuration.addAnnotatedClass(BudgetCategoryLimitEntity.class);
        configuration.addAnnotatedClass(TransactionEntity.class);
        configuration.addAnnotatedClass(com.budgetbuddy.event.TripEntity.class);
        configuration.addAnnotatedClass(AlertEvaluationJobEntity.class);

        configuration.setProperty(AvailableSettings.JAKARTA_JDBC_URL, SAFE_TEST_DB_URL);
        configuration.setProperty(AvailableSettings.JAKARTA_JDBC_USER, USER);
        configuration.setProperty(AvailableSettings.JAKARTA_JDBC_PASSWORD, PASS);
        configuration.setProperty(AvailableSettings.JAKARTA_JDBC_DRIVER, "org.postgresql.Driver");
        configuration.setProperty(AvailableSettings.HBM2DDL_AUTO, "validate"); // Proves schema validation!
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
        AlertEvaluationJobRepository alertEvaluationJobRepository = repoFactory.getRepository(AlertEvaluationJobRepository.class);
        AlertEvaluationJobEnqueueService enqueueService = new AlertEvaluationJobEnqueueService(alertEvaluationJobRepository);

        budgetService = new BudgetService(budgetRepository, budgetCategoryLimitRepository, categoryRepository, enqueueService);
        transactionService = new TransactionService(transactionRepository, categoryRepository, null, null, enqueueService);

        // Clean tables in testdb before each test
        em.getTransaction().begin();
        em.createNativeQuery("DELETE FROM alert_evaluation_jobs").executeUpdate();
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
            em.close();
        }
    }

    @Test
    @DisplayName("Budget persistence: First-day month normalization, whole VND limit, and composite category limits")
    void testBudgetAndCategoryLimitsPersistence() {
        em.getTransaction().begin();
        UserEntity user = new UserEntity("Budget User", "budget_user@test.com", "hash");
        em.persist(user);

        CategoryEntity sysFood = new CategoryEntity("Dining", true);
        em.persist(sysFood);

        CategoryEntity userTech = new CategoryEntity(user.getId(), "Tech", true);
        em.persist(userTech);
        em.flush();

        // Pass mid-month date (2026-11-20), must normalize to first day 2026-11-01
        LocalDate midMonth = LocalDate.of(2026, 11, 20);
        BudgetEntity budget = new BudgetEntity(user.getId(), midMonth, 15000000L); // 15,000,000 VND
        em.persist(budget);
        em.flush();

        // Add category limits with composite PK
        BudgetCategoryLimitEntity limit1 = new BudgetCategoryLimitEntity(budget.getId(), sysFood.getId(), 5000000L);
        BudgetCategoryLimitEntity limit2 = new BudgetCategoryLimitEntity(budget.getId(), userTech.getId(), 3000000L);
        em.persist(limit1);
        em.persist(limit2);

        em.flush();
        em.getTransaction().commit();

        assertNotNull(budget.getId(), "Budget ID must be generated");
        assertEquals(LocalDate.of(2026, 11, 1), budget.getMonth(), "Month must be normalized to first day of month");
        assertEquals(15000000L, budget.getTotalLimit());

        // Verify composite PK retrieval
        BudgetCategoryLimitId pk = new BudgetCategoryLimitId(budget.getId(), sysFood.getId());
        BudgetCategoryLimitEntity foundLimit = em.find(BudgetCategoryLimitEntity.class, pk);
        assertNotNull(foundLimit, "Category limit must be retrievable by composite PK (budget_id, category_id)");
        assertEquals(5000000L, foundLimit.getLimit(), "Quoted limit column must be correctly mapped as Long VND");
    }

    @Test
    @DisplayName("Budget constraint: Unique (user_id, month) rejects duplicate budget for same month")
    void testBudgetUniqueUserMonthConstraint() {
        em.getTransaction().begin();
        UserEntity user = new UserEntity("Dupe Tester", "dupe@test.com", "hash");
        em.persist(user);
        em.flush();

        BudgetEntity b1 = new BudgetEntity(user.getId(), LocalDate.of(2026, 12, 1), 10000000L);
        em.persist(b1);
        em.flush();
        em.getTransaction().commit();

        // Attempt second budget for same user and month
        em.getTransaction().begin();
        BudgetEntity b2 = new BudgetEntity(user.getId(), LocalDate.of(2026, 12, 15), 12000000L); // normalizes to 2026-12-01

        assertThrows(Exception.class, () -> {
            em.persist(b2);
            em.flush();
            em.getTransaction().commit();
        }, "PostgreSQL unique constraint uq_budgets_user_month must reject duplicate budget");

        if (em.getTransaction().isActive()) {
            em.getTransaction().rollback();
        }
    }

    @Test
    @DisplayName("Category limit ownership validation: User cannot limit category owned by another user")
    void testCategoryLimitOwnershipValidation() {
        em.getTransaction().begin();
        UserEntity userA = new UserEntity("User A", "usera@test.com", "hash");
        UserEntity userB = new UserEntity("User B", "userb@test.com", "hash");
        em.persist(userA);
        em.persist(userB);

        CategoryEntity catB = new CategoryEntity(userB.getId(), "User B Secret Hobby", true);
        em.persist(catB);
        em.flush();
        em.getTransaction().commit();

        BudgetEntity budgetA = new BudgetEntity(userA.getId(), LocalDate.of(2026, 11, 1), 8000000L);
        BudgetCategoryLimitEntity forbiddenLimit = new BudgetCategoryLimitEntity(catB.getId(), 2000000L);
        budgetA.getCategoryLimits().add(forbiddenLimit);

        assertThrows(SecurityException.class, () -> {
            budgetService.saveBudget(budgetA);
        }, "BudgetService must reject adding limit for category owned by another user");
    }

    @Test
    @DisplayName("Transaction persistence: Integer ID, Long amount VND, note, and inputSource")
    void testTransactionPersistenceAndAudit() {
        em.getTransaction().begin();
        UserEntity user = new UserEntity("Tx User", "tx_user@test.com", "hash");
        em.persist(user);

        CategoryEntity sysCoffee = new CategoryEntity("Coffee", true);
        em.persist(sysCoffee);
        em.flush();

        LocalDateTime txTime = LocalDateTime.of(2026, 11, 10, 8, 30, 0);
        TransactionEntity tx = new TransactionEntity(
                user.getId(),
                sysCoffee.getId(),
                45000L, // 45,000 VND
                txTime,
                "Morning Espresso",
                "MANUAL",
                null
        );

        em.persist(tx);
        em.flush();
        em.getTransaction().commit();

        assertNotNull(tx.getId(), "Transaction ID must be generated");
        assertTrue(tx.getId() > 0);
        assertEquals(45000L, tx.getAmount());
        assertEquals("Morning Espresso", tx.getNote());
        assertEquals("MANUAL", tx.getInputSource());
        assertNull(tx.getTripId(), "Trip tag must be null for personal transaction");

        // Verify DB-authoritative audit timestamps
        em.refresh(tx);
        assertNotNull(tx.getCreatedAt(), "created_at must be populated by PostgreSQL trigger");
        assertNotNull(tx.getUpdatedAt(), "updated_at must be populated by PostgreSQL trigger");
    }

    @Test
    @DisplayName("Financial calculations: Exact whole VND calculations (no float conversions)")
    void testFinancialCalculationsWholeVnd() {
        em.getTransaction().begin();
        UserEntity user = new UserEntity("Calc User", "calc@test.com", "hash");
        em.persist(user);

        CategoryEntity catFood = new CategoryEntity("Food", true);
        CategoryEntity catTravel = new CategoryEntity("Travel", true);
        em.persist(catFood);
        em.persist(catTravel);
        em.flush();

        LocalDateTime d1 = LocalDateTime.of(2026, 11, 5, 10, 0);
        LocalDateTime d2 = LocalDateTime.of(2026, 11, 15, 12, 0);
        LocalDateTime d3 = LocalDateTime.of(2026, 11, 20, 18, 0);

        em.persist(new TransactionEntity(user.getId(), catFood.getId(), 55000L, d1));
        em.persist(new TransactionEntity(user.getId(), catFood.getId(), 45000L, d2));
        em.persist(new TransactionEntity(user.getId(), catTravel.getId(), 125000L, d3));
        em.flush();
        em.getTransaction().commit();

        LocalDateTime start = LocalDateTime.of(2026, 11, 1, 0, 0);
        LocalDateTime end = LocalDateTime.of(2026, 12, 1, 0, 0);

        Long total = transactionRepository.sumAmountByUserIdAndDateRange(user.getId(), start, end);
        assertNotNull(total);
        assertEquals(225000L, total, "Total spending must be exact whole VND sum: 55,000 + 45,000 + 125,000 = 225,000 VND");

        List<Object[]> categorySums = transactionRepository.sumAmountByCategoryAndDateRange(user.getId(), start, end);
        assertEquals(2, categorySums.size());

        for (Object[] row : categorySums) {
            Integer catId = (Integer) row[0];
            Long sum = (Long) row[1];
            if (catId.equals(catFood.getId())) {
                assertEquals(100000L, sum, "Food category sum must be exactly 100,000 VND");
            } else if (catId.equals(catTravel.getId())) {
                assertEquals(125000L, sum, "Travel category sum must be exactly 125,000 VND");
            }
        }
    }

    @Test
    @DisplayName("Transaction category ownership: User cannot create transaction with another user's private category")
    void testTransactionCategoryOwnershipValidation() {
        em.getTransaction().begin();
        UserEntity userA = new UserEntity("User A", "user_a_tx@test.com", "hash");
        UserEntity userB = new UserEntity("User B", "user_b_tx@test.com", "hash");
        em.persist(userA);
        em.persist(userB);

        CategoryEntity privateB = new CategoryEntity(userB.getId(), "User B Secret Cat", true);
        em.persist(privateB);
        em.flush();
        em.getTransaction().commit();

        TransactionEntity txA = new TransactionEntity(userA.getId(), privateB.getId(), 50000L, LocalDateTime.now());

        assertThrows(SecurityException.class, () -> {
            transactionService.createTransaction(txA);
        }, "TransactionService must reject referencing a category owned by another user");
    }

    @Test
    @DisplayName("Regression P0: ExpenseParserService resolves category from actual DB entities, does not forge ID 8")
    void testExpenseParserServiceResolvesActualDbCategory() {
        em.getTransaction().begin();
        CategoryEntity transportCat = new CategoryEntity("Di chuyển", true);
        em.persist(transportCat);
        em.flush();
        em.getTransaction().commit();

        ExpenseParserService parserService = new ExpenseParserService(categoryRepository);

        // 1. Matches "Di chuyển" -> must return the EXACT generated ID of transportCat, NOT a hardcoded 2
        List<ParsedExpenseDto> parsedTransport = parserService.parseExpenses("Grab xe máy 45k");
        assertFalse(parsedTransport.isEmpty());
        assertEquals(transportCat.getId(), parsedTransport.get(0).getCategoryId(),
                "Must resolve to actual DB category ID, not hardcoded assumption");

        // 2. Generic ambiguous input without matching category -> must return null categoryId, NOT fallback 8
        List<ParsedExpenseDto> parsedAmbiguous = parserService.parseExpenses("Chi tiêu lặt vặt 150.000 đồng");
        assertFalse(parsedAmbiguous.isEmpty());
        assertNull(parsedAmbiguous.get(0).getCategoryId(),
                "Ambiguous draft must have null categoryId, never forged fallback 8");
    }

    @Test
    @DisplayName("Regression P0: Non-existent category ID is rejected, never coerced to valid ID")
    void testTransactionWithInvalidCategoryIdRejected() {
        em.getTransaction().begin();
        UserEntity user = new UserEntity("Test User", "test_cat_reject@test.com", "hash");
        em.persist(user);
        em.flush();
        em.getTransaction().commit();

        TransactionEntity tx = new TransactionEntity(user.getId(), 999999, 50000L, LocalDateTime.now());

        IllegalArgumentException ex = assertThrows(IllegalArgumentException.class, () -> {
            transactionService.createTransaction(tx);
        }, "Must reject invalid category ID 999999");
        assertTrue(ex.getMessage().contains("Category not found: 999999"));
    }
}

