package com.budgetbuddy.event;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.Test;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DriverManagerDataSource;
import java.util.UUID;
import static org.junit.jupiter.api.Assertions.*;
class GroupScopeMigrationPostgresTest {
 @Test void m2BackfillsLiveAndDeletedWithoutFinancialChanges(){
 String url=System.getenv("BB_TEST_DB_URL");assertNotNull(url);String schema="gb_upgrade_"+UUID.randomUUID().toString().replace("-","");
 Flyway.configure().dataSource(url,"bb_test","bb_local_acceptance").schemas(schema).defaultSchema(schema).target("16").load().migrate();
 var db=new JdbcTemplate(new DriverManagerDataSource(url+"?currentSchema="+schema,"bb_test","bb_local_acceptance"));
 int user=db.queryForObject("INSERT INTO users(name,email,password_hash) VALUES ('Owner','owner@test.invalid','unused') RETURNING id",Integer.class);
 int linked=db.queryForObject("INSERT INTO group_budgets(owner_id,total_limit,name,tag) VALUES (?,100000,'Historical','OTHER') RETURNING id",Integer.class,user);
 int standalone=db.queryForObject("INSERT INTO group_budgets(owner_id,name,tag) VALUES (?,'Standalone','OTHER') RETURNING id",Integer.class,user);
 for(int group:new int[]{linked,standalone})db.update("INSERT INTO group_budget_members(group_budget_id,user_id,role,joined_at) VALUES (?,?,'OWNER',CURRENT_TIMESTAMP)",group,user);
 int event=db.queryForObject("INSERT INTO trips(name,created_by,start_date,end_date,group_budget_id) VALUES ('Historical',?,CURRENT_DATE,CURRENT_DATE,?) RETURNING id",Integer.class,user,linked);
 int wallet=db.queryForObject("INSERT INTO wallets(user_id,name,balance) VALUES (?,'Historical wallet',123456) RETURNING id",Integer.class,user);
 int category=db.queryForObject("SELECT id FROM categories LIMIT 1",Integer.class);
 int expense=db.queryForObject("INSERT INTO transactions(user_id,category_id,amount,date,trip_id,wallet_id,paid_by_user_id) VALUES (?,?,40000,CURRENT_TIMESTAMP,?,?,?) RETURNING id",Integer.class,user,category,event,wallet,user);
 db.update("INSERT INTO event_expense_splits(transaction_id,trip_id,user_id,share_amount) VALUES (?,?,?,40000)",expense,event,user);
 db.update("UPDATE transactions SET deleted_at=CURRENT_TIMESTAMP,deleted_by_user_id=user_id,deletion_reason='USER_REQUEST' WHERE id=?",expense);
 int personal=db.queryForObject("INSERT INTO transactions(user_id,category_id,amount,date) VALUES (?,?,100,CURRENT_TIMESTAMP) RETURNING id",Integer.class,user,category);
 int live=db.queryForObject("INSERT INTO transactions(user_id,category_id,amount,date,trip_id) VALUES (?,?,200,CURRENT_TIMESTAMP,?) RETURNING id",Integer.class,user,category,event);
 int debtor=db.queryForObject("INSERT INTO users(name,email,password_hash) VALUES ('Debtor','debtor@test.invalid','unused') RETURNING id",Integer.class);
 int secondGroup=db.queryForObject("INSERT INTO group_budgets(owner_id,name,tag) VALUES (?,'Second','OTHER') RETURNING id",Integer.class,user);
 int secondEvent=db.queryForObject("INSERT INTO trips(name,created_by,start_date,end_date,group_budget_id) VALUES ('Second',?,CURRENT_DATE,CURRENT_DATE,?) RETURNING id",Integer.class,user,secondGroup);
 db.update("INSERT INTO event_expense_splits(transaction_id,trip_id,user_id,share_amount,retired_at) VALUES (?,?,?,?,CURRENT_TIMESTAMP)",live,event,debtor,100);
 db.update("UPDATE transactions SET trip_id=? WHERE id=?",secondEvent,live);
 db.update("INSERT INTO event_expense_splits(transaction_id,trip_id,user_id,share_amount) VALUES (?,?,?,100)",live,secondEvent,debtor);
 var debtBefore=db.queryForList("SELECT * FROM event_debt_balances ORDER BY debt_id");assertEquals(1,debtBefore.size());
 var totalsBefore=db.queryForList("SELECT trip_id,sum(amount) FROM transactions WHERE deleted_at IS NULL GROUP BY trip_id ORDER BY trip_id NULLS FIRST");
 var financialBefore=db.queryForList("SELECT id,user_id,amount,date,wallet_id,trip_id,deleted_at FROM transactions ORDER BY id");var walletsBefore=db.queryForList("SELECT row_to_json(w)::text AS row FROM wallets w ORDER BY id");var splitsBefore=db.queryForList("SELECT row_to_json(s)::text AS row FROM event_expense_splits s ORDER BY id");
 db.update("UPDATE group_budgets SET archived_at=CURRENT_TIMESTAMP WHERE id=?",standalone);
 Flyway.configure().dataSource(url,"bb_test","bb_local_acceptance").schemas(schema).defaultSchema(schema).target("17").load().migrate();
 assertEquals(financialBefore,db.queryForList("SELECT id,user_id,amount,date,wallet_id,trip_id,deleted_at FROM transactions ORDER BY id"));assertEquals(walletsBefore,db.queryForList("SELECT row_to_json(w)::text AS row FROM wallets w ORDER BY id"));assertEquals(splitsBefore,db.queryForList("SELECT row_to_json(s)::text AS row FROM event_expense_splits s ORDER BY id"));
 assertEquals(linked,db.queryForObject("SELECT group_budget_id FROM transactions WHERE id=?",Integer.class,expense));
 assertEquals(secondGroup,db.queryForObject("SELECT group_budget_id FROM transactions WHERE id=?",Integer.class,live));assertNull(db.queryForObject("SELECT group_budget_id FROM transactions WHERE id=?",Integer.class,personal));
 System.out.println("M2 preservation snapshots: transactions="+financialBefore+" wallets="+walletsBefore+" splits="+splitsBefore+" debts="+debtBefore+" totals="+totalsBefore);
 assertEquals(debtBefore,db.queryForList("SELECT * FROM event_debt_balances ORDER BY debt_id"));assertEquals(totalsBefore,db.queryForList("SELECT trip_id,sum(amount) FROM transactions WHERE deleted_at IS NULL GROUP BY trip_id ORDER BY trip_id NULLS FIRST"));
 String insert="INSERT INTO transactions(user_id,category_id,amount,date,trip_id,group_budget_id) VALUES (?,?,1,CURRENT_TIMESTAMP,?,?)";
 db.update(insert,user,category,event,linked);
 assertThrows(org.springframework.dao.DataAccessException.class,()->db.update(insert,user,category,null,linked));
 assertThrows(org.springframework.dao.DataAccessException.class,()->db.update(insert,user,category,event,secondGroup));
 db.update(insert,user,category,null,null);
 assertThrows(org.springframework.dao.DataAccessException.class,()->db.update("UPDATE trips SET group_budget_id=? WHERE id=?",standalone,event));
 assertThrows(org.springframework.dao.DataAccessException.class,()->db.update("DELETE FROM group_budgets WHERE id=?",linked));
 assertEquals(123456L,db.queryForObject("SELECT balance FROM wallets WHERE id=?",Long.class,wallet));
 }

 @Test void corruptV16ScopeStopsV17WithoutPartialChanges(){
 String url=System.getenv("BB_TEST_DB_URL"),schema="gb_bad_"+UUID.randomUUID().toString().replace("-","");
 Flyway.configure().dataSource(url,"bb_test","bb_local_acceptance").schemas(schema).defaultSchema(schema).target("16").load().migrate();
 var db=new JdbcTemplate(new DriverManagerDataSource(url+"?currentSchema="+schema,"bb_test","bb_local_acceptance"));
 int user=db.queryForObject("INSERT INTO users(name,email,password_hash) VALUES ('Owner','bad@test.invalid','unused') RETURNING id",Integer.class);
 String fk=db.queryForObject("SELECT conname FROM pg_constraint WHERE conrelid='transactions'::regclass AND confrelid='trips'::regclass",String.class);
 db.execute("ALTER TABLE transactions DROP CONSTRAINT "+fk);
 db.update("INSERT INTO transactions(user_id,category_id,amount,date,trip_id) SELECT ?,id,100,CURRENT_TIMESTAMP,999999 FROM categories LIMIT 1",user);
 var before=db.queryForList("SELECT row_to_json(t)::text FROM transactions t ORDER BY id");
 var columns=db.queryForList("SELECT column_name,data_type FROM information_schema.columns WHERE table_schema=? ORDER BY table_name,ordinal_position",schema);
 var constraints=db.queryForList("SELECT conname,pg_get_constraintdef(oid) FROM pg_constraint WHERE connamespace=?::regnamespace ORDER BY conname",schema);
 var triggers=db.queryForList("SELECT tgname,pg_get_triggerdef(oid) FROM pg_trigger WHERE tgrelid='transactions'::regclass ORDER BY tgname");
 assertThrows(org.flywaydb.core.api.FlywayException.class,()->Flyway.configure().dataSource(url,"bb_test","bb_local_acceptance").schemas(schema).defaultSchema(schema).target("17").load().migrate());
 assertEquals(before,db.queryForList("SELECT row_to_json(t)::text FROM transactions t ORDER BY id"));
 assertEquals(columns,db.queryForList("SELECT column_name,data_type FROM information_schema.columns WHERE table_schema=? ORDER BY table_name,ordinal_position",schema));
 assertEquals(constraints,db.queryForList("SELECT conname,pg_get_constraintdef(oid) FROM pg_constraint WHERE connamespace=?::regnamespace ORDER BY conname",schema));assertEquals(triggers,db.queryForList("SELECT tgname,pg_get_triggerdef(oid) FROM pg_trigger WHERE tgrelid='transactions'::regclass ORDER BY tgname"));
 assertEquals(0,db.queryForObject("SELECT count(*) FROM flyway_schema_history WHERE version='17'",Integer.class));
 }
}
