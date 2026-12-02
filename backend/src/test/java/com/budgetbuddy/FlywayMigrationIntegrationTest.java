package com.budgetbuddy;

import org.flywaydb.core.Flyway;
import org.flywaydb.core.api.output.MigrateResult;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.net.URI;
import java.sql.*;
import java.util.ArrayList;
import java.util.List;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

import static org.junit.jupiter.api.Assertions.*;

/**
 * Isolated integration test for Flyway schema migration.
 *
 * P0 Safety Guarantee:
 * - This test is strictly forbidden from connecting to or cleaning the shared development database ("budgetbuddydb").
 * - A hard safety guard validates both the parsed JDBC database path AND the live connection via SELECT current_database(),
 *   ensuring destructive operations are ONLY allowed on the designated isolated test database ("budgetbuddy_testdb").
 */
public class FlywayMigrationIntegrationTest {

    public static final String SAFE_TEST_DB_NAME = "budgetbuddy_testdb";
    public static final String SAFE_TEST_DB_URL = System.getenv("BB_LEGACY_TEST_DB_URL");
    public static final String SHARED_DEV_DB_URL = "jdbc:postgresql://localhost:5432/budgetbuddydb";
    private static final String USER = "bb_test";
    private static final String PASS = "bb_local_acceptance";

    private static final Pattern JDBC_DB_PATTERN = Pattern.compile("^jdbc:postgresql://[^/]+/([^?#]+).*$");

    /**
     * Extracts the target database name from the JDBC URL path, ignoring query parameters.
     */
    public static String extractDatabaseName(String jdbcUrl) {
        if (jdbcUrl == null) return null;
        Matcher m = JDBC_DB_PATTERN.matcher(jdbcUrl.trim());
        if (m.matches()) {
            return m.group(1);
        }
        return null;
    }

    /**
     * Strict preflight safety guard:
     * 1. Validates that the parsed JDBC URL path exactly equals "budgetbuddy_testdb".
     * 2. Opens a test connection and executes "SELECT current_database()" to verify PostgreSQL runtime identity.
     */
    public static void assertSafeTestDatabase(String jdbcUrl, String user, String pass) {
        if (jdbcUrl == null) {
            throw new IllegalStateException("SAFETY GUARD VIOLATION: JDBC URL cannot be null.");
        }
        String dbName = extractDatabaseName(jdbcUrl);
        if (!SAFE_TEST_DB_NAME.equals(dbName)) {
            throw new IllegalStateException(
                "SAFETY GUARD VIOLATION: Target database in JDBC URL is '" + dbName + "', but only '" 
                + SAFE_TEST_DB_NAME + "' is permitted for destructive operations."
            );
        }

        // Live runtime database identity check
        if (user != null && pass != null) {
            try (Connection conn = DriverManager.getConnection(jdbcUrl, user, pass);
                 Statement stmt = conn.createStatement();
                 ResultSet rs = stmt.executeQuery("SELECT current_database()")) {
                if (rs.next()) {
                    String liveDb = rs.getString(1);
                    if (!SAFE_TEST_DB_NAME.equals(liveDb)) {
                        throw new IllegalStateException(
                            "SAFETY GUARD VIOLATION: Live PostgreSQL connection current_database() is '" + liveDb 
                            + "', expected '" + SAFE_TEST_DB_NAME + "'."
                        );
                    }
                } else {
                    throw new IllegalStateException("SAFETY GUARD VIOLATION: Unable to determine current_database().");
                }
            } catch (IllegalStateException e) {
                throw e;
            } catch (Exception e) {
                throw new IllegalStateException("SAFETY GUARD VIOLATION: Failed to verify live database identity: " + e.getMessage(), e);
            }
        }
    }

    @Test
    @DisplayName("P0: Safety guard must reject development database 'budgetbuddydb'")
    void testSafetyGuardRejectsDevDatabase() {
        IllegalStateException ex = assertThrows(IllegalStateException.class, () -> {
            assertSafeTestDatabase(SHARED_DEV_DB_URL, null, null);
        });
        assertTrue(ex.getMessage().contains("SAFETY GUARD VIOLATION"));
        assertTrue(ex.getMessage().contains("budgetbuddydb"));
    }

    @Test
    @DisplayName("P0: Safety guard must reject tricky URL with 'testdb' only in query parameter")
    void testSafetyGuardRejectsTrickyQueryParameterUrl() {
        String trickyUrl = "jdbc:postgresql://localhost:5432/budgetbuddydb?appName=testdb&env=budgetbuddy_testdb";
        IllegalStateException ex = assertThrows(IllegalStateException.class, () -> {
            assertSafeTestDatabase(trickyUrl, null, null);
        });
        assertTrue(ex.getMessage().contains("SAFETY GUARD VIOLATION"));
        assertTrue(ex.getMessage().contains("budgetbuddydb"));
    }

    @Test
    @DisplayName("Verify Flyway migration, validation, and repeat on isolated test database ('budgetbuddy_testdb')")
    void testFlywayMigrateAndValidateOnIsolatedTestDb() {
        // Enforce strict safety guard (both URL parsing and live current_database())
        assertSafeTestDatabase(SAFE_TEST_DB_URL, USER, PASS);

        Flyway flyway = Flyway.configure()
                .dataSource(SAFE_TEST_DB_URL, USER, PASS)
                .locations("classpath:db/migration")
                .cleanDisabled(false) // Allowed ONLY because safe test database guard passed
                .load();

        // 1. Clean isolated test schema
        flyway.clean();

        // 2. Resolve and migrate the complete checked-in chain (including V20).
        var expected = flyway.info().pending();
        String latest = java.util.Arrays.stream(expected).map(x -> x.getVersion()).max(org.flywaydb.core.api.MigrationVersion::compareTo).orElseThrow().toString();
        MigrateResult result = flyway.migrate();
        assertTrue(result.success, "Migration must be successful on test database");
        assertEquals(expected.length, result.migrationsExecuted, "Every resolved migration must execute");
        assertEquals(latest, result.targetSchemaVersion, "Target must match the latest checked-in migration");

        // 3. Validate
        assertDoesNotThrow(flyway::validate, "Flyway validate must pass without checksum or schema mismatches");

        // 4. Verify V2 and V3 schema structure via JDBC metadata
        try (Connection conn = DriverManager.getConnection(SAFE_TEST_DB_URL, USER, PASS)) {
            DatabaseMetaData metaData = conn.getMetaData();
            try (ResultSet rs = metaData.getColumns(null, null, "push_subscriptions", null)) {
                List<String> columnNames = new ArrayList<>();
                while (rs.next()) {
                    columnNames.add(rs.getString("COLUMN_NAME").toLowerCase());
                }
                assertTrue(columnNames.contains("fcm_token"), "V2 push_subscriptions must contain 'fcm_token'");
                assertTrue(columnNames.contains("device_type"), "V2 push_subscriptions must contain 'device_type'");
                assertFalse(columnNames.contains("p256dh"), "V2 push_subscriptions must NOT contain 'p256dh'");
                assertFalse(columnNames.contains("auth_key"), "V2 push_subscriptions must NOT contain 'auth_key'");
            }

            try (ResultSet rs = metaData.getColumns(null, null, "group_alert_evaluation_jobs", null)) {
                List<String> columnNames = new ArrayList<>();
                while (rs.next()) {
                    columnNames.add(rs.getString("COLUMN_NAME").toLowerCase());
                }
                assertTrue(columnNames.contains("id"), "V3 group_alert_evaluation_jobs must contain 'id'");
                assertTrue(columnNames.contains("group_budget_id"), "V3 group_alert_evaluation_jobs must contain 'group_budget_id'");
                assertTrue(columnNames.contains("requested_version"), "V3 group_alert_evaluation_jobs must contain 'requested_version'");
                assertTrue(columnNames.contains("processed_version"), "V3 group_alert_evaluation_jobs must contain 'processed_version'");
                assertTrue(columnNames.contains("status"), "V3 group_alert_evaluation_jobs must contain 'status'");
                assertTrue(columnNames.contains("available_at"), "V3 group_alert_evaluation_jobs must contain 'available_at'");
                assertTrue(columnNames.contains("locked_until"), "V3 group_alert_evaluation_jobs must contain 'locked_until'");
            }

            try (ResultSet rs = metaData.getColumns(null, null, "spring_session", null)) {
                List<String> columnNames = new ArrayList<>();
                while (rs.next()) {
                    columnNames.add(rs.getString("COLUMN_NAME").toLowerCase());
                }
                assertTrue(columnNames.contains("primary_id"), "V4 spring_session must contain 'primary_id'");
                assertTrue(columnNames.contains("session_id"), "V4 spring_session must contain 'session_id'");
                assertTrue(columnNames.contains("creation_time"), "V4 spring_session must contain 'creation_time'");
                assertTrue(columnNames.contains("last_access_time"), "V4 spring_session must contain 'last_access_time'");
                assertTrue(columnNames.contains("max_inactive_interval"), "V4 spring_session must contain 'max_inactive_interval'");
                assertTrue(columnNames.contains("expiry_time"), "V4 spring_session must contain 'expiry_time'");
            }
        } catch (SQLException e) {
            fail("Failed to verify schema metadata: " + e.getMessage());
        }

        // 5. Repeat / Idempotence check
        MigrateResult repeatResult = flyway.migrate();
        assertTrue(repeatResult.success, "Repeat migration must succeed idempotently");
        assertEquals(0, repeatResult.migrationsExecuted, "No new migrations should execute on repeat");
    }
}
