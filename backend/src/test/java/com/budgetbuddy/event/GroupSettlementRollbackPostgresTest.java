package com.budgetbuddy.event;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;

/** Late-DDL failure probe using a fresh isolated V17 schema. */
class GroupSettlementRollbackPostgresTest {
 @Test void failedViewCreationRollsBackColumnsConstraintsTriggersAndBackfill(){
  var fixtureSupport=new GroupSettlementMigrationPostgresTest();var f=fixtureSupport.fixture();var db=f.db();
  db.execute("CREATE VIEW group_debt_balances AS SELECT 1 AS collision");
  var columns=db.queryForList("SELECT table_name,column_name,data_type FROM information_schema.columns WHERE table_schema=? ORDER BY table_name,ordinal_position",f.schema());
  var constraints=db.queryForList("SELECT conname,pg_get_constraintdef(oid) FROM pg_constraint WHERE connamespace=?::regnamespace ORDER BY conname",f.schema());
  var triggers=db.queryForList("SELECT c.relname,t.tgname,t.tgenabled,pg_get_triggerdef(t.oid) FROM pg_trigger t JOIN pg_class c ON c.oid=t.tgrelid WHERE c.relnamespace=?::regnamespace ORDER BY c.relname,t.tgname",f.schema());
  var financial=new java.util.LinkedHashMap<String,Object>();for(String table:java.util.List.of("users","transactions","event_expense_splits","wallets","member_payments","debt_offset_proposals","debt_offset_allocations","notifications"))financial.put(table,fixtureSupport.rows(db,table,false));
  var splits=fixtureSupport.rows(db,"event_expense_splits",false);var wallets=fixtureSupport.rows(db,"wallets",false);
  var failure=assertThrows(org.flywaydb.core.api.FlywayException.class,()->fixtureSupport.migrate(f));
  assertTrue(failure.getMessage().contains("group_debt_balances"));
  assertEquals(columns,db.queryForList("SELECT table_name,column_name,data_type FROM information_schema.columns WHERE table_schema=? ORDER BY table_name,ordinal_position",f.schema()));
  assertEquals(constraints,db.queryForList("SELECT conname,pg_get_constraintdef(oid) FROM pg_constraint WHERE connamespace=?::regnamespace ORDER BY conname",f.schema()));
  assertEquals(triggers,db.queryForList("SELECT c.relname,t.tgname,t.tgenabled,pg_get_triggerdef(t.oid) FROM pg_trigger t JOIN pg_class c ON c.oid=t.tgrelid WHERE c.relnamespace=?::regnamespace ORDER BY c.relname,t.tgname",f.schema()));
  assertEquals(splits,fixtureSupport.rows(db,"event_expense_splits",false));assertEquals(wallets,fixtureSupport.rows(db,"wallets",false));
  assertEquals(0,db.queryForObject("SELECT count(*) FROM flyway_schema_history WHERE version='18'",Integer.class));
  for(var entry:financial.entrySet())assertEquals(entry.getValue(),fixtureSupport.rows(db,entry.getKey(),false));
  System.out.println("Independent late-DDL rollback verified: "+f.schema());
 }
}
