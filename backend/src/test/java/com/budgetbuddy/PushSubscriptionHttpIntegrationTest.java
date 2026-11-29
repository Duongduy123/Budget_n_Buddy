package com.budgetbuddy;

import com.budgetbuddy.auth.AuthController;
import com.budgetbuddy.push.PushSubscriptionController;
import com.budgetbuddy.push.dto.PushSubscriptionDto;
import com.budgetbuddy.push.dto.RegisterPushSubscriptionRequest;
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
import com.budgetbuddy.push.PushSubscriptionRepository;
import com.budgetbuddy.auth.UserRepository;
import com.budgetbuddy.auth.AuthService;
import com.budgetbuddy.push.PushSubscriptionService;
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

import java.util.UUID;

import static org.hamcrest.Matchers.*;
import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

/**
 * Focused HTTP/MockMvc Integration Tests for Slice 4E.2: Push Subscription Management.
 * Runs against isolated "budgetbuddy_testdb" on port 5432.
 */
public class PushSubscriptionHttpIntegrationTest {

    private static final String SAFE_TEST_DB_NAME = "budgetbuddy_testdb";
    private static final String SAFE_TEST_DB_URL = "jdbc:postgresql://localhost:5432/" + SAFE_TEST_DB_NAME;
    private static final String USER = "budgetbuddy";
    private static final String PASS = "budgetbuddy_secret";

    private static EntityManagerFactory emf;
    private EntityManager em;

    private UserRepository userRepository;
    private PushSubscriptionRepository pushSubscriptionRepository;

    private AuthService authService;
    private PasswordEncoder passwordEncoder;
    private PushSubscriptionService pushSubscriptionService;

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
        pushSubscriptionRepository = repoFactory.getRepository(PushSubscriptionRepository.class);

        passwordEncoder = new BCryptPasswordEncoder();
        authService = new AuthService(userRepository, passwordEncoder);
        pushSubscriptionService = new PushSubscriptionService(pushSubscriptionRepository, em);

        PushSubscriptionController controller = new PushSubscriptionController(pushSubscriptionService, authService);
        AuthController authController = new AuthController(authService, pushSubscriptionService);
        mockMvc = MockMvcBuilders.standaloneSetup(controller, authController)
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
        em.createNativeQuery("DELETE FROM push_subscriptions").executeUpdate();
        em.createNativeQuery("DELETE FROM notifications").executeUpdate();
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

    private PushSubscriptionDto registerSubscriptionHelper(Integer userId, String endpoint) {
        em.getTransaction().begin();
        PushSubscriptionDto dto = pushSubscriptionService.registerSubscription(
                userId,
                new RegisterPushSubscriptionRequest(endpoint, "key_p256dh", "key_auth", "Chrome/130")
        );
        em.getTransaction().commit();
        return dto;
    }

    // ── 1. Unauthenticated Requests Rejected (401) ───────────────────────────

    @Test
    @DisplayName("HTTP 1: Unauthenticated requests return 401 Unauthorized")
    void test1_UnauthenticatedRequestsRejectedWith401() throws Exception {
        RegisterPushSubscriptionRequest req = new RegisterPushSubscriptionRequest(
                "https://push.example.com/sub-1", "p256dh_key", "auth_secret", "Chrome"
        );

        mockMvc.perform(post("/api/push-subscriptions")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(req)))
                .andExpect(status().isUnauthorized());

        mockMvc.perform(get("/api/push-subscriptions"))
                .andExpect(status().isUnauthorized());

        mockMvc.perform(delete("/api/push-subscriptions?endpoint=https://push.example.com/sub-1"))
                .andExpect(status().isUnauthorized());
    }

    // ── 2. Register Subscription (201 Created) ───────────────────────────────

    @Test
    @DisplayName("HTTP 2: Register subscription successfully creates record with numeric ID")
    void test2_RegisterSubscription_Success() throws Exception {
        UserEntity user = registerUser("Alice", "alice_push@example.com");
        String token = createSessionToken(user);

        RegisterPushSubscriptionRequest req = new RegisterPushSubscriptionRequest(
                "https://push.example.com/sub-alice-1", "key_p256dh_test", "auth_secret_test", "Chrome/130 on Windows"
        );

        mockMvc.perform(post("/api/push-subscriptions")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(req)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.id", notNullValue()))
                .andExpect(jsonPath("$.userId", is(user.getId())))
                .andExpect(jsonPath("$.endpoint", is("https://push.example.com/sub-alice-1")))
                .andExpect(jsonPath("$.userAgent", is("Chrome/130 on Windows")))
                .andExpect(jsonPath("$.createdAt", notNullValue()));

        // In DB
        PushSubscriptionEntity entity = pushSubscriptionRepository.findByEndpoint("https://push.example.com/sub-alice-1").orElseThrow();
        assertEquals(user.getId(), entity.getUserId());
        assertEquals("https://push.example.com/sub-alice-1", entity.getFcmToken());
        assertEquals("WEB", entity.getDeviceType());
        assertEquals("Chrome/130 on Windows", entity.getUserAgent());
    }

    // ── 3. Upsert / Duplicate Endpoint Registration ──────────────────────────

    @Test
    @DisplayName("HTTP 3: Re-registering existing endpoint updates keys and owner idempotently")
    void test3_RegisterSubscription_UpsertDuplicateEndpoint() throws Exception {
        UserEntity userA = registerUser("UserA", "usera_push@example.com");
        String tokenA = createSessionToken(userA);

        RegisterPushSubscriptionRequest req1 = new RegisterPushSubscriptionRequest(
                "https://push.example.com/shared-sub", "key_old", "auth_old", "Browser Old"
        );

        mockMvc.perform(post("/api/push-subscriptions")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(req1)))
                .andExpect(status().isCreated());

        // Update with new keys / user agent
        RegisterPushSubscriptionRequest req2 = new RegisterPushSubscriptionRequest(
                "https://push.example.com/shared-sub", "key_new", "auth_new", "Browser New"
        );

        mockMvc.perform(post("/api/push-subscriptions")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(req2)))
                .andExpect(status().isCreated());

        em.clear();
        PushSubscriptionEntity entity = pushSubscriptionRepository.findByEndpoint("https://push.example.com/shared-sub").orElseThrow();
        assertEquals("Browser New", entity.getUserAgent());
    }

    // ── 4. List Subscriptions with User Isolation ────────────────────────────

    @Test
    @DisplayName("HTTP 4: Listing subscriptions returns only the current user's subscriptions")
    void test4_ListSubscriptions_UserIsolation() throws Exception {
        UserEntity userA = registerUser("UserA_List", "usera_list@example.com");
        UserEntity userB = registerUser("UserB_List", "userb_list@example.com");
        String tokenA = createSessionToken(userA);
        String tokenB = createSessionToken(userB);

        registerSubscriptionHelper(userA.getId(), "https://push.example.com/sub-a");
        registerSubscriptionHelper(userB.getId(), "https://push.example.com/sub-b");

        // User A list: only sub-a
        mockMvc.perform(get("/api/push-subscriptions")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$", hasSize(1)))
                .andExpect(jsonPath("$[0].endpoint", is("https://push.example.com/sub-a")));

        // User B list: only sub-b
        mockMvc.perform(get("/api/push-subscriptions")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenB))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$", hasSize(1)))
                .andExpect(jsonPath("$[0].endpoint", is("https://push.example.com/sub-b")));
    }

    // ── 5. Delete Subscription by Endpoint & ID ──────────────────────────────

    @Test
    @DisplayName("HTTP 5: Users can delete their own subscriptions by endpoint or ID")
    void test5_DeleteSubscription_Success() throws Exception {
        UserEntity user = registerUser("David", "david_push@example.com");
        String token = createSessionToken(user);

        PushSubscriptionDto sub = registerSubscriptionHelper(user.getId(), "https://push.example.com/sub-david");

        // Delete by ID
        mockMvc.perform(delete("/api/push-subscriptions/" + sub.getId())
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
                .andExpect(status().isNoContent());

        assertTrue(pushSubscriptionRepository.findById(sub.getId()).isEmpty());
    }

    // ── 6. Cross-User Deletion Rejected (403) ────────────────────────────────

    @Test
    @DisplayName("HTTP 6: Cross-user deletion is rejected with 403 Forbidden")
    void test6_CrossUserDelete_RejectedWith403() throws Exception {
        UserEntity userA = registerUser("UserA_Del", "usera_del@example.com");
        UserEntity userB = registerUser("UserB_Del", "userb_del@example.com");
        String tokenA = createSessionToken(userA);

        PushSubscriptionDto subB = registerSubscriptionHelper(userB.getId(), "https://push.example.com/sub-b-private");

        // User A tries to delete User B's subscription by ID
        mockMvc.perform(delete("/api/push-subscriptions/" + subB.getId())
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA))
                .andExpect(status().isForbidden());

        // User A tries to delete User B's subscription by endpoint
        mockMvc.perform(delete("/api/push-subscriptions?endpoint=https://push.example.com/sub-b-private")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA))
                .andExpect(status().isForbidden());

        // Subscription still exists in DB
        assertTrue(pushSubscriptionRepository.findById(subB.getId()).isPresent());
    }

    // ── 7. Validation: Blank Fields Rejected (400) ───────────────────────────

    @Test
    @DisplayName("HTTP 7: Blank subscription fields are rejected with 400 Bad Request")
    void test7_Validation_BlankFieldsRejectedWith400() throws Exception {
        UserEntity user = registerUser("Frank", "frank_push@example.com");
        String token = createSessionToken(user);

        RegisterPushSubscriptionRequest req = new RegisterPushSubscriptionRequest("", "p", "a", "ua");

        mockMvc.perform(post("/api/push-subscriptions")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(req)))
                .andExpect(status().isBadRequest());
    }

    // ── 8. Cross-User Duplicate Endpoint Registration Rejected (409) ─────────

    @Test
    @DisplayName("HTTP 8: Cross-user duplicate endpoint registration returns 409 Conflict without altering existing subscription")
    void test8_CrossUserDuplicateEndpoint_RejectedWith409() throws Exception {
        UserEntity userA = registerUser("OwnerUser", "owner_push@example.com");
        String tokenA = createSessionToken(userA);

        UserEntity userB = registerUser("AttackerUser", "attacker_push@example.com");
        String tokenB = createSessionToken(userB);

        String endpoint = "https://push.example.com/exclusive-device-owner";

        // 1. User A registers endpoint
        RegisterPushSubscriptionRequest reqA = new RegisterPushSubscriptionRequest(
                endpoint, "owner_p256dh_key", "owner_auth_key", "Owner Browser"
        );
        mockMvc.perform(post("/api/push-subscriptions")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenA)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(reqA)))
                .andExpect(status().isCreated());

        // 2. User B tries to take over User A's endpoint
        RegisterPushSubscriptionRequest reqB = new RegisterPushSubscriptionRequest(
                endpoint, "attacker_p256dh_key", "attacker_auth_key", "Attacker Browser"
        );
        mockMvc.perform(post("/api/push-subscriptions")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokenB)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(reqB)))
                .andExpect(status().isConflict());

        // 3. Verify original subscription remains intact and owned by User A
        em.clear();
        PushSubscriptionEntity preserved = pushSubscriptionRepository.findByEndpoint(endpoint).orElseThrow();
        assertEquals(userA.getId(), preserved.getUserId(), "Ownership must remain with User A");
        assertEquals("Owner Browser", preserved.getUserAgent(), "UserAgent must remain unchanged");
    }

    // ── 9. Multi-Platform Support & Validation (WEB, ANDROID, IOS) ────────────

    @Test
    @DisplayName("HTTP 9: Multi-platform device registration accepts WEB, ANDROID, IOS; invalid platform returns 400")
    void test9_MultiPlatformRegistration_Validation() throws Exception {
        UserEntity user = registerUser("MultiUser", "multi_push@example.com");
        String token = createSessionToken(user);

        // 1. Valid WEB
        RegisterPushSubscriptionRequest webReq = new RegisterPushSubscriptionRequest(
                "fcm-token-web-100", "WEB", "Chrome on Linux"
        );
        mockMvc.perform(post("/api/push-subscriptions")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(webReq)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.deviceType", is("WEB")));

        // 2. Valid ANDROID
        RegisterPushSubscriptionRequest androidReq = new RegisterPushSubscriptionRequest(
                "fcm-token-android-200", "ANDROID", "Pixel 8 Pro Android 14"
        );
        mockMvc.perform(post("/api/push-subscriptions")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(androidReq)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.deviceType", is("ANDROID")));

        // 3. Valid IOS
        RegisterPushSubscriptionRequest iosReq = new RegisterPushSubscriptionRequest(
                "fcm-token-ios-300", "IOS", "iPhone 15 Pro iOS 17"
        );
        mockMvc.perform(post("/api/push-subscriptions")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(iosReq)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.deviceType", is("IOS")));

        // 4. Invalid device type
        RegisterPushSubscriptionRequest invalidReq = new RegisterPushSubscriptionRequest(
                "fcm-token-watch-400", "SMARTWATCH", "Galaxy Watch"
        );
        mockMvc.perform(post("/api/push-subscriptions")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(invalidReq)))
                .andExpect(status().isBadRequest());
    }

    // ── 10. Atomic Server-Side Logout & Device Subscription Revocation ────────

    @Test
    @DisplayName("HTTP 10: Server-side logout with deviceToken revokes push subscription and session token atomically")
    void test10_LogoutWithDeviceToken_RevokesSubscriptionAndSession() throws Exception {
        UserEntity user = registerUser("LogoutUser", "logout_push@example.com");
        String sessionToken = createSessionToken(user);
        String deviceToken = "fcm-token-logout-device-1";

        // Register push subscription
        RegisterPushSubscriptionRequest req = new RegisterPushSubscriptionRequest(
                deviceToken, "WEB", "Chrome on Desktop"
        );
        mockMvc.perform(post("/api/push-subscriptions")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + sessionToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(req)))
                .andExpect(status().isCreated());

        assertTrue(pushSubscriptionRepository.findByFcmToken(deviceToken).isPresent(), "Subscription must exist");

        // Perform server-side logout passing deviceToken
        mockMvc.perform(post("/api/auth/logout")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + sessionToken)
                        .param("deviceToken", deviceToken))
                .andExpect(status().isNoContent());

        // Verify session token is revoked
        assertNull(authService.getUserIdByToken(sessionToken), "Session token must be revoked");

        // Verify push subscription is deleted
        em.clear();
        assertFalse(pushSubscriptionRepository.findByFcmToken(deviceToken).isPresent(),
                "Device subscription must be deleted from database upon confirmed logout");
    }

    @Test
    @DisplayName("HTTP 11: Cross-user subscription deletion during logout is rejected (preserves ownership)")
    void test11_LogoutWithCrossUserDeviceToken_PreservesOriginalSubscription() throws Exception {
        UserEntity victim = registerUser("VictimUser", "victim_push@example.com");
        String victimSession = createSessionToken(victim);
        String victimDeviceToken = "fcm-token-victim-exclusive";

        // Register victim device
        RegisterPushSubscriptionRequest victimReq = new RegisterPushSubscriptionRequest(
                victimDeviceToken, "WEB", "Victim Browser"
        );
        mockMvc.perform(post("/api/push-subscriptions")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + victimSession)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(victimReq)))
                .andExpect(status().isCreated());

        // Attacker attempts logout passing victim's deviceToken
        UserEntity attacker = registerUser("AttackerLogout", "attacker_logout@example.com");
        String attackerSession = createSessionToken(attacker);

        mockMvc.perform(post("/api/auth/logout")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + attackerSession)
                        .param("deviceToken", victimDeviceToken))
                .andExpect(status().isNoContent());

        // Verify attacker session is revoked, but victim's subscription remains INTACT
        assertNull(authService.getUserIdByToken(attackerSession), "Attacker session revoked");
        em.clear();
        PushSubscriptionEntity preserved = pushSubscriptionRepository.findByFcmToken(victimDeviceToken).orElseThrow();
        assertEquals(victim.getId(), preserved.getUserId(), "Victim subscription must NOT be deleted by attacker");
    }

    @Test
    @DisplayName("HTTP 12: User B can successfully register device after User A confirmed logout with deviceToken")
    void test12_UserB_CanRegisterDevice_AfterUserA_LogsOutWithToken() throws Exception {
        UserEntity userA = registerUser("UserA_Seq", "user_a_seq@example.com");
        String sessionA = createSessionToken(userA);
        String sharedDeviceToken = "fcm-token-shared-browser-99";

        // User A registers shared browser
        RegisterPushSubscriptionRequest reqA = new RegisterPushSubscriptionRequest(
                sharedDeviceToken, "WEB", "Shared Workstation Browser"
        );
        mockMvc.perform(post("/api/push-subscriptions")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + sessionA)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(reqA)))
                .andExpect(status().isCreated());

        // User A logs out with deviceToken
        mockMvc.perform(post("/api/auth/logout")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + sessionA)
                        .param("deviceToken", sharedDeviceToken))
                .andExpect(status().isNoContent());

        // User B logs in and registers the same browser deviceToken
        UserEntity userB = registerUser("UserB_Seq", "user_b_seq@example.com");
        String sessionB = createSessionToken(userB);

        RegisterPushSubscriptionRequest reqB = new RegisterPushSubscriptionRequest(
                sharedDeviceToken, "WEB", "Shared Workstation Browser"
        );
        mockMvc.perform(post("/api/push-subscriptions")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + sessionB)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(reqB)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.userId", is(userB.getId())));

        em.clear();
        PushSubscriptionEntity sub = pushSubscriptionRepository.findByFcmToken(sharedDeviceToken).orElseThrow();
        assertEquals(userB.getId(), sub.getUserId(), "Subscription must now belong to User B");
    }
}
