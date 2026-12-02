package com.budgetbuddy.auth.avatar;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.Test;
import java.sql.*;
import java.util.*;
import static org.junit.jupiter.api.Assertions.*;
class AvatarMigrationPostgresTest {
 @Test void populatedV19UpgradePreservesRowsRelationshipsSequencesAndLegacyAvatar() throws Exception {
  String url=Objects.requireNonNull(System.getenv("BB_TEST_DB_URL"));
  assertTrue(url.endsWith("/bb_test"),"only assigned disposable runner DB");
  var old=Flyway.configure().dataSource(url,"bb_test","bb_local_acceptance").target("19").load();old.migrate();
  try(Connection c=DriverManager.getConnection(url,"bb_test","bb_local_acceptance")){
   c.setAutoCommit(false);
   int a=id(c,"INSERT INTO users(name,email,password_hash,avatar_url) VALUES('Upgrade A','a@upgrade.test','fictional','https://legacy.test/avatar.png') RETURNING id");
   int b=id(c,"INSERT INTO users(name,email,password_hash) VALUES('Upgrade B','b@upgrade.test','fictional') RETURNING id");
   int wallet=id(c,"INSERT INTO wallets(user_id,name,balance,is_default) VALUES("+a+",'Cash',1950000,true) RETURNING id");
   int group=id(c,"INSERT INTO group_budgets(owner_id,name,tag) VALUES("+a+",'Upgrade Event','TRAVEL') RETURNING id");
   exec(c,"INSERT INTO group_budget_members(group_budget_id,user_id,role,joined_at) VALUES("+group+","+a+",'OWNER','2026-01-01'),("+group+","+b+",'MEMBER','2026-01-01')");
   int trip=id(c,"INSERT INTO trips(name,created_by,start_date,end_date,group_budget_id) VALUES('Upgrade Event',"+a+",'2026-12-01','2026-12-02',"+group+") RETURNING id");
   int category=id(c,"SELECT id FROM categories WHERE user_id IS NULL LIMIT 1");
   int transaction=id(c,"INSERT INTO transactions(user_id,paid_by_user_id,category_id,amount,date,wallet_id,trip_id,group_budget_id) VALUES("+a+","+a+","+category+",50000,'2026-12-01',"+wallet+","+trip+","+group+") RETURNING id");
   exec(c,"INSERT INTO event_expense_splits(transaction_id,trip_id,group_budget_id,user_id,share_amount) VALUES("+transaction+","+trip+","+group+","+a+",25000),("+transaction+","+trip+","+group+","+b+",25000)");c.commit();c.setAutoCommit(true);
   var before=snapshot(c);var sequences=rows(c,"SELECT schemaname,sequencename,last_value FROM pg_sequences WHERE schemaname='public' ORDER BY sequencename");
   var current=Flyway.configure().dataSource(url,"bb_test","bb_local_acceptance").load();var result=current.migrate();assertEquals(1,result.migrationsExecuted);assertEquals("20",result.targetSchemaVersion);current.validate();
   assertEquals(before,snapshot(c));assertEquals(sequences,rows(c,"SELECT schemaname,sequencename,last_value FROM pg_sequences WHERE schemaname='public' ORDER BY sequencename"));
   assertEquals(0,id(c,"SELECT count(*) FROM users WHERE avatar_public_id IS NOT NULL"));
   exec(c,"UPDATE users SET avatar_public_id='budgetbuddy/avatars/user-"+a+"-valid' WHERE id="+a);
   SQLException bad=assertThrows(SQLException.class,()->exec(c,"UPDATE users SET avatar_public_id='foreign/asset' WHERE id="+b));assertEquals("23514",bad.getSQLState());
   SQLException duplicate=assertThrows(SQLException.class,()->exec(c,"UPDATE users SET avatar_public_id='budgetbuddy/avatars/user-"+a+"-valid' WHERE id="+b));assertEquals("23505",duplicate.getSQLState());
   exec(c,"UPDATE users SET avatar_public_id=NULL WHERE id="+a);assertEquals(0,current.migrate().migrationsExecuted);
  }
 }
 int id(Connection c,String sql)throws Exception{try(var s=c.createStatement();var r=s.executeQuery(sql)){assertTrue(r.next());return r.getInt(1);}}
 void exec(Connection c,String sql)throws SQLException{try(var s=c.createStatement()){s.execute(sql);}}
 List<String> rows(Connection c,String sql)throws SQLException{var out=new ArrayList<String>();try(var s=c.createStatement();var r=s.executeQuery(sql)){while(r.next()){StringBuilder row=new StringBuilder();for(int i=1;i<=r.getMetaData().getColumnCount();i++)row.append(r.getString(i)).append('|');out.add(row.toString());}}return out;}
 Map<String,List<String>> snapshot(Connection c)throws SQLException{var result=new LinkedHashMap<String,List<String>>();for(String table:List.of("users","wallets","group_budgets","trips","transactions","group_budget_members","event_expense_splits")){result.put(table,rows(c,"SELECT (to_jsonb(t)-'avatar_public_id')::text FROM "+table+" t ORDER BY (to_jsonb(t)-'avatar_public_id')::text"));}return result;}
}
