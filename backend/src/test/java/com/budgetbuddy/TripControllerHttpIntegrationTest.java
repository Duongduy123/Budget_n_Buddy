package com.budgetbuddy;

import com.budgetbuddy.event.TripController;
import com.budgetbuddy.event.dto.AddMemberRequest;
import com.budgetbuddy.event.dto.CreateTripRequest;
import com.budgetbuddy.event.dto.SetGroupCategoryLimitRequest;
import com.budgetbuddy.event.dto.UpdateTripRequest;
import com.budgetbuddy.alert.AlertEvaluationJobEntity;
import com.budgetbuddy.budget.BudgetCategoryLimitEntity;
import com.budgetbuddy.budget.BudgetEntity;
import com.budgetbuddy.category.CategoryEntity;
import com.budgetbuddy.event.GroupBudgetCategoryLimitEntity;
import com.budgetbuddy.event.GroupBudgetEntity;
import com.budgetbuddy.event.GroupBudgetMemberEntity;
import com.budgetbuddy.transaction.TransactionEntity;
import com.budgetbuddy.event.TripEntity;
import com.budgetbuddy.auth.UserEntity;
import com.budgetbuddy.common.exception.GlobalExceptionHandler;
import com.budgetbuddy.alert.AlertEvaluationJobRepository;
import com.budgetbuddy.category.CategoryRepository;
import com.budgetbuddy.event.GroupBudgetCategoryLimitRepository;
import com.budgetbuddy.event.GroupBudgetMemberRepository;
import com.budgetbuddy.event.GroupBudgetRepository;
import com.budgetbuddy.transaction.TransactionRepository;
import com.budgetbuddy.event.TripRepository;
import com.budgetbuddy.auth.UserRepository;
import com.budgetbuddy.alert.AlertEvaluationJobEnqueueService;
import com.budgetbuddy.auth.AuthService;
import com.budgetbuddy.transaction.TransactionService;
import com.budgetbuddy.event.TripService;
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
import java.util.Optional;

import static org.hamcrest.Matchers.*;
import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

/**
 * Focused HTTP/MockMvc Integration Tests for Slice 3C.1:
 * Covers 18 HTTP API scenarios for TripController through controller endpoints.
 *
 * Runs strictly against isolated "budgetbuddy_testdb" on port 5432 with Hibernate ddl-auto=validate.
 */
public class TripControllerHttpIntegrationTest {

    private static final String SAFE_TEST_DB_NAME = "budgetbuddy_testdb";
    private static final String SAFE_TEST_DB_URL = "jdbc:postgresql://localhost:5432/" + SAFE_TEST_DB_NAME;
    private static final String USER = "budgetbuddy";
    private static final String PASS = "budgetbuddy_secret";

    private static EntityManagerFactory emf;
    private EntityManager em;

    private UserRepository userRepository;
    private CategoryRepository categoryRepository;
    private TransactionRepository transactionRepository;
    private GroupBudgetRepository groupBudgetRepository;
    private TripRepository tripRepository;
    private GroupBudgetMemberRepository groupBudgetMemberRepository;
    private GroupBudgetCategoryLimitRepository groupBudgetCategoryLimitRepository;

    private TripService tripService;
    private TransactionService transactionService;
    private AuthService authService;
    private PasswordEncoder passwordEncoder;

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
        configuration.addAnnotatedClass(AlertEvaluationJobEntity.class);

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
        transactionRepository = repoFactory.getRepository(TransactionRepository.class);
        groupBudgetRepository = repoFactory.getRepository(GroupBudgetRepository.class);
        tripRepository = repoFactory.getRepository(TripRepository.class);
        groupBudgetMemberRepository = repoFactory.getRepository(GroupBudgetMemberRepository.class);
        groupBudgetCategoryLimitRepository = repoFactory.getRepository(GroupBudgetCategoryLimitRepository.class);
        AlertEvaluationJobRepository alertEvaluationJobRepository = repoFactory.getRepository(AlertEvaluationJobRepository.class);
        AlertEvaluationJobEnqueueService enqueueService = new AlertEvaluationJobEnqueueService(alertEvaluationJobRepository);

        passwordEncoder = new BCryptPasswordEncoder();
        authService = new AuthService(userRepository, passwordEncoder);

        tripService = new TripService(
                tripRepository,
                groupBudgetRepository,
                groupBudgetMemberRepository,
                groupBudgetCategoryLimitRepository,
                userRepository,
                categoryRepository,
                transactionRepository
        );

        transactionService = new TransactionService(
                transactionRepository,
                categoryRepository,
                tripRepository,
                groupBudgetMemberRepository,
                enqueueService
        );

        TripController tripController = new TripController(tripService, authService, userRepository);
        mockMvc = MockMvcBuilders.standaloneSetup(tripController)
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

        // Clean tables before each test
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
            if (em.getTransaction().isActive()) {
                em.getTransaction().rollback();
            }
            em.close();
        }
    }

    private UserEntity registerUser(String name, String email, String password) {
        em.getTransaction().begin();
        UserEntity user = new UserEntity(name, email, passwordEncoder.encode(password));
        user = userRepository.save(user);
        em.getTransaction().commit();
        return user;
    }

    private String createSessionToken(UserEntity user) {
        String token = "jwt_" + java.util.UUID.randomUUID();
        authService.registerToken(token, user.getId());
        return token;
    }

    private CategoryEntity createCategory(String name, Integer ownerId) {
        em.getTransaction().begin();
        CategoryEntity cat = new CategoryEntity(name, true);
        cat.setUserId(ownerId);
        cat = categoryRepository.save(cat);
        em.getTransaction().commit();
        return cat;
    }

    // ── 1. Unauthenticated access returns 401 ─────────────────────────────────
    @Test
    @DisplayName("HTTP 1: Unauthenticated access returns 401")
    void test1_UnauthenticatedReturns401() throws Exception {
        mockMvc.perform(get("/api/trips"))
                .andExpect(status().isUnauthorized());

        CreateTripRequest validReq = new CreateTripRequest("Trip 1", LocalDate.now(), LocalDate.now().plusDays(2), 1_000_000L);
        mockMvc.perform(post("/api/trips")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(validReq)))
                .andExpect(status().isUnauthorized());
    }

    // ── 2. Invalid or revoked token returns 401 ───────────────────────────────
    @Test
    @DisplayName("HTTP 2: Invalid or revoked token returns 401")
    void test2_InvalidOrRevokedTokenReturns401() throws Exception {
        // Invalid token
        mockMvc.perform(get("/api/trips")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer invalid_token_12345"))
                .andExpect(status().isUnauthorized());

        // Revoked token
        UserEntity user = registerUser("Revoked User", "revoked@test.com", "secret123");
        String token = createSessionToken(user);
        authService.revokeToken(token);

        mockMvc.perform(get("/api/trips")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
                .andExpect(status().isUnauthorized());
    }

    // ── 3. Authenticated user creates Trip and becomes OWNER ──────────────────
    @Test
    @DisplayName("HTTP 3: Authenticated user creates Trip and becomes OWNER")
    void test3_CreateTripBecomesOwner() throws Exception {
        UserEntity owner = registerUser("Owner 3", "owner3@test.com", "secret123");
        String token = createSessionToken(owner);

        CreateTripRequest req = new CreateTripRequest(
                "Nha Trang Holiday",
                LocalDate.now().plusDays(2),
                LocalDate.now().plusDays(6),
                15_000_000L
        );

        mockMvc.perform(post("/api/trips")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(req)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.id", notNullValue()))
                .andExpect(jsonPath("$.name", is("Nha Trang Holiday")))
                .andExpect(jsonPath("$.createdBy", is(owner.getId())))
                .andExpect(jsonPath("$.groupBudgetId", notNullValue()));

        // Verify owner membership in DB
        Optional<TripEntity> tripOpt = tripRepository.findAll().stream().findFirst();
        assertTrue(tripOpt.isPresent());
        boolean isOwner = groupBudgetMemberRepository.findByGroupBudgetIdAndUserIdAndLeftAtIsNull(
                tripOpt.get().getGroupBudgetId(), owner.getId()
        ).map(m -> "OWNER".equals(m.getRole())).orElse(false);
        assertTrue(isOwner, "Creator must have role OWNER");
    }

    // ── 4. Trip creation response uses numeric IDs ────────────────────────────
    @Test
    @DisplayName("HTTP 4: Trip creation response uses numeric IDs")
    void test4_TripCreationResponseUsesNumericIds() throws Exception {
        UserEntity owner = registerUser("Owner 4", "owner4@test.com", "secret123");
        String token = createSessionToken(owner);

        CreateTripRequest req = new CreateTripRequest(
                "Numeric ID Trip",
                LocalDate.now().plusDays(1),
                LocalDate.now().plusDays(3),
                5_000_000L
        );

        mockMvc.perform(post("/api/trips")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(req)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.id", isA(Number.class)))
                .andExpect(jsonPath("$.createdBy", isA(Number.class)))
                .andExpect(jsonPath("$.groupBudgetId", isA(Number.class)));
    }

    // ── 5. OWNER can update and delete ────────────────────────────────────────
    @Test
    @DisplayName("HTTP 5: OWNER can update and delete Trip")
    void test5_OwnerCanUpdateAndDelete() throws Exception {
        UserEntity owner = registerUser("Owner 5", "owner5@test.com", "secret123");
        String token = createSessionToken(owner);

        em.getTransaction().begin();
        TripEntity trip = tripService.createTrip(owner.getId(), "Original Trip", LocalDate.now(), LocalDate.now().plusDays(3), 5_000_000L);
        em.getTransaction().commit();

        UpdateTripRequest updateReq = new UpdateTripRequest("Renamed Trip", LocalDate.now().plusDays(1), LocalDate.now().plusDays(4));

        // Update succeeds
        mockMvc.perform(put("/api/trips/" + trip.getId())
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(updateReq)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.name", is("Renamed Trip")));

        // Delete succeeds
        mockMvc.perform(delete("/api/trips/" + trip.getId())
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
                .andExpect(status().isNoContent());

        assertTrue(tripRepository.findById(trip.getId()).isEmpty(), "Trip must be deleted from DB");
    }

    // ── 6. Active MEMBER can view ─────────────────────────────────────────────
    @Test
    @DisplayName("HTTP 6: Active MEMBER can view Trip")
    void test6_ActiveMemberCanView() throws Exception {
        UserEntity owner = registerUser("Owner 6", "owner6@test.com", "secret123");
        UserEntity member = registerUser("Member 6", "member6@test.com", "secret123");
        String memberToken = createSessionToken(member);

        em.getTransaction().begin();
        TripEntity trip = tripService.createTrip(owner.getId(), "Member View Trip", LocalDate.now(), LocalDate.now().plusDays(3), 6_000_000L);
        tripService.addMember(trip.getId(), owner.getId(), member.getId());
        em.getTransaction().commit();

        mockMvc.perform(get("/api/trips/" + trip.getId())
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + memberToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id", is(trip.getId())))
                .andExpect(jsonPath("$.name", is("Member View Trip")));
    }

    // ── 7. Non-member cannot view ─────────────────────────────────────────────
    @Test
    @DisplayName("HTTP 7: Non-member cannot view Trip (403 Forbidden)")
    void test7_NonMemberCannotView() throws Exception {
        UserEntity owner = registerUser("Owner 7", "owner7@test.com", "secret123");
        UserEntity stranger = registerUser("Stranger 7", "stranger7@test.com", "secret123");
        String strangerToken = createSessionToken(stranger);

        em.getTransaction().begin();
        TripEntity trip = tripService.createTrip(owner.getId(), "Secret Trip", LocalDate.now(), LocalDate.now().plusDays(2), 2_000_000L);
        em.getTransaction().commit();

        mockMvc.perform(get("/api/trips/" + trip.getId())
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + strangerToken))
                .andExpect(status().isForbidden());
    }

    // ── 8. Inactive member cannot view ────────────────────────────────────────
    @Test
    @DisplayName("HTTP 8: Inactive member cannot view Trip (403 Forbidden)")
    void test8_InactiveMemberCannotView() throws Exception {
        UserEntity owner = registerUser("Owner 8", "owner8@test.com", "secret123");
        UserEntity exMember = registerUser("ExMember 8", "ex8@test.com", "secret123");
        String exMemberToken = createSessionToken(exMember);

        em.getTransaction().begin();
        TripEntity trip = tripService.createTrip(owner.getId(), "Ex Member Trip", LocalDate.now(), LocalDate.now().plusDays(2), 3_000_000L);
        tripService.addMember(trip.getId(), owner.getId(), exMember.getId());
        tripService.leaveTrip(trip.getId(), exMember.getId());
        em.getTransaction().commit();

        mockMvc.perform(get("/api/trips/" + trip.getId())
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + exMemberToken))
                .andExpect(status().isForbidden());
    }

    // ── 9. MEMBER cannot perform OWNER-only actions ───────────────────────────
    @Test
    @DisplayName("HTTP 9: MEMBER cannot perform OWNER-only actions (403 Forbidden)")
    void test9_MemberCannotPerformOwnerActions() throws Exception {
        UserEntity owner = registerUser("Owner 9", "owner9@test.com", "secret123");
        UserEntity member = registerUser("Member 9", "member9@test.com", "secret123");
        UserEntity stranger = registerUser("Stranger 9", "stranger9@test.com", "secret123");
        String memberToken = createSessionToken(member);

        em.getTransaction().begin();
        TripEntity trip = tripService.createTrip(owner.getId(), "Guarded Trip", LocalDate.now(), LocalDate.now().plusDays(2), 4_000_000L);
        tripService.addMember(trip.getId(), owner.getId(), member.getId());
        em.getTransaction().commit();

        // Member cannot update trip
        mockMvc.perform(put("/api/trips/" + trip.getId())
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + memberToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"name\":\"Hacked\"}"))
                .andExpect(status().isForbidden());

        // Member cannot delete trip
        mockMvc.perform(delete("/api/trips/" + trip.getId())
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + memberToken))
                .andExpect(status().isForbidden());

        // Member cannot add members
        mockMvc.perform(post("/api/trips/" + trip.getId() + "/members")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + memberToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"userId\":" + stranger.getId() + "}"))
                .andExpect(status().isForbidden());

        // Member cannot remove member
        mockMvc.perform(delete("/api/trips/" + trip.getId() + "/members/" + owner.getId())
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + memberToken))
                .andExpect(status().isForbidden());

        // Member cannot update group budget
        mockMvc.perform(put("/api/trips/" + trip.getId() + "/budget")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + memberToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"totalLimit\":10000000}"))
                .andExpect(status().isForbidden());
    }

    // ── 10. Owner can add/remove valid members ────────────────────────────────
    @Test
    @DisplayName("HTTP 10: Owner can add and remove valid members")
    void test10_OwnerCanAddAndRemoveMembers() throws Exception {
        UserEntity owner = registerUser("Owner 10", "owner10@test.com", "secret123");
        UserEntity newMember = registerUser("New Member 10", "new10@test.com", "secret123");
        String ownerToken = createSessionToken(owner);

        em.getTransaction().begin();
        TripEntity trip = tripService.createTrip(owner.getId(), "Team Trip", LocalDate.now(), LocalDate.now().plusDays(3), 5_000_000L);
        em.getTransaction().commit();

        // Add member -> 201
        AddMemberRequest addReq = new AddMemberRequest(newMember.getId());
        mockMvc.perform(post("/api/trips/" + trip.getId() + "/members")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + ownerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(addReq)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.userId", is(newMember.getId())))
                .andExpect(jsonPath("$.role", is("MEMBER")));

        // List members
        mockMvc.perform(get("/api/trips/" + trip.getId() + "/members")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + ownerToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$", hasSize(2)));

        // Remove member -> 204
        mockMvc.perform(delete("/api/trips/" + trip.getId() + "/members/" + newMember.getId())
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + ownerToken))
                .andExpect(status().isNoContent());

        // Member is no longer active
        assertFalse(groupBudgetMemberRepository.existsByGroupBudgetIdAndUserIdAndLeftAtIsNull(trip.getGroupBudgetId(), newMember.getId()));
    }

    // ── 11. Sole OWNER cannot leave ───────────────────────────────────────────
    @Test
    @DisplayName("HTTP 11: Sole OWNER cannot leave (409 Conflict)")
    void test11_SoleOwnerCannotLeave() throws Exception {
        UserEntity owner = registerUser("Owner 11", "owner11@test.com", "secret123");
        String ownerToken = createSessionToken(owner);

        em.getTransaction().begin();
        TripEntity trip = tripService.createTrip(owner.getId(), "Solo Trip", LocalDate.now(), LocalDate.now().plusDays(2), 2_000_000L);
        em.getTransaction().commit();

        mockMvc.perform(post("/api/trips/" + trip.getId() + "/leave")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + ownerToken))
                .andExpect(status().isConflict());
    }

    // ── 12. Tracking-only GroupBudget serializes totalLimit as null ───────────
    @Test
    @DisplayName("HTTP 12: Tracking-only GroupBudget serializes totalLimit as null")
    void test12_TrackingOnlyGroupBudgetSerializesNullLimit() throws Exception {
        UserEntity owner = registerUser("Owner 12", "owner12@test.com", "secret123");
        String ownerToken = createSessionToken(owner);

        CreateTripRequest req = new CreateTripRequest(
                "Tracking Trip",
                LocalDate.now().plusDays(1),
                LocalDate.now().plusDays(3),
                null // tracking only
        );

        mockMvc.perform(post("/api/trips")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + ownerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(req)))
                .andExpect(status().isCreated());

        Optional<TripEntity> tripOpt = tripRepository.findAll().stream().findFirst();
        assertTrue(tripOpt.isPresent());

        mockMvc.perform(get("/api/trips/" + tripOpt.get().getId() + "/budget")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + ownerToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.totalLimit").value(nullValue()));
    }

    // ── 13. Category-limit validation and authorization ───────────────────────
    @Test
    @DisplayName("HTTP 13: Category-limit validation and authorization")
    void test13_CategoryLimitValidationAndAuth() throws Exception {
        UserEntity owner = registerUser("Owner 13", "owner13@test.com", "secret123");
        UserEntity otherUser = registerUser("Other 13", "other13@test.com", "secret123");
        String ownerToken = createSessionToken(owner);

        CategoryEntity systemCat = createCategory("Food System", null);
        CategoryEntity strangerCat = createCategory("Secret Private", otherUser.getId());

        em.getTransaction().begin();
        TripEntity trip = tripService.createTrip(owner.getId(), "Budget Trip", LocalDate.now(), LocalDate.now().plusDays(2), 10_000_000L);
        em.getTransaction().commit();

        // Valid limit on system category -> 200
        SetGroupCategoryLimitRequest validReq = new SetGroupCategoryLimitRequest(2_000_000L);
        mockMvc.perform(put("/api/trips/" + trip.getId() + "/budget/categories/" + systemCat.getId())
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + ownerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(validReq)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.limit", is(2000000)))
                .andExpect(jsonPath("$.categoryId", is(systemCat.getId())));

        // Invalid limit <= 0 -> 400 Bad Request
        SetGroupCategoryLimitRequest invalidReq = new SetGroupCategoryLimitRequest(0L);
        mockMvc.perform(put("/api/trips/" + trip.getId() + "/budget/categories/" + systemCat.getId())
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + ownerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(invalidReq)))
                .andExpect(status().isBadRequest());

        // Stranger private category -> 403 Forbidden
        mockMvc.perform(put("/api/trips/" + trip.getId() + "/budget/categories/" + strangerCat.getId())
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + ownerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(validReq)))
                .andExpect(status().isForbidden());
    }

    // ── 14. User can attach/detach their own transaction ─────────────────────
    @Test
    @DisplayName("HTTP 14: User can attach and detach their own transaction")
    void test14_AttachAndDetachOwnTransaction() throws Exception {
        UserEntity owner = registerUser("Owner 14", "owner14@test.com", "secret123");
        String ownerToken = createSessionToken(owner);
        CategoryEntity cat = createCategory("Flight 14", null);

        em.getTransaction().begin();
        TripEntity trip = tripService.createTrip(owner.getId(), "Flight Trip", LocalDate.now(), LocalDate.now().plusDays(2), 8_000_000L);
        TransactionEntity tx = transactionService.createTransaction(new TransactionEntity(owner.getId(), cat.getId(), 1_200_000L, LocalDateTime.now()));
        em.getTransaction().commit();

        // Attach -> 200
        mockMvc.perform(post("/api/trips/" + trip.getId() + "/transactions/" + tx.getId())
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + ownerToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id", is(tx.getId())))
                .andExpect(jsonPath("$.tripId", is(trip.getId())));

        // Detach -> 204
        mockMvc.perform(delete("/api/trips/" + trip.getId() + "/transactions/" + tx.getId())
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + ownerToken))
                .andExpect(status().isNoContent());

        em.clear();
        assertNull(transactionRepository.findById(tx.getId()).get().getTripId());
    }

    // ── 15. User cannot attach another user's transaction ────────────────────
    @Test
    @DisplayName("HTTP 15: User cannot attach another user's transaction (403 Forbidden)")
    void test15_UserCannotAttachAnotherUserTransaction() throws Exception {
        UserEntity owner = registerUser("Owner 15", "owner15@test.com", "secret123");
        UserEntity member = registerUser("Member 15", "member15@test.com", "secret123");
        String memberToken = createSessionToken(member);
        CategoryEntity cat = createCategory("Hotel 15", null);

        em.getTransaction().begin();
        TripEntity trip = tripService.createTrip(owner.getId(), "Hotel Trip", LocalDate.now(), LocalDate.now().plusDays(2), 5_000_000L);
        tripService.addMember(trip.getId(), owner.getId(), member.getId());
        TransactionEntity ownerTx = transactionService.createTransaction(new TransactionEntity(owner.getId(), cat.getId(), 750_000L, LocalDateTime.now()));
        em.getTransaction().commit();

        // Member attempts to attach owner's transaction -> 403 Forbidden
        mockMvc.perform(post("/api/trips/" + trip.getId() + "/transactions/" + ownerTx.getId())
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + memberToken))
                .andExpect(status().isForbidden());
    }

    // ── 16. Invalid payload returns appropriate HTTP errors ───────────────────
    @Test
    @DisplayName("HTTP 16: Invalid payload returns appropriate 400 Bad Request")
    void test16_InvalidPayloadReturns400() throws Exception {
        UserEntity owner = registerUser("Owner 16", "owner16@test.com", "secret123");
        String ownerToken = createSessionToken(owner);

        // Blank name
        CreateTripRequest blankNameReq = new CreateTripRequest("   ", LocalDate.now(), LocalDate.now().plusDays(1), 1_000_000L);
        mockMvc.perform(post("/api/trips")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + ownerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(blankNameReq)))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error", notNullValue()));

        // Start date after end date
        CreateTripRequest badDatesReq = new CreateTripRequest("Bad Dates", LocalDate.now().plusDays(5), LocalDate.now().plusDays(2), 1_000_000L);
        mockMvc.perform(post("/api/trips")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + ownerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(badDatesReq)))
                .andExpect(status().isBadRequest());
    }

    // ── 17. Trip deletion preserves transactions and clears tripId ────────────
    @Test
    @DisplayName("HTTP 17: Trip deletion preserves transactions and clears tripId")
    void test17_TripDeletionPreservesTransactions() throws Exception {
        UserEntity owner = registerUser("Owner 17", "owner17@test.com", "secret123");
        String ownerToken = createSessionToken(owner);
        CategoryEntity cat = createCategory("Food 17", null);

        em.getTransaction().begin();
        TripEntity trip = tripService.createTrip(owner.getId(), "Deletion HTTP Trip", LocalDate.now(), LocalDate.now().plusDays(2), 5_000_000L);
        TransactionEntity tx = transactionService.createTransaction(new TransactionEntity(owner.getId(), cat.getId(), 500_000L, LocalDateTime.now()));
        tripService.attachTransaction(trip.getId(), tx.getId(), owner.getId());
        em.getTransaction().commit();

        // Delete trip via HTTP DELETE -> 204
        mockMvc.perform(delete("/api/trips/" + trip.getId())
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + ownerToken))
                .andExpect(status().isNoContent());

        // Trip is gone
        assertTrue(tripRepository.findById(trip.getId()).isEmpty());

        // Transaction is preserved with tripId = null
        em.clear();
        Optional<TransactionEntity> reloadedTx = transactionRepository.findById(tx.getId());
        assertTrue(reloadedTx.isPresent());
        assertNull(reloadedTx.get().getTripId(), "DB ON DELETE SET NULL clears tripId");
    }

    // ── 18. Authenticated identity cannot be spoofed using payload/params ──────
    @Test
    @DisplayName("HTTP 18: Authenticated identity cannot be spoofed using request payload/params")
    void test18_IdentityCannotBeSpoofed() throws Exception {
        UserEntity realUser = registerUser("Real User", "real@test.com", "secret123");
        UserEntity targetVictim = registerUser("Victim User", "victim@test.com", "secret123");
        String realUserToken = createSessionToken(realUser);

        // Attempt to pass spoofed createdBy / ownerId in JSON body
        String spoofedPayload = "{"
                + "\"name\":\"Spoof Attempt Trip\","
                + "\"startDate\":\"" + LocalDate.now().plusDays(1) + "\","
                + "\"endDate\":\"" + LocalDate.now().plusDays(3) + "\","
                + "\"totalLimit\":5000000,"
                + "\"createdBy\":" + targetVictim.getId() + ","
                + "\"ownerId\":" + targetVictim.getId()
                + "}";

        mockMvc.perform(post("/api/trips")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + realUserToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(spoofedPayload))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.createdBy", is(realUser.getId()))) // Real user is assigned, NOT victim!
                .andExpect(jsonPath("$.createdBy", not(targetVictim.getId())));
    }

    // ── 19. Read group category limits: active member vs non-member ───────────
    @Test
    @DisplayName("HTTP 19: Read group category limits: active member vs non-member")
    void test19_ReadGroupCategoryLimitsActiveMemberVsNonMember() throws Exception {
        UserEntity owner = registerUser("Owner 19", "owner19@test.com", "secret123");
        UserEntity stranger = registerUser("Stranger 19", "stranger19@test.com", "secret123");
        String ownerToken = createSessionToken(owner);
        String strangerToken = createSessionToken(stranger);

        CategoryEntity cat = createCategory("Food 19", null);

        em.getTransaction().begin();
        TripEntity trip = tripService.createTrip(owner.getId(), "Category Limit Read Trip", LocalDate.now(), LocalDate.now().plusDays(3), 10_000_000L);
        tripService.setGroupCategoryLimit(trip.getId(), owner.getId(), cat.getId(), 2_500_000L);
        em.getTransaction().commit();

        // Active member (owner) reads category limits -> 200 OK
        mockMvc.perform(get("/api/trips/" + trip.getId() + "/budget/categories")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + ownerToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$", hasSize(1)))
                .andExpect(jsonPath("$[0].categoryId", is(cat.getId())))
                .andExpect(jsonPath("$[0].limit", is(2500000)));

        // Non-member is rejected with 403 Forbidden
        mockMvc.perform(get("/api/trips/" + trip.getId() + "/budget/categories")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + strangerToken))
                .andExpect(status().isForbidden());
    }

    // ── 20. Detach transaction path consistency rejects wrong trip ────────────
    @Test
    @DisplayName("HTTP 20: Detach transaction path consistency rejects wrong trip URL")
    void test20_DetachTransactionPathConsistencyRejectsWrongTrip() throws Exception {
        UserEntity owner = registerUser("Owner 20", "owner20@test.com", "secret123");
        String ownerToken = createSessionToken(owner);
        CategoryEntity cat = createCategory("Travel 20", null);

        em.getTransaction().begin();
        TripEntity tripA = tripService.createTrip(owner.getId(), "Trip Alpha", LocalDate.now(), LocalDate.now().plusDays(2), 5_000_000L);
        TripEntity tripB = tripService.createTrip(owner.getId(), "Trip Beta", LocalDate.now(), LocalDate.now().plusDays(3), 6_000_000L);
        TransactionEntity tx = transactionService.createTransaction(new TransactionEntity(owner.getId(), cat.getId(), 600_000L, LocalDateTime.now()));
        tx = tripService.attachTransaction(tripB.getId(), tx.getId(), owner.getId());
        em.getTransaction().commit();

        assertEquals(tripB.getId(), tx.getTripId());

        // Attempting to detach tx from Trip A through URL referencing Trip A must be rejected -> 400 Bad Request
        mockMvc.perform(delete("/api/trips/" + tripA.getId() + "/transactions/" + tx.getId())
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + ownerToken))
                .andExpect(status().isBadRequest());

        // Verify transaction is still attached to Trip B
        em.clear();
        TransactionEntity stillAttachedTx = transactionRepository.findById(tx.getId()).orElseThrow();
        assertEquals(tripB.getId(), stillAttachedTx.getTripId());

        // Detaching through the correct Trip B URL succeeds -> 204 No Content
        mockMvc.perform(delete("/api/trips/" + tripB.getId() + "/transactions/" + tx.getId())
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + ownerToken))
                .andExpect(status().isNoContent());

        // Verify transaction tripId is now cleared to null
        em.clear();
        TransactionEntity detachedTx = transactionRepository.findById(tx.getId()).orElseThrow();
        assertNull(detachedTx.getTripId());
    }
}
