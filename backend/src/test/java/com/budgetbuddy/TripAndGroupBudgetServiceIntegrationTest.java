package com.budgetbuddy;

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
import com.budgetbuddy.alert.AlertEvaluationJobRepository;
import com.budgetbuddy.category.CategoryRepository;
import com.budgetbuddy.event.GroupBudgetCategoryLimitRepository;
import com.budgetbuddy.event.GroupBudgetMemberRepository;
import com.budgetbuddy.event.GroupBudgetRepository;
import com.budgetbuddy.transaction.TransactionRepository;
import com.budgetbuddy.event.TripRepository;
import com.budgetbuddy.auth.UserRepository;
import com.budgetbuddy.alert.AlertEvaluationJobEnqueueService;
import com.budgetbuddy.transaction.TransactionService;
import com.budgetbuddy.event.TripService;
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
import java.util.function.Supplier;

import static org.junit.jupiter.api.Assertions.*;

/**
 * Focused PostgreSQL 16 Integration & Service Tests for Slice 3B:
 * Covers 18 business service scenarios for TripService & TransactionService.
 *
 * Runs strictly against isolated "budgetbuddy_testdb" on port 5432 with Hibernate ddl-auto=validate.
 */
public class TripAndGroupBudgetServiceIntegrationTest {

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

    @BeforeAll
    static void setUpAll() {
        // Enforce safety guard against dev db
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

        // Clean tables in testdb before each test
        em.getTransaction().begin();
        em.createNativeQuery("DELETE FROM notifications").executeUpdate();
        em.createNativeQuery("DELETE FROM budget_alert_states").executeUpdate();
        em.createNativeQuery("DELETE FROM group_alert_evaluation_jobs").executeUpdate();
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
        return inTx(() -> {
            UserEntity user = new UserEntity(name, email, "hashed_pw");
            return userRepository.save(user);
        });
    }

    private CategoryEntity createTestCategory(String name, Integer ownerId) {
        return inTx(() -> {
            CategoryEntity cat = new CategoryEntity(name, true);
            cat.setUserId(ownerId);
            return categoryRepository.save(cat);
        });
    }

    // ── Scenario 1: Atomic creation of GroupBudget + Trip + OWNER membership ──
    @Test
    @DisplayName("Scenario 1: Atomic creation of GroupBudget + Trip + OWNER membership")
    void testScenario1_AtomicCreation() {
        UserEntity owner = createTestUser("Nguyen Van Owner", "owner1@test.com");
        LocalDate start = LocalDate.now().plusDays(1);
        LocalDate end = LocalDate.now().plusDays(5);

        TripEntity trip = inTx(() -> tripService.createTrip(owner.getId(), "Da Lat Trip", start, end, 10_000_000L));

        assertNotNull(trip.getId());
        assertEquals("Da Lat Trip", trip.getName());
        assertEquals(owner.getId(), trip.getCreatedBy());
        assertEquals(start, trip.getStartDate());
        assertEquals(end, trip.getEndDate());

        // Verify GroupBudget exists and matches
        Optional<GroupBudgetEntity> gbOpt = groupBudgetRepository.findById(trip.getGroupBudgetId());
        assertTrue(gbOpt.isPresent());
        assertEquals(10_000_000L, gbOpt.get().getTotalLimit());
        assertEquals(owner.getId(), gbOpt.get().getOwnerId());

        // Verify OWNER member exists
        List<GroupBudgetMemberEntity> members = groupBudgetMemberRepository.findByGroupBudgetId(trip.getGroupBudgetId());
        assertEquals(1, members.size());
        GroupBudgetMemberEntity member = members.get(0);
        assertEquals(owner.getId(), member.getUserId());
        assertEquals("OWNER", member.getRole());
        assertNull(member.getLeftAt());
    }

    // ── Scenario 2: Rollback when creation fails after earlier insert ─────────
    @Test
    @DisplayName("Scenario 2: Rollback when creation fails after earlier insert")
    void testScenario2_RollbackOnFailure() {
        UserEntity owner = createTestUser("Rollback User", "rollback@test.com");
        LocalDate start = LocalDate.now().plusDays(5);
        LocalDate end = LocalDate.now().plusDays(1); // Invalid: start > end

        // Validation rejects before persisting
        assertThrows(IllegalArgumentException.class, () -> {
            inTx(() -> tripService.createTrip(owner.getId(), "Invalid Trip", start, end, 5_000_000L));
        });
        assertEquals(0, groupBudgetRepository.count());
        assertEquals(0, tripRepository.count());
        assertEquals(0, groupBudgetMemberRepository.count());

        // Simulate transactional failure during multi-step write
        assertThrows(RuntimeException.class, () -> {
            inTx(() -> {
                GroupBudgetEntity gb = new GroupBudgetEntity(owner.getId(), 2_000_000L);
                groupBudgetRepository.save(gb);
                throw new RuntimeException("Simulated failure after inserting GroupBudget");
            });
        });

        assertEquals(0, groupBudgetRepository.count(), "Group budget must be rolled back");
    }

    // ── Scenario 3: Tracking-only GroupBudget (totalLimit = null) ─────────────
    @Test
    @DisplayName("Scenario 3: Tracking-only GroupBudget allows null totalLimit")
    void testScenario3_TrackingOnlyGroupBudget() {
        UserEntity owner = createTestUser("Tracking User", "tracking@test.com");
        TripEntity trip = inTx(() -> tripService.createTrip(owner.getId(), "Tracking Only Trip", LocalDate.now(), LocalDate.now().plusDays(3), null));

        assertNotNull(trip.getId());
        GroupBudgetEntity gb = groupBudgetRepository.findById(trip.getGroupBudgetId()).orElseThrow();
        assertNull(gb.getTotalLimit(), "Tracking-only budget has null total limit");
    }

    // ── Scenario 4: Active member access versus non-member denial ─────────────
    @Test
    @DisplayName("Scenario 4: Active member access vs non-member denial")
    void testScenario4_ActiveMemberAccessVsNonMember() {
        UserEntity owner = createTestUser("Owner 4", "owner4@test.com");
        UserEntity stranger = createTestUser("Stranger 4", "stranger4@test.com");

        TripEntity trip = inTx(() -> tripService.createTrip(owner.getId(), "Vung Tau Beach", LocalDate.now(), LocalDate.now().plusDays(2), 3_000_000L));

        // Owner can access
        TripEntity fetched = tripService.getTripById(trip.getId(), owner.getId());
        assertEquals(trip.getId(), fetched.getId());

        // Stranger is denied
        assertThrows(SecurityException.class, () -> {
            tripService.getTripById(trip.getId(), stranger.getId());
        });
    }

    // ── Scenario 5: OWNER-only update/delete/member management ────────────────
    @Test
    @DisplayName("Scenario 5: OWNER-only update/delete/member management")
    void testScenario5_OwnerOnlyRestrictions() {
        UserEntity owner = createTestUser("Owner 5", "owner5@test.com");
        UserEntity memberUser = createTestUser("Member 5", "member5@test.com");
        UserEntity anotherUser = createTestUser("Another 5", "another5@test.com");

        TripEntity trip = inTx(() -> tripService.createTrip(owner.getId(), "Phu Quoc Trip", LocalDate.now(), LocalDate.now().plusDays(4), 20_000_000L));
        inTx(() -> tripService.addMember(trip.getId(), owner.getId(), memberUser.getId()));

        // Member cannot update trip
        assertThrows(SecurityException.class, () -> {
            inTx(() -> tripService.updateTrip(trip.getId(), memberUser.getId(), "Hacked Name", null, null));
        });

        // Member cannot delete trip
        assertThrows(SecurityException.class, () -> {
            inTx(() -> tripService.deleteTrip(trip.getId(), memberUser.getId()));
        });

        // Member cannot add member
        assertThrows(SecurityException.class, () -> {
            inTx(() -> tripService.addMember(trip.getId(), memberUser.getId(), anotherUser.getId()));
        });

        // Member cannot remove member
        assertThrows(SecurityException.class, () -> {
            inTx(() -> tripService.removeMember(trip.getId(), memberUser.getId(), owner.getId()));
        });

        // Member cannot update group budget limit
        assertThrows(SecurityException.class, () -> {
            inTx(() -> tripService.updateGroupBudgetLimit(trip.getId(), memberUser.getId(), 30_000_000L));
        });
    }

    // ── Scenario 6: Duplicate active membership prevention ───────────────────
    @Test
    @DisplayName("Scenario 6: Duplicate active membership prevention")
    void testScenario6_DuplicateActiveMembershipPrevented() {
        UserEntity owner = createTestUser("Owner 6", "owner6@test.com");
        UserEntity member = createTestUser("Member 6", "member6@test.com");

        TripEntity trip = inTx(() -> tripService.createTrip(owner.getId(), "Nha Trang Trip", LocalDate.now(), LocalDate.now().plusDays(2), 5_000_000L));
        inTx(() -> tripService.addMember(trip.getId(), owner.getId(), member.getId()));

        // Attempting to add again while active throws IllegalStateException
        IllegalStateException ex = assertThrows(IllegalStateException.class, () -> {
            inTx(() -> tripService.addMember(trip.getId(), owner.getId(), member.getId()));
        });
        assertTrue(ex.getMessage().contains("already an active member"));
    }

    // ── Scenario 7: Member leave/removal and subsequent access denial ─────────
    @Test
    @DisplayName("Scenario 7: Member leave/removal and subsequent access denial")
    void testScenario7_MemberLeaveAndRemovalDenial() {
        UserEntity owner = createTestUser("Owner 7", "owner7@test.com");
        UserEntity member = createTestUser("Member 7", "member7@test.com");

        TripEntity trip = inTx(() -> tripService.createTrip(owner.getId(), "Sa Pa Trip", LocalDate.now(), LocalDate.now().plusDays(3), 8_000_000L));
        inTx(() -> tripService.addMember(trip.getId(), owner.getId(), member.getId()));

        // Member leaves
        inTx(() -> tripService.leaveTrip(trip.getId(), member.getId()));

        // Access denied
        assertThrows(SecurityException.class, () -> {
            tripService.getTripById(trip.getId(), member.getId());
        });

        // Active members list does not include member
        List<GroupBudgetMemberEntity> active = tripService.listActiveMembers(trip.getId(), owner.getId());
        assertEquals(1, active.size());
        assertEquals(owner.getId(), active.get(0).getUserId());
    }

    // ── Scenario 8: Rejoining policy with composite PK ───────────────────────
    @Test
    @DisplayName("Scenario 8: Rejoining policy reactivates composite PK record")
    void testScenario8_RejoiningPolicyReactivates() {
        UserEntity owner = createTestUser("Owner 8", "owner8@test.com");
        UserEntity member = createTestUser("Member 8", "member8@test.com");

        TripEntity trip = inTx(() -> tripService.createTrip(owner.getId(), "Hue Trip", LocalDate.now(), LocalDate.now().plusDays(3), 6_000_000L));
        inTx(() -> tripService.addMember(trip.getId(), owner.getId(), member.getId()));
        inTx(() -> tripService.leaveTrip(trip.getId(), member.getId()));

        // Rejoin
        GroupBudgetMemberEntity rejoined = inTx(() -> tripService.addMember(trip.getId(), owner.getId(), member.getId()));
        assertNull(rejoined.getLeftAt(), "leftAt must be cleared on rejoining");
        assertEquals("MEMBER", rejoined.getRole());

        // Verify total row count in table remains 2 (1 owner + 1 rejoined member, no duplicate composite PK)
        List<GroupBudgetMemberEntity> allDbMembers = groupBudgetMemberRepository.findByGroupBudgetId(trip.getGroupBudgetId());
        assertEquals(2, allDbMembers.size());

        // Member can access trip again
        TripEntity accessible = tripService.getTripById(trip.getId(), member.getId());
        assertEquals(trip.getId(), accessible.getId());
    }

    // ── Scenario 9: Prevent removal/leaving of sole OWNER ─────────────────────
    @Test
    @DisplayName("Scenario 9: Prevent removal/leaving of sole OWNER")
    void testScenario9_PreventRemovalOrLeavingOfSoleOwner() {
        UserEntity owner = createTestUser("Owner 9", "owner9@test.com");
        TripEntity trip = inTx(() -> tripService.createTrip(owner.getId(), "Can Tho Trip", LocalDate.now(), LocalDate.now().plusDays(2), 4_000_000L));

        // Owner cannot remove self as owner
        assertThrows(IllegalStateException.class, () -> {
            inTx(() -> tripService.removeMember(trip.getId(), owner.getId(), owner.getId()));
        });

        // Sole owner cannot leave trip
        assertThrows(IllegalStateException.class, () -> {
            inTx(() -> tripService.leaveTrip(trip.getId(), owner.getId()));
        });
    }

    // ── Scenario 10: Group total-limit and category-limit validation ──────────
    @Test
    @DisplayName("Scenario 10: Group total-limit and category-limit positive whole VND validation")
    void testScenario10_LimitValidations() {
        UserEntity owner = createTestUser("Owner 10", "owner10@test.com");
        CategoryEntity cat = createTestCategory("Food 10", null);

        // createTrip rejects limit <= 0
        assertThrows(IllegalArgumentException.class, () -> {
            inTx(() -> tripService.createTrip(owner.getId(), "Trip 10", LocalDate.now(), LocalDate.now().plusDays(1), 0L));
        });
        assertThrows(IllegalArgumentException.class, () -> {
            inTx(() -> tripService.createTrip(owner.getId(), "Trip 10", LocalDate.now(), LocalDate.now().plusDays(1), -100L));
        });

        TripEntity trip = inTx(() -> tripService.createTrip(owner.getId(), "Trip 10", LocalDate.now(), LocalDate.now().plusDays(1), 10_000_000L));

        // updateGroupBudgetLimit rejects limit <= 0
        assertThrows(IllegalArgumentException.class, () -> {
            inTx(() -> tripService.updateGroupBudgetLimit(trip.getId(), owner.getId(), 0L));
        });

        // setGroupCategoryLimit rejects limit <= 0 or null
        assertThrows(IllegalArgumentException.class, () -> {
            inTx(() -> tripService.setGroupCategoryLimit(trip.getId(), owner.getId(), cat.getId(), 0L));
        });
        assertThrows(IllegalArgumentException.class, () -> {
            inTx(() -> tripService.setGroupCategoryLimit(trip.getId(), owner.getId(), cat.getId(), null));
        });
    }

    // ── Scenario 11: Category ownership/access enforcement ───────────────────
    @Test
    @DisplayName("Scenario 11: Category ownership and access enforcement")
    void testScenario11_CategoryOwnershipEnforcement() {
        UserEntity owner = createTestUser("Owner 11", "owner11@test.com");
        UserEntity userB = createTestUser("User B 11", "userb11@test.com");

        CategoryEntity systemCat = createTestCategory("System Category", null);
        CategoryEntity ownerCat = createTestCategory("Owner Private Category", owner.getId());
        CategoryEntity userBCat = createTestCategory("User B Secret Category", userB.getId());

        TripEntity trip = inTx(() -> tripService.createTrip(owner.getId(), "Ha Giang Trip", LocalDate.now(), LocalDate.now().plusDays(3), 12_000_000L));

        // System category succeeds
        assertDoesNotThrow(() -> {
            inTx(() -> tripService.setGroupCategoryLimit(trip.getId(), owner.getId(), systemCat.getId(), 2_000_000L));
        });

        // Owner private category succeeds
        assertDoesNotThrow(() -> {
            inTx(() -> tripService.setGroupCategoryLimit(trip.getId(), owner.getId(), ownerCat.getId(), 3_000_000L));
        });

        // Other user's private category is rejected
        assertThrows(SecurityException.class, () -> {
            inTx(() -> tripService.setGroupCategoryLimit(trip.getId(), owner.getId(), userBCat.getId(), 1_000_000L));
        });
    }

    // ── Scenario 12: Attach/detach user's own transaction ────────────────────
    @Test
    @DisplayName("Scenario 12: Attach and detach user's own transaction")
    void testScenario12_AttachAndDetachOwnTransaction() {
        UserEntity owner = createTestUser("Owner 12", "owner12@test.com");
        CategoryEntity cat = createTestCategory("Travel 12", null);
        TripEntity trip = inTx(() -> tripService.createTrip(owner.getId(), "Quy Nhon Trip", LocalDate.now(), LocalDate.now().plusDays(2), 7_000_000L));

        TransactionEntity tx = inTx(() -> {
            TransactionEntity t = new TransactionEntity(owner.getId(), cat.getId(), 450_000L, LocalDateTime.now());
            return transactionService.createTransaction(t);
        });
        assertNull(tx.getTripId());

        // Attach to trip
        TransactionEntity attached = inTx(() -> tripService.attachTransaction(trip.getId(), tx.getId(), owner.getId()));
        assertEquals(trip.getId(), attached.getTripId());

        // Detach from trip
        TransactionEntity detached = inTx(() -> tripService.detachTransaction(tx.getId(), owner.getId()));
        assertNull(detached.getTripId());
    }

    // ── Scenario 13: Reject attachment of another user's transaction ─────────
    @Test
    @DisplayName("Scenario 13: Reject attachment of another user's transaction")
    void testScenario13_RejectAttachmentOfAnotherUserTransaction() {
        UserEntity owner = createTestUser("Owner 13", "owner13@test.com");
        UserEntity member = createTestUser("Member 13", "member13@test.com");
        CategoryEntity cat = createTestCategory("Hotel 13", null);

        TripEntity trip = inTx(() -> tripService.createTrip(owner.getId(), "Mui Ne Trip", LocalDate.now(), LocalDate.now().plusDays(2), 5_000_000L));
        inTx(() -> tripService.addMember(trip.getId(), owner.getId(), member.getId()));

        TransactionEntity ownerTx = inTx(() -> {
            TransactionEntity t = new TransactionEntity(owner.getId(), cat.getId(), 800_000L, LocalDateTime.now());
            return transactionService.createTransaction(t);
        });

        // Member attempts to attach owner's transaction
        final Integer ownerTxId = ownerTx.getId();
        assertThrows(SecurityException.class, () -> {
            inTx(() -> tripService.attachTransaction(trip.getId(), ownerTxId, member.getId()));
        });
    }

    // ── Scenario 14: Reject attachment by non-members / inactive members ─────
    @Test
    @DisplayName("Scenario 14: Reject attachment by non-members or inactive members")
    void testScenario14_RejectAttachmentByNonMembersOrInactive() {
        UserEntity owner = createTestUser("Owner 14", "owner14@test.com");
        UserEntity stranger = createTestUser("Stranger 14", "stranger14@test.com");
        UserEntity exMember = createTestUser("ExMember 14", "exmember14@test.com");
        CategoryEntity cat = createTestCategory("Flight 14", null);

        TripEntity trip = inTx(() -> tripService.createTrip(owner.getId(), "Phan Thiet Trip", LocalDate.now(), LocalDate.now().plusDays(2), 6_000_000L));
        inTx(() -> tripService.addMember(trip.getId(), owner.getId(), exMember.getId()));
        inTx(() -> tripService.leaveTrip(trip.getId(), exMember.getId()));

        TransactionEntity strangerTx = inTx(() -> transactionService.createTransaction(
                new TransactionEntity(stranger.getId(), cat.getId(), 500_000L, LocalDateTime.now())
        ));

        TransactionEntity exMemberTx = inTx(() -> transactionService.createTransaction(
                new TransactionEntity(exMember.getId(), cat.getId(), 300_000L, LocalDateTime.now())
        ));

        // Stranger cannot attach
        final Integer sTxId = strangerTx.getId();
        assertThrows(SecurityException.class, () -> {
            inTx(() -> tripService.attachTransaction(trip.getId(), sTxId, stranger.getId()));
        });

        // Ex-member cannot attach
        final Integer exTxId = exMemberTx.getId();
        assertThrows(SecurityException.class, () -> {
            inTx(() -> tripService.attachTransaction(trip.getId(), exTxId, exMember.getId()));
        });

        // Direct creation with tripId for non-member fails in TransactionService
        assertThrows(SecurityException.class, () -> {
            inTx(() -> transactionService.createTransaction(
                    new TransactionEntity(stranger.getId(), cat.getId(), 250_000L, LocalDateTime.now(), "memo", "MANUAL", trip.getId())
            ));
        });
    }

    // ── Scenario 15: Trip deletion preserves transactions and clears trip IDs ──
    @Test
    @DisplayName("Scenario 15: Trip deletion preserves transactions and clears trip IDs")
    void testScenario15_TripDeletionPreservesTransactionsAndClearsTripId() {
        UserEntity owner = createTestUser("Owner 15", "owner15@test.com");
        CategoryEntity cat = createTestCategory("Food 15", null);
        TripEntity trip = inTx(() -> tripService.createTrip(owner.getId(), "Deletion Trip", LocalDate.now(), LocalDate.now().plusDays(2), 5_000_000L));

        TransactionEntity tx = inTx(() -> {
            TransactionEntity t = new TransactionEntity(owner.getId(), cat.getId(), 900_000L, LocalDateTime.now());
            return transactionService.createTransaction(t);
        });
        inTx(() -> tripService.attachTransaction(trip.getId(), tx.getId(), owner.getId()));

        // Delete trip
        inTx(() -> tripService.deleteTrip(trip.getId(), owner.getId()));

        // Trip is gone
        assertTrue(tripRepository.findById(trip.getId()).isEmpty());

        // Clear persistence context to reload from PostgreSQL
        em.clear();

        // Transaction is PRESERVED, tripId is cleared
        TransactionEntity preservedTx = transactionRepository.findById(tx.getId()).orElseThrow();
        assertNull(preservedTx.getTripId(), "DB ON DELETE SET NULL must clear trip_id");
        assertEquals(900_000L, preservedTx.getAmount());
    }

    // ── Scenario 16: GroupBudget cleanup after trip deletion ─────────────────
    @Test
    @DisplayName("Scenario 16: GroupBudget cleaned up after trip deletion (no orphaned group budgets)")
    void testScenario16_GroupBudgetCleanedUpAfterTripDeletion() {
        UserEntity owner = createTestUser("Owner 16", "owner16@test.com");
        TripEntity trip = inTx(() -> tripService.createTrip(owner.getId(), "Cleanup Trip", LocalDate.now(), LocalDate.now().plusDays(2), 5_000_000L));
        Integer groupBudgetId = trip.getGroupBudgetId();

        inTx(() -> tripService.deleteTrip(trip.getId(), owner.getId()));

        // Verify group budget is NOT orphaned
        assertTrue(groupBudgetRepository.findById(groupBudgetId).isEmpty(), "GroupBudget must be deleted along with trip");
    }

    // ── Scenario 17: GroupBudget cascade deletion cleans up members & limits ─
    @Test
    @DisplayName("Scenario 17: GroupBudget deletion cascade preserves transactions through trip deletion")
    void testScenario17_CascadeDeletesMembersAndLimits() {
        UserEntity owner = createTestUser("Owner 17", "owner17@test.com");
        UserEntity member = createTestUser("Member 17", "member17@test.com");
        CategoryEntity cat = createTestCategory("Category 17", null);

        TripEntity trip = inTx(() -> tripService.createTrip(owner.getId(), "Cascade Trip", LocalDate.now(), LocalDate.now().plusDays(2), 5_000_000L));
        Integer groupBudgetId = trip.getGroupBudgetId();

        inTx(() -> tripService.addMember(trip.getId(), owner.getId(), member.getId()));
        inTx(() -> tripService.setGroupCategoryLimit(trip.getId(), owner.getId(), cat.getId(), 1_500_000L));

        TransactionEntity tx = inTx(() -> {
            TransactionEntity t = new TransactionEntity(owner.getId(), cat.getId(), 400_000L, LocalDateTime.now());
            return transactionService.createTransaction(t);
        });
        inTx(() -> tripService.attachTransaction(trip.getId(), tx.getId(), owner.getId()));

        // Delete trip
        inTx(() -> tripService.deleteTrip(trip.getId(), owner.getId()));

        // Invariant 1: Trip is deleted
        assertTrue(tripRepository.findById(trip.getId()).isEmpty(), "Trip must be deleted");

        // Invariant 2: GroupBudget is deleted
        assertTrue(groupBudgetRepository.findById(groupBudgetId).isEmpty(), "GroupBudget must be deleted");

        // Invariant 3: Memberships and group category limits are deleted
        assertEquals(0, groupBudgetMemberRepository.findByGroupBudgetId(groupBudgetId).size(), "Members cascade deleted");
        assertEquals(0, groupBudgetCategoryLimitRepository.findByGroupBudgetId(groupBudgetId).size(), "Category limits cascade deleted");

        // Invariant 4 & 5: Linked transactions remain persisted, and tripId values become null
        em.clear();
        Optional<TransactionEntity> reloadedTx = transactionRepository.findById(tx.getId());
        assertTrue(reloadedTx.isPresent(), "Transaction must remain persisted");
        assertNull(reloadedTx.get().getTripId(), "Transaction tripId must be set to null by DB ON DELETE SET NULL");
    }

    @Test
    @DisplayName("TransactionService: missing trip repository dependencies cannot silently bypass validation")
    void testTransactionServiceMissingDependenciesCannotBypassValidation() {
        AlertEvaluationJobRepository alertEvaluationJobRepository = new JpaRepositoryFactory(em).getRepository(AlertEvaluationJobRepository.class);
        AlertEvaluationJobEnqueueService enqueueService = new AlertEvaluationJobEnqueueService(alertEvaluationJobRepository);
        TransactionService incompleteService = new TransactionService(transactionRepository, categoryRepository, null, null, enqueueService);
        TransactionService noEnqueueService = new TransactionService(transactionRepository, categoryRepository);

        UserEntity user = createTestUser("Incomplete Dep User", "incompletedep@test.com");
        CategoryEntity cat = createTestCategory("Incomplete Dep Cat", null);

        // 0. Legacy constructor without enqueue service must throw IllegalStateException on financial write
        assertThrows(IllegalStateException.class, () -> {
            inTx(() -> noEnqueueService.createTransaction(new TransactionEntity(user.getId(), cat.getId(), 50_000L, LocalDateTime.now())));
        }, "Legacy constructor without enqueue service must throw IllegalStateException on financial write");

        // 1. createTransaction with tripId throws IllegalStateException
        TransactionEntity txWithTrip = new TransactionEntity(user.getId(), cat.getId(), 100_000L, LocalDateTime.now(), "note", "MANUAL", 9999);
        assertThrows(IllegalStateException.class, () -> {
            inTx(() -> incompleteService.createTransaction(txWithTrip));
        });

        // 2. updateTransaction with tripId throws IllegalStateException
        TransactionEntity regularTx = inTx(() -> incompleteService.createTransaction(new TransactionEntity(user.getId(), cat.getId(), 50_000L, LocalDateTime.now())));
        TransactionEntity updatePatch = new TransactionEntity();
        updatePatch.setTripId(9999);
        assertThrows(IllegalStateException.class, () -> {
            inTx(() -> incompleteService.updateTransaction(regularTx.getId(), updatePatch));
        });

        // 3. attachTransactionToTrip throws IllegalStateException
        assertThrows(IllegalStateException.class, () -> {
            inTx(() -> incompleteService.attachTransactionToTrip(regularTx.getId(), 9999, user.getId()));
        });
    }

    // ── Scenario 18: Concurrent / transactional rollback operations ──────────
    @Test
    @DisplayName("Scenario 18: Transactional rollback leaves database in clean state")
    void testScenario18_TransactionalRollbackCleanState() {
        UserEntity owner = createTestUser("Owner 18", "owner18@test.com");

        long initialTripCount = tripRepository.count();
        long initialGbCount = groupBudgetRepository.count();
        long initialGbmCount = groupBudgetMemberRepository.count();

        em.getTransaction().begin();
        try {
            GroupBudgetEntity gb = new GroupBudgetEntity(owner.getId(), 10_000_000L);
            gb = groupBudgetRepository.save(gb);

            // Intentionally trigger check constraint chk_trip_dates violation (start > end)
            TripEntity invalidTrip = new TripEntity(
                    "Invalid Dates Trip",
                    owner.getId(),
                    LocalDate.now().plusDays(10),
                    LocalDate.now().plusDays(2),
                    gb.getId()
            );
            tripRepository.save(invalidTrip);
            em.flush();
        } catch (Exception e) {
            em.getTransaction().rollback();
        }

        // Database row counts are completely unchanged
        assertEquals(initialTripCount, tripRepository.count());
        assertEquals(initialGbCount, groupBudgetRepository.count());
        assertEquals(initialGbmCount, groupBudgetMemberRepository.count());
    }
}
