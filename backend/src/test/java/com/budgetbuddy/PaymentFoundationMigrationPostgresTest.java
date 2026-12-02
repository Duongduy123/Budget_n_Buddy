package com.budgetbuddy;

import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.Test;
import java.sql.*;
import java.util.UUID;
import static org.junit.jupiter.api.Assertions.*;

/** Verifies upgrade on an isolated schema, without modifying application/test fixtures. */
class PaymentFoundationMigrationPostgresTest {
    @Test void duplicatePlansAbortMigrationWithoutDiscardingHistory() throws Exception {
        String url=java.util.Objects.requireNonNull(System.getenv("BB_TEST_DB_URL"), "Use the owned test runner");
        String user=System.getenv().getOrDefault("BB_TEST_DB_USER","bb_test");
        String password=System.getenv().getOrDefault("BB_TEST_DB_PASSWORD","bb_local_acceptance");
        String schema="plan_upgrade_"+UUID.randomUUID().toString().replace("-","");
        try(Connection connection=DriverManager.getConnection(url,user,password)) {
            try {
                Flyway.configure().dataSource(url,user,password).schemas(schema).defaultSchema(schema).target("14").load().migrate();
                connection.setSchema(schema);
                execute(connection,"INSERT INTO users(name,email,password_hash) VALUES ('Plan','plan@test.invalid','hash')");
                execute(connection,"INSERT INTO daily_plans(user_id,plan_date,title,total_budget,allocated_amount) VALUES (1,CURRENT_DATE,'A',500,0),(1,CURRENT_DATE,'B',500,0)");
                assertThrows(org.flywaydb.core.api.FlywayException.class,()->Flyway.configure().dataSource(url,user,password).schemas(schema).defaultSchema(schema).load().migrate());
                assertEquals(2,scalar(connection,"SELECT count(*) FROM daily_plans"));
                assertEquals(0,scalar(connection,"SELECT count(*) FROM information_schema.columns WHERE table_schema='"+schema+"' AND table_name='daily_plans' AND column_name='version'"));
            } finally { execute(connection,"DROP SCHEMA IF EXISTS "+schema+" CASCADE"); }
        }
    }
    @Test void upgradeRetainsBalancesAndEnforcesPaymentAndNotificationConstraints() throws Exception {
        String url = java.util.Objects.requireNonNull(System.getenv("BB_TEST_DB_URL"), "Use the owned test runner");
        String user = System.getenv().getOrDefault("BB_TEST_DB_USER", "bb_test");
        String password = System.getenv().getOrDefault("BB_TEST_DB_PASSWORD", "bb_local_acceptance");
        String schema = "payment_upgrade_" + UUID.randomUUID().toString().replace("-", "");
        try (Connection connection = DriverManager.getConnection(url, user, password)) {
            try {
                Flyway.configure().dataSource(url, user, password).schemas(schema).defaultSchema(schema)
                        .target("9").load().migrate();
                connection.setSchema(schema);
                execute(connection, "INSERT INTO users(name,email,password_hash) VALUES ('A','a@test.invalid','hash'),('B','b@test.invalid','hash')");
                execute(connection, "INSERT INTO wallets(user_id,name,balance,currency) VALUES (1,'A',200000,'VND'),(2,'B',300000,'VND')");
                execute(connection, "INSERT INTO group_budgets(owner_id) VALUES (1)");
                execute(connection, "INSERT INTO group_budget_members(group_budget_id,user_id,role,joined_at) VALUES (1,1,'OWNER',CURRENT_TIMESTAMP),(1,2,'MEMBER',CURRENT_TIMESTAMP)");
                execute(connection, "INSERT INTO trips(name,created_by,start_date,end_date,group_budget_id) VALUES ('Upgrade',1,CURRENT_DATE,CURRENT_DATE,1)");
                execute(connection, "INSERT INTO transactions(user_id,category_id,amount,date,trip_id) SELECT 1,min(id),100000,CURRENT_TIMESTAMP,1 FROM categories WHERE user_id IS NULL");
                execute(connection, "INSERT INTO event_expense_splits(transaction_id,trip_id,user_id,share_amount,is_settled,settled_at) VALUES (1,1,2,50000,true,CURRENT_TIMESTAMP)");
                Flyway.configure().dataSource(url, user, password).schemas(schema).defaultSchema(schema).load().migrate();
                assertEquals(500000L, scalar(connection, "SELECT sum(balance) FROM wallets"));
                assertEquals(2, scalar(connection, "SELECT count(*) FROM users WHERE deleted_at IS NULL"));
                assertEquals(0, scalar(connection, "SELECT count(*) FROM member_payments"));
                assertEquals(1, scalar(connection, "SELECT count(*) FROM event_expense_splits WHERE is_settled AND legacy_settled AND settled_at IS NOT NULL"));
                String payment = "INSERT INTO member_payments(sender_user_id,recipient_user_id,from_wallet_id,to_wallet_id,amount,payment_type,request_key,request_fingerprint) VALUES (1,2,1,2,40000,'DIRECT_TRANSFER','request-1','fingerprint')";
                execute(connection, payment);
                assertThrows(SQLException.class, () -> execute(connection, payment));
                assertThrows(SQLException.class, () -> execute(connection,
                        "INSERT INTO notifications(user_id,notification_type,title,message) VALUES (1,'TRANSFER_SENT','test','test')"));
                String notification = "INSERT INTO notifications(user_id,notification_type,title,message,payment_id,financial_event_key) VALUES (1,'TRANSFER_SENT','test','test',1,'payment:1:sent')";
                execute(connection, notification);
                assertThrows(SQLException.class, () -> execute(connection, notification));
                assertEquals(1, scalar(connection, "SELECT count(*) FROM notifications"));
                assertEquals(500000L, scalar(connection, "SELECT sum(balance) FROM wallets"));
            } finally {
                connection.setSchema("public");
                // Name is generated above, never taken from caller/environment input.
                execute(connection, "DROP SCHEMA IF EXISTS " + schema + " CASCADE");
            }
        }
    }

    private static void execute(Connection connection, String sql) throws SQLException {
        try (Statement statement = connection.createStatement()) { statement.execute(sql); }
    }

    private static long scalar(Connection connection, String sql) throws SQLException {
        try (Statement statement = connection.createStatement(); ResultSet rows = statement.executeQuery(sql)) {
            assertTrue(rows.next());
            return rows.getLong(1);
        }
    }
}
