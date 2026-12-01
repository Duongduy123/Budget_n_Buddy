package com.budgetbuddy.category;

import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.Test;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DriverManagerDataSource;

import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;

/** V19 repairs only the ten exact corrupted SYSTEM category names, preserving IDs and references. */
class SystemCategoryNameRepairMigrationPostgresTest {
    private static final List<String> CORRUPTED = List.of("?n u?ng", "Di chuy?n", "Mua s?m", "Th?c ph?m", "Gi?i tr?",
            "Ti?n ?ch", "Gi?o d?c", "S?c kh?e", "Nh? ?", "Kh?c");
    private static final List<String> FIXED = List.of("Ăn uống", "Di chuyển", "Mua sắm", "Thực phẩm", "Giải trí",
            "Tiện ích", "Giáo dục", "Sức khỏe", "Nhà ở", "Khác");

    private static Flyway flyway(String url, String schema, String target) {
        return Flyway.configure().dataSource(url, "bb_test", "bb_local_acceptance").schemas(schema).defaultSchema(schema)
                .target(target).load();
    }

    @Test void freshChainSeedsCorrectVietnameseSystemNames() {
        String url = System.getenv("BB_TEST_DB_URL");
        assertNotNull(url);
        String schema = "cat_fresh_" + UUID.randomUUID().toString().replace("-", "");
        flyway(url, schema, "19").migrate();
        var db = new JdbcTemplate(new DriverManagerDataSource(url + "?currentSchema=" + schema, "bb_test", "bb_local_acceptance"));
        assertEquals(FIXED, db.queryForList("SELECT name FROM categories WHERE user_id IS NULL ORDER BY id", String.class));
        assertEquals(0, db.queryForObject("SELECT count(*) FROM categories WHERE name LIKE '%?%'", Integer.class));
    }

    @Test void upgradePreservesIdsReferencesUserCategoriesAndReportsCollisionsWithoutMerging() {
        String url = System.getenv("BB_TEST_DB_URL");
        assertNotNull(url);
        String schema = "cat_upgrade_" + UUID.randomUUID().toString().replace("-", "");
        flyway(url, schema, "18").migrate();
        var db = new JdbcTemplate(new DriverManagerDataSource(url + "?currentSchema=" + schema, "bb_test", "bb_local_acceptance"));
        Map<String, Integer> idsBefore = new java.util.LinkedHashMap<>();
        for (String name : CORRUPTED) idsBefore.put(name, db.queryForObject("SELECT id FROM categories WHERE user_id IS NULL AND name=?", Integer.class, name));
        int user = db.queryForObject("INSERT INTO users(name,email,password_hash) VALUES ('Owner','cat-owner@test.invalid','unused') RETURNING id", Integer.class);
        // A user category that happens to carry a corrupted-looking label must never be renamed.
        int userCategory = db.queryForObject("INSERT INTO categories(user_id,name) VALUES (?,'Kh?c') RETURNING id", Integer.class, user);
        int userOwnFixed = db.queryForObject("INSERT INTO categories(user_id,name) VALUES (?,'Ăn uống') RETURNING id", Integer.class, user);
        // A reference to a corrupted system category must survive the rename.
        int tx = db.queryForObject("INSERT INTO transactions(user_id,category_id,amount,date) VALUES (?,?,12345,CURRENT_TIMESTAMP) RETURNING id",
                Integer.class, user, idsBefore.get("Ti?n ?ch"));
        // Collision: a system category with the correct name already exists -> corrupted row must stay (reported, not merged).
        db.update("INSERT INTO categories(user_id,name) VALUES (NULL,'Khác')");

        flyway(url, schema, "19").migrate();

        for (int i = 0; i < CORRUPTED.size(); i++) {
            int id = idsBefore.get(CORRUPTED.get(i));
            String name = db.queryForObject("SELECT name FROM categories WHERE id=?", String.class, id);
            if (CORRUPTED.get(i).equals("Kh?c")) assertEquals("Kh?c", name, "collision is left untouched for a bounded manual decision");
            else assertEquals(FIXED.get(i), name);
        }
        assertEquals("Kh?c", db.queryForObject("SELECT name FROM categories WHERE id=?", String.class, userCategory));
        assertEquals("Ăn uống", db.queryForObject("SELECT name FROM categories WHERE id=?", String.class, userOwnFixed));
        assertEquals(idsBefore.get("Ti?n ?ch"), db.queryForObject("SELECT category_id FROM transactions WHERE id=?", Integer.class, tx));
        assertEquals("Tiện ích", db.queryForObject("SELECT c.name FROM transactions t JOIN categories c ON c.id=t.category_id WHERE t.id=?", String.class, tx));
        assertEquals(1, db.queryForObject("SELECT count(*) FROM categories WHERE user_id IS NULL AND name='Khác'", Integer.class));
        // Re-running is a no-op.
        assertEquals(0, flyway(url, schema, "19").migrate().migrationsExecuted);
    }
}
