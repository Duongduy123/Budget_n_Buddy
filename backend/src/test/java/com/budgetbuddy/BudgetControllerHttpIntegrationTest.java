package com.budgetbuddy;

import com.budgetbuddy.budget.BudgetController;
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
import com.budgetbuddy.common.exception.GlobalExceptionHandler;
import com.budgetbuddy.alert.AlertEvaluationJobRepository;
import com.budgetbuddy.budget.BudgetCategoryLimitRepository;
import com.budgetbuddy.budget.BudgetRepository;
import com.budgetbuddy.category.CategoryRepository;
import com.budgetbuddy.auth.UserRepository;
import com.budgetbuddy.alert.AlertEvaluationJobEnqueueService;
import com.budgetbuddy.budget.BudgetService;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.SerializationFeature;
import com.fasterxml.jackson.datatype.jsr310.JavaTimeModule;
import jakarta.persistence.EntityManager;
import jakarta.persistence.EntityManagerFactory;
import org.hibernate.cfg.AvailableSettings;
import org.hibernate.cfg.Configuration;
import org.junit.jupiter.api.*;
import org.springframework.data.jpa.repository.support.JpaRepositoryFactory;
import org.springframework.http.MediaType;
import org.springframework.http.converter.json.MappingJackson2HttpMessageConverter;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;

import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;

import static org.hamcrest.Matchers.*;
import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

/**
 * Focused HTTP/MockMvc Integration Tests for Slice 4B Acceptance:
 * Verifies persistence-context behavior across the actual Budget HTTP boundary
 * (BudgetController + MockMvc + PostgreSQL 16 testdb).
 *
 * Specifically verifies or disproves whether AlertEvaluationJobRepository.upsertJob()'s
 * clearAutomatically = true detaches BudgetEntity and causes LazyInitializationException
 * or JSON serialization failures during POST /api/budgets and PUT /api/budgets/{id}.
 */
public class BudgetControllerHttpIntegrationTest {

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
    private AlertEvaluationJobRepository alertEvaluationJobRepository;

    private AlertEvaluationJobEnqueueService enqueueService;
    private BudgetService budgetService;
    private MockMvc mockMvc;
    private ObjectMapper objectMapper;
    private com.budgetbuddy.common.security.AuthenticatedUserResolver authenticatedUsers;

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
        alertEvaluationJobRepository = repoFactory.getRepository(AlertEvaluationJobRepository.class);

        enqueueService = new AlertEvaluationJobEnqueueService(alertEvaluationJobRepository);
        budgetService = new BudgetService(
                budgetRepository,
                budgetCategoryLimitRepository,
                categoryRepository,
                enqueueService
        );

        objectMapper = new ObjectMapper();
        objectMapper.registerModule(new JavaTimeModule());
        objectMapper.disable(SerializationFeature.WRITE_DATES_AS_TIMESTAMPS);

        authenticatedUsers = org.mockito.Mockito.mock(com.budgetbuddy.common.security.AuthenticatedUserResolver.class);
        BudgetController budgetController = new BudgetController(budgetService, authenticatedUsers);
        mockMvc = MockMvcBuilders.standaloneSetup(budgetController)
                .setControllerAdvice(new GlobalExceptionHandler())
                .setMessageConverters(new MappingJackson2HttpMessageConverter(objectMapper))
                .addFilter((request, response, chain) -> {
                    em.getTransaction().begin();
                    try {
                        chain.doFilter(request, response);
                        if (em.getTransaction().isActive()) {
                            em.getTransaction().commit();
                        }
                    } catch (Exception e) {
                        if (em.getTransaction().isActive()) {
                            em.getTransaction().rollback();
                        }
                        throw e;
                    }
                })
                .build();

        // Clean tables before each test
        em.getTransaction().begin();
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

    private UserEntity createTestUser(String name, String email) {
        em.getTransaction().begin();
        UserEntity user = new UserEntity(name, email, "hash");
        em.persist(user);
        em.flush();
        em.getTransaction().commit();
        org.mockito.Mockito.when(authenticatedUsers.requireUserId(org.mockito.ArgumentMatchers.any()))
                .thenReturn(user.getId());
        return user;
    }

    private String budgetJson(BudgetEntity entity) throws Exception {
        return objectMapper.writeValueAsString(new com.budgetbuddy.budget.BudgetDto(
                entity.getId(), entity.getUserId(), entity.getMonth() == null ? null : entity.getYear(),
                entity.getMonth() == null ? null : entity.getMonthValue(), entity.getTotalLimit(), entity.getCategoryLimits()));
    }

    private CategoryEntity createTestCategory(String name, Integer userId) {
        em.getTransaction().begin();
        CategoryEntity cat = new CategoryEntity(userId, name, true);
        em.persist(cat);
        em.flush();
        em.getTransaction().commit();
        return cat;
    }

    @Test
    @DisplayName("POST /api/budgets with category limits: returns 201 Created and serializes clean JSON")
    void testPostBudgetWithCategoryLimitsReturns201AndValidJson() throws Exception {
        UserEntity user = createTestUser("HTTP Budget User", "http_budget@test.vn");
        CategoryEntity foodCat = createTestCategory("Ăn uống", null);
        CategoryEntity techCat = createTestCategory("Công nghệ", user.getId());

        BudgetEntity requestBudget = new BudgetEntity(user.getId(), LocalDate.of(2026, 11, 1), 15000000L);
        List<BudgetCategoryLimitEntity> limits = new ArrayList<>();
        limits.add(new BudgetCategoryLimitEntity(foodCat.getId(), 5000000L));
        limits.add(new BudgetCategoryLimitEntity(techCat.getId(), 3000000L));
        requestBudget.setCategoryLimits(limits);

        mockMvc.perform(post("/api/budgets")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(budgetJson(requestBudget)))
                .andDo(result -> {
                    if (result.getResolvedException() != null) {
                        result.getResolvedException().printStackTrace();
                    }
                    System.out.println("RESPONSE: " + result.getResponse().getContentAsString());
                })
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.id").isNumber())
                .andExpect(jsonPath("$.userId").value(user.getId()))
                .andExpect(jsonPath("$.totalLimit").value(15000000))
                .andExpect(jsonPath("$.month").value(11))
                .andExpect(jsonPath("$.categoryLimits", hasSize(2)));

        // Verify alert evaluation job was atomically enqueued
        Optional<AlertEvaluationJobEntity> job = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(
                user.getId(), LocalDate.of(2026, 11, 1));
        assertTrue(job.isPresent());
        assertEquals("PENDING", job.get().getStatus());
        assertEquals(1, job.get().getRequestedVersion());
    }

    @Test
    @DisplayName("PUT /api/budgets/{id} updating totalLimit only (categoryLimits null in payload): tests lazy-loading / detached persistence context")
    void testPutBudgetUpdatingTotalLimitOnlyWithExistingCategoryLimitsInDb() throws Exception {
        UserEntity user = createTestUser("HTTP Put User", "http_put@test.vn");
        CategoryEntity foodCat = createTestCategory("Ăn uống", null);

        // 1. First create budget with category limits in DB
        em.getTransaction().begin();
        BudgetEntity existingBudget = new BudgetEntity(user.getId(), LocalDate.of(2026, 11, 1), 10000000L);
        em.persist(existingBudget);
        em.flush();
        BudgetCategoryLimitEntity limit = new BudgetCategoryLimitEntity(existingBudget.getId(), foodCat.getId(), 4000000L);
        em.persist(limit);
        em.flush();
        em.getTransaction().commit();

        // Detach everything before PUT request
        em.clear();

        // 2. Client sends PUT request updating only totalLimit (categoryLimits is null)
        BudgetEntity updateRequest = new BudgetEntity();
        updateRequest.setTotalLimit(18000000L);
        updateRequest.setCategoryLimits(null);

        mockMvc.perform(put("/api/budgets/" + existingBudget.getId())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(budgetJson(updateRequest)))
                .andDo(result -> {
                    if (result.getResolvedException() != null) {
                        result.getResolvedException().printStackTrace();
                    }
                    System.out.println("RESPONSE: " + result.getResponse().getContentAsString());
                })
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id").value(existingBudget.getId()))
                .andExpect(jsonPath("$.totalLimit").value(18000000))
                .andExpect(jsonPath("$.userId").value(user.getId()))
                .andExpect(jsonPath("$.month").value(11));

        // Verify alert evaluation job was enqueued
        Optional<AlertEvaluationJobEntity> job = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(
                user.getId(), LocalDate.of(2026, 11, 1));
        assertTrue(job.isPresent());
    }

    @Test
    @DisplayName("PUT /api/budgets/{id} updating category limits: returns 200 OK and serializes clean JSON")
    void testPutBudgetUpdatingCategoryLimits() throws Exception {
        UserEntity user = createTestUser("HTTP Limit Update User", "http_limit_update@test.vn");
        CategoryEntity foodCat = createTestCategory("Ăn uống", null);
        CategoryEntity cafeCat = createTestCategory("Cà phê", null);

        em.getTransaction().begin();
        BudgetEntity existingBudget = new BudgetEntity(user.getId(), LocalDate.of(2026, 11, 1), 10000000L);
        em.persist(existingBudget);
        em.flush();
        em.getTransaction().commit();
        em.clear();

        // Update with category limits
        BudgetEntity updateRequest = new BudgetEntity();
        updateRequest.setTotalLimit(12000000L);
        List<BudgetCategoryLimitEntity> newLimits = new ArrayList<>();
        newLimits.add(new BudgetCategoryLimitEntity(foodCat.getId(), 5000000L));
        newLimits.add(new BudgetCategoryLimitEntity(cafeCat.getId(), 2000000L));
        updateRequest.setCategoryLimits(newLimits);

        mockMvc.perform(put("/api/budgets/" + existingBudget.getId())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(budgetJson(updateRequest)))
                .andDo(result -> {
                    if (result.getResolvedException() != null) {
                        result.getResolvedException().printStackTrace();
                    }
                    System.out.println("RESPONSE: " + result.getResponse().getContentAsString());
                })
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id").value(existingBudget.getId()))
                .andExpect(jsonPath("$.totalLimit").value(12000000))
                .andExpect(jsonPath("$.categoryLimits", hasSize(2)));
    }

    @Test
    @DisplayName("GET /api/budgets and GET /api/budgets/month return correct JSON")
    void testGetBudgets() throws Exception {
        UserEntity user = createTestUser("HTTP Read User", "http_read@test.vn");

        em.getTransaction().begin();
        BudgetEntity b = new BudgetEntity(user.getId(), LocalDate.of(2026, 11, 1), 8000000L);
        em.persist(b);
        em.flush();
        em.getTransaction().commit();

        mockMvc.perform(get("/api/budgets").param("userId", user.getId().toString()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$", hasSize(1)))
                .andExpect(jsonPath("$[0].totalLimit").value(8000000));

        mockMvc.perform(get("/api/budgets/month")
                        .param("userId", user.getId().toString())
                        .param("year", "2026")
                        .param("month", "11"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.totalLimit").value(8000000));
    }

    @Test
    @DisplayName("DELETE /api/budgets/{id} deletes budget and enqueues job")
    void testDeleteBudget() throws Exception {
        UserEntity user = createTestUser("HTTP Delete User", "http_del@test.vn");

        em.getTransaction().begin();
        BudgetEntity b = new BudgetEntity(user.getId(), LocalDate.of(2026, 11, 1), 7000000L);
        em.persist(b);
        em.flush();
        em.getTransaction().commit();

        mockMvc.perform(delete("/api/budgets/" + b.getId()))
                .andExpect(status().isNoContent());

        Optional<BudgetEntity> deleted = budgetRepository.findById(b.getId());
        assertFalse(deleted.isPresent());

        // Verify alert evaluation job was enqueued on delete
        Optional<AlertEvaluationJobEntity> job = alertEvaluationJobRepository.findByUserIdAndBudgetMonth(
                user.getId(), LocalDate.of(2026, 11, 1));
        assertTrue(job.isPresent());
    }
}
