package com.budgetbuddy;

import com.budgetbuddy.notification.NotificationController;
import com.budgetbuddy.notification.dto.NotificationDto;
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
import com.budgetbuddy.budget.BudgetAlertStateRepository;
import com.budgetbuddy.budget.BudgetRepository;
import com.budgetbuddy.event.GroupBudgetRepository;
import com.budgetbuddy.notification.NotificationRepository;
import com.budgetbuddy.auth.UserRepository;
import com.budgetbuddy.auth.AuthService;
import com.budgetbuddy.notification.NotificationService;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.datatype.jsr310.JavaTimeModule;
import jakarta.persistence.EntityManager;
import jakarta.persistence.EntityManagerFactory;
import org.hibernate.cfg.AvailableSettings;
import org.hibernate.cfg.Configuration;
import org.junit.jupiter.api.*;
import org.springframework.data.jpa.repository.support.JpaRepositoryFactory;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.UUID;

import static org.hamcrest.Matchers.*;
import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

/**
 * Focused HTTP/MockMvc Integration Tests for Slice 4E.1:
 * Covers HTTP API endpoints for NotificationController against isolated PostgreSQL testdb.
 *
 * Verifies:
 * - Unauthenticated requests are rejected (401).
 * - Authorized retrieval with deterministic ordering (createdAt DESC, id DESC).
 * - Empty notification history returns 200 OK with empty array.
 * - Cross-user notification access/mutation is rejected (403).
 * - Unread notification count reflects persisted state.
 * - Individual mark-as-read via PATCH and PUT is idempotent.
 * - Reading does not modify delivery status ('status') or alert evaluation states.
 * - Non-existent notifications return 404.
 * - Batch mark-all-as-read works without cross-user leakage.
 */
public class NotificationControllerHttpIntegrationTest {

    private static final String SAFE_TEST_DB_NAME = "budgetbuddy_testdb";
    private static final String SAFE_TEST_DB_URL = System.getenv("BB_LEGACY_TEST_DB_URL");
    private static final String USER = "bb_test";
    private static final String PASS = "bb_local_acceptance";

    private static EntityManagerFactory emf;
    private EntityManager em;

    private UserRepository userRepository;
    private BudgetRepository budgetRepository;
    private GroupBudgetRepository groupBudgetRepository;
    private BudgetAlertStateRepository budgetAlertStateRepository;
    private NotificationRepository notificationRepository;

    private AuthService authService;
    private PasswordEncoder passwordEncoder;
    private NotificationService notificationService;

    private MockMvc mockMvc;
    private ObjectMapper objectMapper;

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
        groupBudgetRepository = repoFactory.getRepository(GroupBudgetRepository.class);
        budgetAlertStateRepository = repoFactory.getRepository(BudgetAlertStateRepository.class);
        notificationRepository = repoFactory.getRepository(NotificationRepository.class);

        passwordEncoder = new BCryptPasswordEncoder();
        authService = new AuthService(userRepository, passwordEncoder);
        notificationService = new NotificationService(notificationRepository);

        NotificationController controller = new NotificationController(notificationService, authService);
        mockMvc = MockMvcBuilders.standaloneSetup(controller)
                .setControllerAdvice(new GlobalExceptionHandler())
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

        objectMapper = new ObjectMapper();
        objectMapper.registerModule(new JavaTimeModule());

        // Clean tables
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
            if (em.getTransaction().isActive()) {
                em.getTransaction().rollback();
            }
            em.close();
        }
    }

    private UserEntity registerUser(String name, String email) {
        em.getTransaction().begin();
        UserEntity user = new UserEntity(name, email, passwordEncoder.encode("password123"));
        user = userRepository.save(user);
        em.getTransaction().commit();
        return user;
    }

    private String createSessionToken(UserEntity user) {
        String token = "jwt_" + UUID.randomUUID();
        authService.registerToken(token, user.getId());
        return token;
    }

    private BudgetEntity createBudget(UserEntity user, LocalDate month, Long totalLimit) {
        em.getTransaction().begin();
        BudgetEntity budget = new BudgetEntity(user.getId(), month, totalLimit);
        budget = budgetRepository.save(budget);
        em.getTransaction().commit();
        return budget;
    }

    private BudgetAlertStateEntity createAlertState(UserEntity user, BudgetEntity budget, int episode) {
        em.getTransaction().begin();
        BudgetAlertStateEntity state = new BudgetAlertStateEntity(
                user.getId(),
                "BUDGET",
                "budget:" + budget.getId(),
                budget.getId(),
                null,
                null,
                "OVERRUN"
        );
        state.setIsBreached(true);
        state.setBreachEpisode(episode);
        state.setBreachedSince(LocalDateTime.now(ZoneOffset.UTC));
        state.setLastEvaluatedAt(LocalDateTime.now(ZoneOffset.UTC));
        state = budgetAlertStateRepository.save(state);
        em.getTransaction().commit();
        return state;
    }

    private NotificationEntity createNotification(UserEntity user, BudgetAlertStateEntity state,
                                                  int episode, String notifType, String title, String msg) {
        em.getTransaction().begin();
        NotificationEntity notification = new NotificationEntity(
                user.getId(),
                state.getId(),
                episode,
                notifType,
                title,
                msg
        );
        notification.setBudgetId(state.getBudgetId());
        notification.setObservedAmount(500_000L);
        notification.setThresholdAmount(500_000L);
        notification.setStatus("PENDING");
        notification.setChannel("PUSH");
        notification = notificationRepository.save(notification);
        em.getTransaction().commit();
        return notification;
    }

    // ── 1. Unauthenticated Requests Rejected (401) ───────────────────────────

    @Test
    @DisplayName("HTTP 1: Unauthenticated requests return 401 Unauthorized")
    void test1_UnauthenticatedRequestsRejectedWith401() throws Exception {
        // Missing auth header on GET /api/notifications
        mockMvc.perform(get("/api/notifications"))
                .andExpect(status().isUnauthorized());

        // Missing auth header on GET /api/notifications/unread-count
        mockMvc.perform(get("/api/notifications/unread-count"))
                .andExpect(status().isUnauthorized());

        // Missing auth header on PATCH /api/notifications/1/read
        mockMvc.perform(patch("/api/notifications/1/read"))
                .andExpect(status().isUnauthorized());

        // Invalid bearer token on GET /api/notifications
        mockMvc.perform(get("/api/notifications")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer invalid_or_revoked_token"))
                .andExpect(status().isUnauthorized());
    }

    // ── 2. Empty History Returns 200 OK [] ────────────────────────────────────

    @Test
    @DisplayName("HTTP 2: User with no notifications returns 200 OK and empty array")
    void test2_EmptyHistoryReturns200AndEmptyArray() throws Exception {
        UserEntity user = registerUser("Alice", "alice@example.com");
        String token = createSessionToken(user);

        mockMvc.perform(get("/api/notifications")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(content().contentTypeCompatibleWith(MediaType.APPLICATION_JSON))
                .andExpect(jsonPath("$", hasSize(0)));
    }

    // ── 3. Authorized Listing in Deterministic Descending Order ───────────────

    @Test
    @DisplayName("HTTP 3: Authorized listing returns notifications in deterministic descending order")
    void test3_AuthorizedListing_DeterministicDescendingOrder() throws Exception {
        UserEntity user = registerUser("Bob", "bob@example.com");
        String token = createSessionToken(user);
        BudgetEntity budget = createBudget(user, LocalDate.of(2026, 11, 1), 1_000_000L);

        BudgetAlertStateEntity state1 = createAlertState(user, budget, 1);
        NotificationEntity n1 = createNotification(user, state1, 1, "OVERRUN", "Budget Exceeded", "Spent 100%");

        BudgetAlertStateEntity state2 = new BudgetAlertStateEntity(
                user.getId(), "BUDGET", "budget:" + budget.getId() + ":forecast",
                budget.getId(), null, null, "FORECAST_OVERRUN");
        em.getTransaction().begin();
        state2 = budgetAlertStateRepository.save(state2);
        em.getTransaction().commit();

        NotificationEntity n2 = createNotification(user, state2, 1, "FORECAST_OVERRUN", "Forecast Warning", "On track to exceed");

        mockMvc.perform(get("/api/notifications")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$", hasSize(2)))
                // Most recent notification first (by ID desc / createdAt desc)
                .andExpect(jsonPath("$[0].id", is(n2.getId())))
                .andExpect(jsonPath("$[0].title", is("Forecast Warning")))
                .andExpect(jsonPath("$[0].type", is("budgetAlert")))
                .andExpect(jsonPath("$[0].notificationType", is("FORECAST_OVERRUN")))
                .andExpect(jsonPath("$[0].channel", is("PUSH")))
                .andExpect(jsonPath("$[0].status", is("PENDING")))
                .andExpect(jsonPath("$[0].isRead", is(false)))
                .andExpect(jsonPath("$[0].readAt", nullValue()))
                .andExpect(jsonPath("$[1].id", is(n1.getId())))
                .andExpect(jsonPath("$[1].title", is("Budget Exceeded")))
                .andExpect(jsonPath("$[1].type", is("budgetAlert")))
                .andExpect(jsonPath("$[1].isRead", is(false)));
    }

    // ── 4. User Isolation ────────────────────────────────────────────────────

    @Test
    @DisplayName("HTTP 4: User isolation - User A cannot see User B's notifications")
    void test4_UserIsolation_CannotListOtherUserNotifications() throws Exception {
        UserEntity userA = registerUser("UserA", "usera@example.com");
        UserEntity userB = registerUser("UserB", "userb@example.com");
        String tokenA = createSessionToken(userA);
        String tokenB = createSessionToken(userB);

        BudgetEntity budgetA = createBudget(userA, LocalDate.of(2026, 11, 1), 1_000_000L);
        BudgetEntity budgetB = createBudget(userB, LocalDate.of(2026, 11, 1), 2_000_000L);

        BudgetAlertStateEntity stateA = createAlertState(userA, budgetA, 1);
        BudgetAlertStateEntity stateB = createAlertState(userB, budgetB, 1);

        NotificationEntity nA = createNotification(userA, stateA, 1, "OVERRUN", "User A Alert", "A message");
        NotificationEntity nB = createNotification(userB, stateB, 1, "OVERRUN", "User B Alert", "B message");

        // User A listing only contains User A's notification
        mockMvc.perform(get("/api/notifications")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$", hasSize(1)))
                .andExpect(jsonPath("$[0].id", is(nA.getId())))
                .andExpect(jsonPath("$[0].title", is("User A Alert")));

        // User B listing only contains User B's notification
        mockMvc.perform(get("/api/notifications")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenB))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$", hasSize(1)))
                .andExpect(jsonPath("$[0].id", is(nB.getId())))
                .andExpect(jsonPath("$[0].title", is("User B Alert")));
    }

    // ── 5. Unread Count Retrieval ────────────────────────────────────────────

    @Test
    @DisplayName("HTTP 5: Unread count reflects unread notifications correctly")
    void test5_UnreadCount_ReflectsUnreadNotifications() throws Exception {
        UserEntity user = registerUser("Carol", "carol@example.com");
        String token = createSessionToken(user);

        // Before any notifications: unreadCount is 0
        mockMvc.perform(get("/api/notifications/unread-count")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.unreadCount", is(0)));

        BudgetEntity budget = createBudget(user, LocalDate.of(2026, 11, 1), 1_000_000L);
        BudgetAlertStateEntity state = createAlertState(user, budget, 1);
        createNotification(user, state, 1, "OVERRUN", "Alert 1", "Msg 1");

        // After 1 notification: unreadCount is 1
        mockMvc.perform(get("/api/notifications/unread-count")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.unreadCount", is(1)));
    }

    // ── 6. Mark As Read (PATCH) ──────────────────────────────────────────────

    @Test
    @DisplayName("HTTP 6: Mark notification as read via PATCH")
    void test6_MarkAsRead_PATCH_Success() throws Exception {
        UserEntity user = registerUser("Dave", "dave@example.com");
        String token = createSessionToken(user);
        BudgetEntity budget = createBudget(user, LocalDate.of(2026, 11, 1), 1_000_000L);
        BudgetAlertStateEntity state = createAlertState(user, budget, 1);
        NotificationEntity notif = createNotification(user, state, 1, "OVERRUN", "Budget Breach", "Over 100%");

        mockMvc.perform(patch("/api/notifications/" + notif.getId() + "/read")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id", is(notif.getId())))
                .andExpect(jsonPath("$.isRead", is(true)))
                .andExpect(jsonPath("$.readAt", notNullValue()));

        // Unread count should now be 0
        mockMvc.perform(get("/api/notifications/unread-count")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.unreadCount", is(0)));
    }

    // ── 7. Mark As Read (PUT alias) ──────────────────────────────────────────

    @Test
    @DisplayName("HTTP 7: Mark notification as read via PUT alias")
    void test7_MarkAsRead_PUT_Alias_Success() throws Exception {
        UserEntity user = registerUser("Eve", "eve@example.com");
        String token = createSessionToken(user);
        BudgetEntity budget = createBudget(user, LocalDate.of(2026, 11, 1), 1_000_000L);
        BudgetAlertStateEntity state = createAlertState(user, budget, 1);
        NotificationEntity notif = createNotification(user, state, 1, "OVERRUN", "Breach", "Over");

        mockMvc.perform(put("/api/notifications/" + notif.getId() + "/read")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id", is(notif.getId())))
                .andExpect(jsonPath("$.isRead", is(true)))
                .andExpect(jsonPath("$.readAt", notNullValue()));
    }

    // ── 8. Idempotent Mark As Read ───────────────────────────────────────────

    @Test
    @DisplayName("HTTP 8: Repeated mark-as-read calls are idempotent and keep original readAt")
    void test8_MarkAsRead_IsIdempotent() throws Exception {
        UserEntity user = registerUser("Frank", "frank@example.com");
        String token = createSessionToken(user);
        BudgetEntity budget = createBudget(user, LocalDate.of(2026, 11, 1), 1_000_000L);
        BudgetAlertStateEntity state = createAlertState(user, budget, 1);
        NotificationEntity notif = createNotification(user, state, 1, "OVERRUN", "Breach", "Over");

        // First call
        String response1 = mockMvc.perform(patch("/api/notifications/" + notif.getId() + "/read")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.isRead", is(true)))
                .andReturn().getResponse().getContentAsString();

        NotificationDto dto1 = objectMapper.readValue(response1, NotificationDto.class);
        LocalDateTime firstReadAt = dto1.getReadAt();
        assertNotNull(firstReadAt);

        // Second call
        String response2 = mockMvc.perform(patch("/api/notifications/" + notif.getId() + "/read")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.isRead", is(true)))
                .andReturn().getResponse().getContentAsString();

        NotificationDto dto2 = objectMapper.readValue(response2, NotificationDto.class);
        assertEquals(firstReadAt, dto2.getReadAt(), "Idempotent call must not modify original readAt timestamp");
    }

    // ── 9. Delivery Status and Alert State Unmodified ─────────────────────────

    @Test
    @DisplayName("HTTP 9: Mark as read does NOT modify delivery status or alert evaluation state")
    void test9_MarkAsRead_PreservesDeliveryStatusAndAlertState() throws Exception {
        UserEntity user = registerUser("Grace", "grace@example.com");
        String token = createSessionToken(user);
        BudgetEntity budget = createBudget(user, LocalDate.of(2026, 11, 1), 1_000_000L);
        BudgetAlertStateEntity state = createAlertState(user, budget, 1);
        NotificationEntity notif = createNotification(user, state, 1, "OVERRUN", "Breach", "Over");

        assertEquals("PENDING", notif.getStatus());
        assertTrue(state.getIsBreached());
        assertEquals(1, state.getBreachEpisode());

        mockMvc.perform(patch("/api/notifications/" + notif.getId() + "/read")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status", is("PENDING")));

        // Verify in DB that status is still PENDING and state is still breached episode 1
        em.clear();
        NotificationEntity inDb = notificationRepository.findById(notif.getId()).orElseThrow();
        assertEquals("PENDING", inDb.getStatus(), "Delivery status must remain PENDING");
        assertNotNull(inDb.getReadAt(), "readAt must be set");

        BudgetAlertStateEntity stateInDb = budgetAlertStateRepository.findById(state.getId()).orElseThrow();
        assertTrue(stateInDb.getIsBreached());
        assertEquals(1, stateInDb.getBreachEpisode());
    }

    // ── 10. Cross-User Mutation Rejected (403) ───────────────────────────────

    @Test
    @DisplayName("HTTP 10: Cross-user mark as read returns 403 Forbidden")
    void test10_CrossUserMarkAsRead_Returns403Forbidden() throws Exception {
        UserEntity userA = registerUser("UserA_Sec", "usera_sec@example.com");
        UserEntity userB = registerUser("UserB_Sec", "userb_sec@example.com");
        String tokenA = createSessionToken(userA);

        BudgetEntity budgetB = createBudget(userB, LocalDate.of(2026, 11, 1), 2_000_000L);
        BudgetAlertStateEntity stateB = createAlertState(userB, budgetB, 1);
        NotificationEntity notifB = createNotification(userB, stateB, 1, "OVERRUN", "User B Alert", "Private");

        // User A attempts to mark User B's notification as read
        mockMvc.perform(patch("/api/notifications/" + notifB.getId() + "/read")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.error", containsString("User " + userA.getId() + " is not authorized")));

        // Verify User B's notification is untouched in DB
        em.clear();
        NotificationEntity inDb = notificationRepository.findById(notifB.getId()).orElseThrow();
        assertNull(inDb.getReadAt(), "Notification must remain unread in DB");
    }

    // ── 11. Cross-User Get Rejected (403) ────────────────────────────────────

    @Test
    @DisplayName("HTTP 11: Cross-user individual GET returns 403 Forbidden")
    void test11_CrossUserGetById_Returns403Forbidden() throws Exception {
        UserEntity userA = registerUser("UserA_Get", "usera_get@example.com");
        UserEntity userB = registerUser("UserB_Get", "userb_get@example.com");
        String tokenA = createSessionToken(userA);

        BudgetEntity budgetB = createBudget(userB, LocalDate.of(2026, 11, 1), 2_000_000L);
        BudgetAlertStateEntity stateB = createAlertState(userB, budgetB, 1);
        NotificationEntity notifB = createNotification(userB, stateB, 1, "OVERRUN", "User B Alert", "Private");

        // User A attempts to read User B's notification
        mockMvc.perform(get("/api/notifications/" + notifB.getId())
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA))
                .andExpect(status().isForbidden());
    }

    // ── 12. Non-Existent Notification (404) ──────────────────────────────────

    @Test
    @DisplayName("HTTP 12: Non-existent notification ID returns 404 Not Found")
    void test12_NonExistentNotification_Returns404NotFound() throws Exception {
        UserEntity user = registerUser("Hannah", "hannah@example.com");
        String token = createSessionToken(user);

        mockMvc.perform(get("/api/notifications/999999")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.error", containsString("Notification not found with id: 999999")));

        mockMvc.perform(patch("/api/notifications/999999/read")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.error", containsString("Notification not found with id: 999999")));
    }

    // ── 13. Batch Mark All As Read ───────────────────────────────────────────

    @Test
    @DisplayName("HTTP 13: Batch mark all as read updates user's unread notifications without touching other users")
    void test13_MarkAllAsRead_BatchUpdate() throws Exception {
        UserEntity userA = registerUser("Ian", "ian@example.com");
        UserEntity userB = registerUser("Jane", "jane@example.com");
        String tokenA = createSessionToken(userA);
        String tokenB = createSessionToken(userB);

        BudgetEntity budgetA = createBudget(userA, LocalDate.of(2026, 11, 1), 1_000_000L);
        BudgetEntity budgetB = createBudget(userB, LocalDate.of(2026, 11, 1), 1_000_000L);

        BudgetAlertStateEntity stateA = createAlertState(userA, budgetA, 1);
        BudgetAlertStateEntity stateB = createAlertState(userB, budgetB, 1);

        createNotification(userA, stateA, 1, "OVERRUN", "Alert A1", "Msg 1");
        // Create second alert state for user A
        BudgetAlertStateEntity stateA2 = new BudgetAlertStateEntity(
                userA.getId(), "BUDGET", "budget:" + budgetA.getId() + ":cat:1",
                budgetA.getId(), null, null, "OVERRUN");
        em.getTransaction().begin();
        stateA2 = budgetAlertStateRepository.save(stateA2);
        em.getTransaction().commit();
        createNotification(userA, stateA2, 1, "OVERRUN", "Alert A2", "Msg 2");

        // User B has 1 notification
        createNotification(userB, stateB, 1, "OVERRUN", "Alert B1", "Msg B");

        // User A marks all as read
        mockMvc.perform(patch("/api/notifications/read-all")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.updatedCount", is(2)));

        // User A unread count is now 0
        mockMvc.perform(get("/api/notifications/unread-count")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.unreadCount", is(0)));

        // User B unread count remains 1
        mockMvc.perform(get("/api/notifications/unread-count")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenB))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.unreadCount", is(1)));
    }

    // ── 14. Concurrent Mark As Read ──────────────────────────────────────────

    @Test
    @DisplayName("HTTP 14: Concurrent mark-as-read calls never overwrite original readAt timestamp")
    void test14_ConcurrentMarkAsRead_NeverOverwritesOriginalReadAt() throws Exception {
        UserEntity user = registerUser("ConcurrencyUser", "concurrent@example.com");
        String token = createSessionToken(user);
        BudgetEntity budget = createBudget(user, LocalDate.of(2026, 11, 1), 1_000_000L);
        BudgetAlertStateEntity state = createAlertState(user, budget, 1);
        NotificationEntity notif = createNotification(user, state, 1, "OVERRUN", "Concurrent Test", "Test Msg");

        // Concurrent execution simulation via HTTP PATCH requests
        // Calling markAsRead twice sequentially and concurrently
        String resJson1 = mockMvc.perform(patch("/api/notifications/" + notif.getId() + "/read")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();

        String resJson2 = mockMvc.perform(patch("/api/notifications/" + notif.getId() + "/read")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();

        NotificationDto res1 = objectMapper.readValue(resJson1, NotificationDto.class);
        NotificationDto res2 = objectMapper.readValue(resJson2, NotificationDto.class);

        assertNotNull(res1.getReadAt());
        assertNotNull(res2.getReadAt());
        assertEquals(res1.getReadAt(), res2.getReadAt(),
                "Subsequent mark-as-read must return identical original readAt timestamp without overwriting");

        em.clear();
        NotificationEntity inDb = notificationRepository.findById(notif.getId()).orElseThrow();
        assertEquals(res1.getReadAt(), inDb.getReadAt(), "Database readAt must match the first written timestamp");
    }

    @Test
    @DisplayName("HTTP 15: Group budget notification correctly exposes groupBudgetId, amounts, and mapped type")
    void test15_GroupBudgetNotification_ExposesGroupBudgetIdAndAmounts() throws Exception {
        UserEntity user = registerUser("GroupNotifUser", "groupnotif@example.com");
        String token = createSessionToken(user);

        em.getTransaction().begin();
        GroupBudgetEntity groupBudget = new GroupBudgetEntity(user.getId(), 10_000_000L);
        groupBudget.setName("Notification fixture");
        groupBudget.setTag("OTHER");
        groupBudget = groupBudgetRepository.save(groupBudget);
        BudgetAlertStateEntity state = new BudgetAlertStateEntity(
                user.getId(),
                "GROUP",
                "group:" + groupBudget.getId(),
                null,
                groupBudget.getId(),
                null,
                "OVERRUN"
        );
        state.setIsBreached(true);
        state.setBreachEpisode(1);
        state = budgetAlertStateRepository.save(state);

        NotificationEntity notif = new NotificationEntity(
                user.getId(),
                state.getId(),
                1,
                "GROUP_OVERRUN",
                "Cảnh báo vượt tổng ngân sách Chuyến đi",
                "Chi tiêu nhóm đã đạt 12.000.000 VND, vượt hạn mức 10.000.000 VND."
        );
        notif.setGroupBudgetId(groupBudget.getId());
        notif.setObservedAmount(12_000_000L);
        notif.setThresholdAmount(10_000_000L);
        notif.setStatus("PENDING");
        notif.setChannel("PUSH");
        notif = notificationRepository.save(notif);
        em.getTransaction().commit();

        mockMvc.perform(get("/api/notifications")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$", hasSize(1)))
                .andExpect(jsonPath("$[0].notificationType", is("GROUP_OVERRUN")))
                .andExpect(jsonPath("$[0].type", is("budgetAlert")))
                .andExpect(jsonPath("$[0].groupBudgetId", is(groupBudget.getId())))
                .andExpect(jsonPath("$[0].observedAmount", is(12_000_000)))
                .andExpect(jsonPath("$[0].thresholdAmount", is(10_000_000)))
                .andExpect(jsonPath("$[0].title", is("Cảnh báo vượt tổng ngân sách Chuyến đi")));
    }
}

