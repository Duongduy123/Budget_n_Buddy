package com.budgetbuddy.event;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.Test;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DriverManagerDataSource;
import java.util.UUID;
import static org.junit.jupiter.api.Assertions.*;
class GroupMetadataMigrationPostgresTest {
 @Test void upgradePreservesIdentityAndBackfillsArchivedAndStandalone(){
 String url=System.getenv("BB_TEST_DB_URL");assertNotNull(url);String schema="gb_upgrade_"+UUID.randomUUID().toString().replace("-","");
 Flyway.configure().dataSource(url,"bb_test","bb_local_acceptance").schemas(schema).defaultSchema(schema).target("15").load().migrate();
 var db=new JdbcTemplate(new DriverManagerDataSource(url+"?currentSchema="+schema,"bb_test","bb_local_acceptance"));
 int user=db.queryForObject("INSERT INTO users(name,email,password_hash) VALUES ('Owner','owner@test.invalid','unused') RETURNING id",Integer.class);
 int linked=db.queryForObject("INSERT INTO group_budgets(owner_id,total_limit) VALUES (?,100000) RETURNING id",Integer.class,user);
 int standalone=db.queryForObject("INSERT INTO group_budgets(owner_id) VALUES (?) RETURNING id",Integer.class,user);
 for(int group:new int[]{linked,standalone})db.update("INSERT INTO group_budget_members(group_budget_id,user_id,role,joined_at) VALUES (?,?,'OWNER',CURRENT_TIMESTAMP)",group,user);
 int event=db.queryForObject("INSERT INTO trips(name,created_by,start_date,end_date,group_budget_id) VALUES ('Historical',?,CURRENT_DATE,CURRENT_DATE,?) RETURNING id",Integer.class,user,linked);
 int wallet=db.queryForObject("INSERT INTO wallets(user_id,name,balance) VALUES (?,'Historical wallet',123456) RETURNING id",Integer.class,user);
 int category=db.queryForObject("SELECT id FROM categories LIMIT 1",Integer.class);
 int expense=db.queryForObject("INSERT INTO transactions(user_id,category_id,amount,date,trip_id,wallet_id,paid_by_user_id) VALUES (?,?,40000,CURRENT_TIMESTAMP,?,?,?) RETURNING id",Integer.class,user,category,event,wallet,user);
 db.update("INSERT INTO event_expense_splits(transaction_id,trip_id,user_id,share_amount) VALUES (?,?,?,40000)",expense,event,user);
 var financialBefore=db.queryForList("SELECT row_to_json(t)::text AS row FROM transactions t ORDER BY id");var walletsBefore=db.queryForList("SELECT row_to_json(w)::text AS row FROM wallets w ORDER BY id");var splitsBefore=db.queryForList("SELECT row_to_json(s)::text AS row FROM event_expense_splits s ORDER BY id");
 db.update("UPDATE group_budgets SET archived_at=CURRENT_TIMESTAMP WHERE id=?",standalone);
 Flyway.configure().dataSource(url,"bb_test","bb_local_acceptance").schemas(schema).defaultSchema(schema).target("16").load().migrate();
 assertEquals(financialBefore,db.queryForList("SELECT row_to_json(t)::text AS row FROM transactions t ORDER BY id"));assertEquals(walletsBefore,db.queryForList("SELECT row_to_json(w)::text AS row FROM wallets w ORDER BY id"));assertEquals(splitsBefore,db.queryForList("SELECT row_to_json(s)::text AS row FROM event_expense_splits s ORDER BY id"));
 for(String invalid:java.util.List.of("name=NULL","name=''","name='"+"x".repeat(256)+"'","tag='UNKNOWN'"))assertThrows(org.springframework.dao.DataAccessException.class,()->db.update("UPDATE group_budgets SET "+invalid+" WHERE id=?",linked));
 db.update("UPDATE trips SET archived_at=CURRENT_TIMESTAMP WHERE id=?",event);
 assertThrows(org.springframework.dao.DataAccessException.class,()->db.update("INSERT INTO trips(name,created_by,start_date,end_date,group_budget_id) VALUES ('Duplicate',?,CURRENT_DATE,CURRENT_DATE,?)",user,linked));
 assertEquals("Historical",db.queryForObject("SELECT name FROM group_budgets WHERE id=?",String.class,linked));assertEquals("Group #"+standalone,db.queryForObject("SELECT name FROM group_budgets WHERE id=?",String.class,standalone));assertEquals(2,db.queryForObject("SELECT count(*) FROM group_budgets WHERE tag='OTHER'",Integer.class));assertEquals(100000L,db.queryForObject("SELECT total_limit FROM group_budgets WHERE id=?",Long.class,linked));assertEquals(linked,db.queryForObject("SELECT group_budget_id FROM trips WHERE id=?",Integer.class,event));
 }

 @Test void inconsistentOwnershipFailsWithoutPartialSchemaOrRepair(){
 for(boolean closed:java.util.List.of(false,true)){
 String url=System.getenv("BB_TEST_DB_URL"),schema="gb_negative_"+UUID.randomUUID().toString().replace("-","");
 Flyway.configure().dataSource(url,"bb_test","bb_local_acceptance").schemas(schema).defaultSchema(schema).target("15").load().migrate();
 var db=new JdbcTemplate(new DriverManagerDataSource(url+"?currentSchema="+schema,"bb_test","bb_local_acceptance"));
 int owner=db.queryForObject("INSERT INTO users(name,email,password_hash) VALUES ('Negative','negative@test.invalid','unused') RETURNING id",Integer.class);
 int group=db.queryForObject("INSERT INTO group_budgets(owner_id,total_limit) VALUES (?,54321) RETURNING id",Integer.class,owner);
 if(closed){db.update("INSERT INTO group_budget_members(group_budget_id,user_id,role,joined_at) VALUES (?,?,'OWNER',CURRENT_TIMESTAMP)",group,owner);db.update("UPDATE users SET deleted_at=CURRENT_TIMESTAMP WHERE id=?",owner);}
 var before=db.queryForList("SELECT row_to_json(g)::text AS row FROM group_budgets g");
 assertThrows(org.flywaydb.core.api.FlywayException.class,()->Flyway.configure().dataSource(url,"bb_test","bb_local_acceptance").schemas(schema).defaultSchema(schema).target("16").load().migrate());
 assertEquals(before,db.queryForList("SELECT row_to_json(g)::text AS row FROM group_budgets g"));assertEquals(0,db.queryForObject("SELECT count(*) FROM information_schema.columns WHERE table_schema=? AND table_name='group_budgets' AND column_name IN ('name','tag')",Integer.class,schema));
 }
 }
}
