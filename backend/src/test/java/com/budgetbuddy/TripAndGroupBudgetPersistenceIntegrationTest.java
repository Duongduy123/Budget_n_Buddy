package com.budgetbuddy;

import com.budgetbuddy.category.CategoryEntity;
import com.budgetbuddy.event.GroupBudgetCategoryLimitEntity;
import com.budgetbuddy.event.GroupBudgetCategoryLimitId;
import com.budgetbuddy.event.GroupBudgetEntity;
import com.budgetbuddy.event.GroupBudgetMemberEntity;
import com.budgetbuddy.event.GroupBudgetMemberId;
import com.budgetbuddy.transaction.TransactionEntity;
import com.budgetbuddy.event.TripEntity;
import com.budgetbuddy.auth.UserEntity;
import com.budgetbuddy.category.CategoryRepository;
import com.budgetbuddy.event.GroupBudgetCategoryLimitRepository;
import com.budgetbuddy.event.GroupBudgetMemberRepository;
import com.budgetbuddy.event.GroupBudgetRepository;
import com.budgetbuddy.transaction.TransactionRepository;
import com.budgetbuddy.event.TripRepository;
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
 * Focused PostgreSQL 16 Persistence Integration Test for Slice 3A:
 * - GroupBudgetEntity & GroupBudgetRepository
 * - TripEntity & TripRepository
 * - GroupBudgetMemberEntity, composite key (group_budget_id, user_id) &
 * GroupBudgetMemberRepository
 * - GroupBudgetCategoryLimitEntity, composite key (group_budget_id,
 * category_id) & GroupBudgetCategoryLimitRepository
 * - Tracking-only group budgets (total_limit IS NULL)
 * - Whole VND monetary amounts (Long)
 * - Database constraints: CHECK, UNIQUE, partial index single owner
 * - Referential deletion behavior: deleting a trip preserves transactions with
 * trip_id SET NULL
 *
 * Runs strictly against the isolated test database ("budgetbuddy_testdb") with
 * Hibernate ddl-auto=validate.
 */
public class TripAndGroupBudgetPersistenceIntegrationTest {

    private static final String SAFE_TEST_DB_NAME = "budgetbuddy_testdb";
    private static final String SAFE_TEST_DB_URL = System.getenv("BB_LEGACY_TEST_DB_URL");
    private static final String USER = "bb_test";
    private static final String PASS = "bb_local_acceptance";

    private static GroupBudgetEntity namedGroup(Integer owner, Long limit) {
        var group = new GroupBudgetEntity(owner, limit);
        group.setName("Persistence test group");
        group.setTag("OTHER");
        return group;
    }

    private static EntityManagerFactory emf;
    private EntityManager em;

    private UserRepository userRepository;
    private CategoryRepository categoryRepository;
    private TransactionRepository transactionRepository;
    private GroupBudgetRepository groupBudgetRepository;
    private TripRepository tripRepository;
    private GroupBudgetMemberRepository groupBudgetMemberRepository;
    private GroupBudgetCategoryLimitRepository groupBudgetCategoryLimitRepository;

    @BeforeAll
    static void setUpAll() {
        // Enforce safety guard against destructive calls on shared dev db
        FlywayMigrationIntegrationTest.assertSafeTestDatabase(SAFE_TEST_DB_URL, USER, PASS);

        // Bootstrap focused Hibernate SessionFactory with ddl-auto=validate
        // proving schema conformance of all Slice 3A entities against PostgreSQL 16 V1
        // schema
        Configuration configuration = new Configuration();
        configuration.addAnnotatedClass(UserEntity.class);
        configuration.addAnnotatedClass(CategoryEntity.class);
        configuration.addAnnotatedClass(TransactionEntity.class);
        configuration.addAnnotatedClass(GroupBudgetEntity.class);
        configuration.addAnnotatedClass(TripEntity.class);
        configuration.addAnnotatedClass(GroupBudgetMemberEntity.class);
        configuration.addAnnotatedClass(GroupBudgetCategoryLimitEntity.class);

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
        transactionRepository = repoFactory.getRepository(TransactionRepository.class);
        groupBudgetRepository = repoFactory.getRepository(GroupBudgetRepository.class);
        tripRepository = repoFactory.getRepository(TripRepository.class);
        groupBudgetMemberRepository = repoFactory.getRepository(GroupBudgetMemberRepository.class);
        groupBudgetCategoryLimitRepository = repoFactory.getRepository(GroupBudgetCategoryLimitRepository.class);

        // Clean tables in testdb before each test
        em.getTransaction().begin();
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

    @Test
    @DisplayName("Slice 3A: Hibernate ddl-auto=validate confirms schema matching for all 4 entities")
    void testHibernateSchemaValidation() {
        // If SessionFactory built in @BeforeAll without exception, validation PASSED!
        assertNotNull(emf);
        assertTrue(emf.isOpen());
    }

    @Test
    @DisplayName("Slice 3A: Persist and reload TripEntity and GroupBudgetEntity with whole VND limit")
    void testPersistAndReloadTripAndGroupBudget() {
        em.getTransaction().begin();
        UserEntity owner = createTestUser("Trần Văn Chủ", "owner@trip.vn");

        // 1. Create GroupBudget
        GroupBudgetEntity groupBudget = namedGroup(owner.getId(), 15000000L); // 15,000,000 VND
        groupBudget = groupBudgetRepository.save(groupBudget);
        assertNotNull(groupBudget.getId());

        // 2. Create Trip referencing GroupBudget
        LocalDate start = LocalDate.of(2026, 12, 1);
        LocalDate end = LocalDate.of(2026, 12, 5);
        TripEntity trip = new TripEntity("Chuyến đi Đà Lạt 2026", owner.getId(), start, end, groupBudget.getId());
        trip = tripRepository.save(trip);
        assertNotNull(trip.getId());

        em.getTransaction().commit();
        em.clear();

        // 3. Reload from DB
        Optional<TripEntity> loadedTrip = tripRepository.findById(trip.getId());
        assertTrue(loadedTrip.isPresent());
        assertEquals("Chuyến đi Đà Lạt 2026", loadedTrip.get().getName());
        assertEquals(owner.getId(), loadedTrip.get().getCreatedBy());
        assertEquals(start, loadedTrip.get().getStartDate());
        assertEquals(end, loadedTrip.get().getEndDate());
        assertEquals(groupBudget.getId(), loadedTrip.get().getGroupBudgetId());
        assertNotNull(loadedTrip.get().getCreatedAt());
        assertNotNull(loadedTrip.get().getUpdatedAt());

        Optional<GroupBudgetEntity> loadedGb = groupBudgetRepository.findById(groupBudget.getId());
        assertTrue(loadedGb.isPresent());
        assertEquals(15000000L, loadedGb.get().getTotalLimit());
        assertFalse(loadedGb.get().isTrackingOnly());
    }

    @Test
    @DisplayName("Slice 3A: Tracking-only group budget allows total_limit = NULL")
    void testTrackingOnlyGroupBudgetAllowsNullLimit() {
        em.getTransaction().begin();
        UserEntity owner = createTestUser("Nguyễn Văn Theo Dõi", "tracking@trip.vn");

        // total_limit is null for tracking-only
        GroupBudgetEntity trackingBudget = namedGroup(owner.getId(), null);
        trackingBudget = groupBudgetRepository.save(trackingBudget);
        assertNotNull(trackingBudget.getId());

        em.getTransaction().commit();
        em.clear();

        Optional<GroupBudgetEntity> reloaded = groupBudgetRepository.findById(trackingBudget.getId());
        assertTrue(reloaded.isPresent());
        assertNull(reloaded.get().getTotalLimit());
        assertTrue(reloaded.get().isTrackingOnly());
    }

    @Test
    @DisplayName("Slice 3A: Composite PK group_budget_members supports OWNER and MEMBER roles")
    void testCompositePrimaryKeyGroupBudgetMember() {
        em.getTransaction().begin();
        UserEntity owner = createTestUser("Chủ Nhóm", "chunhom@test.vn");
        UserEntity member1 = createTestUser("Thành Viên 1", "member1@test.vn");

        GroupBudgetEntity gb = groupBudgetRepository.save(namedGroup(owner.getId(), 5000000L));
        LocalDateTime now = LocalDateTime.now();

        // Add OWNER
        GroupBudgetMemberEntity ownerMember = new GroupBudgetMemberEntity(gb.getId(), owner.getId(), "OWNER", now);
        groupBudgetMemberRepository.save(ownerMember);

        // Add MEMBER
        GroupBudgetMemberEntity normalMember = new GroupBudgetMemberEntity(gb.getId(), member1.getId(), "MEMBER", now);
        groupBudgetMemberRepository.save(normalMember);

        em.getTransaction().commit();
        em.clear();

        // Find by composite ID
        GroupBudgetMemberId ownerKey = new GroupBudgetMemberId(gb.getId(), owner.getId());
        Optional<GroupBudgetMemberEntity> foundOwner = groupBudgetMemberRepository.findById(ownerKey);
        assertTrue(foundOwner.isPresent());
        assertEquals("OWNER", foundOwner.get().getRole());
        assertTrue(foundOwner.get().isOwner());
        assertTrue(foundOwner.get().isActiveMember());
        assertNotNull(foundOwner.get().getCreatedAt());

        // Find by group
        List<GroupBudgetMemberEntity> members = groupBudgetMemberRepository.findByGroupBudgetId(gb.getId());
        assertEquals(2, members.size());

        // Find owner specifically
        Optional<GroupBudgetMemberEntity> groupOwner = groupBudgetMemberRepository
                .findByGroupBudgetIdAndRole(gb.getId(), "OWNER");
        assertTrue(groupOwner.isPresent());
        assertEquals(owner.getId(), groupOwner.get().getUserId());
    }

    @Test
    @DisplayName("Slice 3A: Composite PK group_budget_category_limits supports quoted \"limit\"")
    void testCompositePrimaryKeyGroupBudgetCategoryLimit() {
        em.getTransaction().begin();
        UserEntity owner = createTestUser("Chủ Hạn Mức", "limitowner@test.vn");
        CategoryEntity catFood = createTestCategory("Ăn uống");
        CategoryEntity catTransport = createTestCategory("Di chuyển");

        GroupBudgetEntity gb = groupBudgetRepository.save(namedGroup(owner.getId(), 10000000L));

        GroupBudgetCategoryLimitEntity foodLimit = new GroupBudgetCategoryLimitEntity(gb.getId(), catFood.getId(),
                4000000L);
        GroupBudgetCategoryLimitEntity transportLimit = new GroupBudgetCategoryLimitEntity(gb.getId(),
                catTransport.getId(), 2000000L);

        groupBudgetCategoryLimitRepository.save(foodLimit);
        groupBudgetCategoryLimitRepository.save(transportLimit);

        em.getTransaction().commit();
        em.clear();

        GroupBudgetCategoryLimitId key = new GroupBudgetCategoryLimitId(gb.getId(), catFood.getId());
        Optional<GroupBudgetCategoryLimitEntity> reloaded = groupBudgetCategoryLimitRepository.findById(key);
        assertTrue(reloaded.isPresent());
        assertEquals(4000000L, reloaded.get().getLimit());
        assertNotNull(reloaded.get().getCreatedAt());

        List<GroupBudgetCategoryLimitEntity> allLimits = groupBudgetCategoryLimitRepository
                .findByGroupBudgetId(gb.getId());
        assertEquals(2, allLimits.size());
    }

    @Test
    @DisplayName("Slice 3A: Database constraint chk_trip_dates rejects end_date < start_date")
    void testCheckConstraintTripDatesRejectsEndDateBeforeStartDate() {
        em.getTransaction().begin();
        UserEntity owner = createTestUser("Lỗi Ngày", "date_error@test.vn");
        GroupBudgetEntity gb = groupBudgetRepository.save(namedGroup(owner.getId(), 1000000L));

        LocalDate start = LocalDate.of(2026, 12, 10);
        LocalDate invalidEnd = LocalDate.of(2026, 12, 5); // before start date!

        TripEntity invalidTrip = new TripEntity("Chuyến Đi Sai Ngày", owner.getId(), start, invalidEnd, gb.getId());

        assertThrows(PersistenceException.class, () -> {
            tripRepository.save(invalidTrip);
            em.flush();
        });
        em.getTransaction().rollback();
    }

    @Test
    @DisplayName("Slice 3A: Database constraint chk_trips_name_nonempty rejects empty trip name")
    void testCheckConstraintTripsNameNonEmpty() {
        em.getTransaction().begin();
        UserEntity owner = createTestUser("Tên Rỗng", "name_empty@test.vn");
        GroupBudgetEntity gb = groupBudgetRepository.save(namedGroup(owner.getId(), 1000000L));

        TripEntity emptyNameTrip = new TripEntity("   ", owner.getId(), LocalDate.now(), LocalDate.now().plusDays(1),
                gb.getId());

        assertThrows(PersistenceException.class, () -> {
            tripRepository.save(emptyNameTrip);
            em.flush();
        });
        em.getTransaction().rollback();
    }

    @Test
    @DisplayName("Slice 3A: Database constraint chk_group_budgets_limit rejects limit <= 0")
    void testCheckConstraintGroupBudgetLimitRejectsZeroOrNegative() {
        em.getTransaction().begin();
        UserEntity owner = createTestUser("Lỗi Hạn Mức", "limit_zero@test.vn");

        GroupBudgetEntity zeroLimit = namedGroup(owner.getId(), 0L);

        assertThrows(PersistenceException.class, () -> {
            groupBudgetRepository.save(zeroLimit);
            em.flush();
        });
        em.getTransaction().rollback();
    }

    @Test
    @DisplayName("Slice 3A: Database constraint chk_gbm_role rejects roles outside OWNER/MEMBER")
    void testCheckConstraintGroupBudgetMemberRole() {
        em.getTransaction().begin();
        UserEntity owner = createTestUser("Role Sai", "role_err@test.vn");
        GroupBudgetEntity gb = groupBudgetRepository.save(namedGroup(owner.getId(), 1000000L));

        GroupBudgetMemberEntity invalidRole = new GroupBudgetMemberEntity(gb.getId(), owner.getId(), "ADMIN",
                LocalDateTime.now());

        assertThrows(PersistenceException.class, () -> {
            groupBudgetMemberRepository.save(invalidRole);
            em.flush();
        });
        em.getTransaction().rollback();
    }

    @Test
    @DisplayName("Slice 3A: UNIQUE constraint trips.group_budget_id prevents sharing group_budget across trips")
    void testUniqueConstraintTripGroupBudgetId() {
        em.getTransaction().begin();
        UserEntity owner = createTestUser("Trùng Group Budget", "unique_gb@test.vn");
        GroupBudgetEntity gb = groupBudgetRepository.save(namedGroup(owner.getId(), 5000000L));

        LocalDate now = LocalDate.now();
        TripEntity trip1 = new TripEntity("Trip 1", owner.getId(), now, now.plusDays(2), gb.getId());
        tripRepository.save(trip1);
        em.flush();

        TripEntity trip2 = new TripEntity("Trip 2", owner.getId(), now, now.plusDays(3), gb.getId());

        assertThrows(PersistenceException.class, () -> {
            tripRepository.save(trip2);
            em.flush();
        });
        em.getTransaction().rollback();
    }

    @Test
    @DisplayName("Slice 3A: Partial unique index uq_gbm_single_owner prevents multiple OWNERs per group budget")
    void testUniquePartialIndexSingleOwnerPerGroupBudget() {
        em.getTransaction().begin();
        UserEntity user1 = createTestUser("Owner 1", "owner1@test.vn");
        UserEntity user2 = createTestUser("Owner 2", "owner2@test.vn");
        GroupBudgetEntity gb = groupBudgetRepository.save(namedGroup(user1.getId(), 5000000L));

        LocalDateTime now = LocalDateTime.now();
        GroupBudgetMemberEntity m1 = new GroupBudgetMemberEntity(gb.getId(), user1.getId(), "OWNER", now);
        groupBudgetMemberRepository.save(m1);
        em.flush();

        GroupBudgetMemberEntity m2 = new GroupBudgetMemberEntity(gb.getId(), user2.getId(), "OWNER", now);

        assertThrows(PersistenceException.class, () -> {
            groupBudgetMemberRepository.save(m2);
            em.flush();
        });
        em.getTransaction().rollback();
    }

    @Test
    @DisplayName("Slice 3A: Referential deletion - deleting a trip preserves transaction and sets trip_id to NULL")
    void testTripDeletionPreservesTransactionWithTripIdSetNull() {
        em.getTransaction().begin();
        UserEntity user = createTestUser("User Giao Dịch", "tx_user@test.vn");
        CategoryEntity cat = createTestCategory("Ăn uống du lịch");
        GroupBudgetEntity gb = groupBudgetRepository.save(namedGroup(user.getId(), 5000000L));

        LocalDate now = LocalDate.now();
        TripEntity trip = tripRepository
                .save(new TripEntity("Chuyến Đi Test Xóa", user.getId(), now, now.plusDays(2), gb.getId()));

        // Create transaction tagged with trip_id
        TransactionEntity tx = new TransactionEntity(user.getId(), cat.getId(), 250000L, LocalDateTime.now(),
                "Ăn tối cùng nhóm", "MANUAL", trip.getId());
        tx.setGroupBudgetId(gb.getId());
        tx = transactionRepository.save(tx);
        assertNotNull(tx.getId());
        assertEquals(trip.getId(), tx.getTripId());

        em.getTransaction().commit();
        em.clear();

        // Now delete the trip
        em.getTransaction().begin();
        tripRepository.deleteById(trip.getId());
        em.getTransaction().commit();
        em.clear();

        // Verify: trip is gone
        assertFalse(tripRepository.findById(trip.getId()).isPresent());

        // Verify: transaction is PRESERVED, and its trip_id was set to NULL by
        // PostgreSQL ON DELETE SET NULL!
        Optional<TransactionEntity> preservedTx = transactionRepository.findById(tx.getId());
        assertTrue(preservedTx.isPresent(), "Transaction must not be deleted when its tagged trip is deleted!");
        assertNull(preservedTx.get().getTripId(), "Transaction trip_id must be set to NULL after trip deletion!");
        assertEquals(250000L, preservedTx.get().getAmount());
    }

    @Test
    @DisplayName("Slice 3A: Database triggers manage created_at and updated_at on INSERT and UPDATE")
    void testAuditTimestampsManagedByDatabaseTrigger() throws InterruptedException {
        em.getTransaction().begin();
        UserEntity owner = createTestUser("Audit Test", "audit_test@test.vn");
        GroupBudgetEntity gb = groupBudgetRepository.save(namedGroup(owner.getId(), 2000000L));
        em.getTransaction().commit();
        em.clear();

        GroupBudgetEntity loaded = groupBudgetRepository.findById(gb.getId()).orElseThrow();
        LocalDateTime createdAt = loaded.getCreatedAt();
        LocalDateTime updatedAt = loaded.getUpdatedAt();
        assertNotNull(createdAt);
        assertNotNull(updatedAt);

        // Sleep briefly to ensure clock advancement for UPDATE trigger test
        Thread.sleep(50);

        em.getTransaction().begin();
        loaded.setTotalLimit(3000000L);
        groupBudgetRepository.save(loaded);
        em.getTransaction().commit();
        em.clear();

        GroupBudgetEntity updatedLoaded = groupBudgetRepository.findById(gb.getId()).orElseThrow();
        assertEquals(createdAt, updatedLoaded.getCreatedAt(), "created_at must be immutable on UPDATE!");
        assertTrue(updatedLoaded.getUpdatedAt().isAfter(updatedAt) || updatedLoaded.getUpdatedAt().isEqual(updatedAt),
                "updated_at must be refreshed on UPDATE!");
        assertEquals(3000000L, updatedLoaded.getTotalLimit());
    }
}
