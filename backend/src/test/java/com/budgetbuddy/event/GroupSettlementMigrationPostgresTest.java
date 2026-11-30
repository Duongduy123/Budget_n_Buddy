package com.budgetbuddy.event;
import com.budgetbuddy.payment.*;
import org.junit.jupiter.api.Test;
import org.flywaydb.core.Flyway;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.jdbc.datasource.DriverManagerDataSource;
import java.util.*;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import static org.junit.jupiter.api.Assertions.*;
class GroupSettlementMigrationPostgresTest {
 record Fixture(String url,String schema,JdbcTemplate db,int a,int b,int group,int event,int other,int walletA,int walletB,int expense,int split){}
 Fixture fixture(){
  String url=System.getenv("BB_TEST_DB_URL"),schema="m3_"+UUID.randomUUID().toString().replace("-","");
  Flyway.configure().dataSource(url,"bb_test","bb_local_acceptance").schemas(schema).defaultSchema(schema).target("17").load().migrate();
  var db=new JdbcTemplate(new DriverManagerDataSource(url+"?currentSchema="+schema,"bb_test","bb_local_acceptance"));
  int a=db.queryForObject("INSERT INTO users(name,email,password_hash) VALUES ('A','a@test.invalid','unused') RETURNING id",Integer.class),b=db.queryForObject("INSERT INTO users(name,email,password_hash) VALUES ('B','b@test.invalid','unused') RETURNING id",Integer.class);
  int g=db.queryForObject("INSERT INTO group_budgets(owner_id,name,tag) VALUES (?,'Historical','OTHER') RETURNING id",Integer.class,a);
  int e=db.queryForObject("INSERT INTO trips(name,created_by,start_date,end_date,group_budget_id) VALUES ('History',?,CURRENT_DATE,CURRENT_DATE,?) RETURNING id",Integer.class,a,g);
  int other=db.queryForObject("INSERT INTO group_budgets(owner_id,name,tag) VALUES (?,'Other','OTHER') RETURNING id",Integer.class,a);
  db.update("INSERT INTO group_budget_members(group_budget_id,user_id,role,joined_at) VALUES (?,?,'OWNER',CURRENT_TIMESTAMP),(?,?,'MEMBER',CURRENT_TIMESTAMP)",g,a,g,b);
  int wa=db.queryForObject("INSERT INTO wallets(user_id,name,balance,is_default) VALUES (?,'A',150000,true) RETURNING id",Integer.class,a),wb=db.queryForObject("INSERT INTO wallets(user_id,name,balance,is_default) VALUES (?,'B',150000,true) RETURNING id",Integer.class,b);
  int cat=db.queryForObject("SELECT id FROM categories LIMIT 1",Integer.class);
  int t=db.queryForObject("INSERT INTO transactions(user_id,category_id,amount,date,trip_id,group_budget_id,wallet_id) VALUES (?,?,100000,CURRENT_TIMESTAMP,?,?,?) RETURNING id",Integer.class,a,cat,e,g,wa);
  db.update("INSERT INTO event_expense_splits(transaction_id,trip_id,user_id,share_amount) VALUES (?,?,?,50000)",t,e,a);
  int split=db.queryForObject("INSERT INTO event_expense_splits(transaction_id,trip_id,user_id,share_amount) VALUES (?,?,?,50000) RETURNING id",Integer.class,t,e,b);
  return new Fixture(url,schema,db,a,b,g,e,other,wa,wb,t,split);
 }
 void migrate(Fixture f){Flyway.configure().dataSource(f.url,"bb_test","bb_local_acceptance").schemas(f.schema).defaultSchema(f.schema).target("18").load().migrate();}
 List<Map<String,Object>> rows(JdbcTemplate db,String table,boolean added){return db.queryForList("SELECT "+(added?"(to_jsonb(x)-'group_budget_id')::text":"to_jsonb(x)::text")+" AS row FROM "+table+" x ORDER BY row");}
 @Test void historicalReceiptConsentAndProvenanceSurviveM3AndReplay() throws Exception {
  var f=fixture();var db=f.db;
  // Faithful explicit V17 transition, checked against accepted GB-02 payment/offset services.
  var initial=db.queryForMap("SELECT * FROM event_debt_balances WHERE debt_id=?",f.split);
  long version=((Number)initial.get("settlement_version")).longValue();
  String route=db.queryForObject("SELECT receiving_route_version FROM users WHERE id=?",Long.class,f.a)+":"+
    db.queryForObject("SELECT receiving_route_version FROM event_expense_splits WHERE id=?",Long.class,f.split);
  String key="historical-payment";long amount=10000;
  assertEquals(50000,((Number)initial.get("remaining_amount")).longValue());
  assertEquals(0,((Number)initial.get("payment_count")).intValue());assertEquals(0,version);
  assertEquals(f.walletA,db.queryForObject("SELECT id FROM wallets WHERE user_id=? AND is_default AND archived_at IS NULL AND currency='VND'",Integer.class,f.a));
  assertEquals("1:0",route);assertTrue(amount<50000);
  var request=new MemberPaymentService.PaymentRequest(f.a,f.walletB,f.walletA,amount,key,version,route);
  String body=f.split+":"+f.a+":"+f.walletB+":"+f.walletA+":"+amount+":"+version+":"+route;
  String fingerprint=HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(body.getBytes(StandardCharsets.UTF_8)));
  var manager=new org.springframework.jdbc.datasource.DataSourceTransactionManager(db.getDataSource());
  var tx=new org.springframework.transaction.support.TransactionTemplate(manager);
  int receipt=tx.execute(st->{
   int id=db.queryForObject("INSERT INTO member_payments(sender_user_id,recipient_user_id,from_wallet_id,to_wallet_id,amount,payment_type,debt_split_id,installment_number,request_key,request_fingerprint) VALUES (?,?,?,?,?,'DEBT_PAYMENT',?,1,?,?) RETURNING id",Integer.class,f.b,f.a,f.walletB,f.walletA,amount,f.split,key,fingerprint);
   db.update("UPDATE wallets SET balance=balance-? WHERE id=?",amount,f.walletB);
   db.update("UPDATE wallets SET balance=balance+? WHERE id=?",amount,f.walletA);
   db.update("UPDATE event_expense_splits SET settlement_version=settlement_version+1,is_settled=false,settled_at=NULL WHERE id=?",f.split);
   db.update("INSERT INTO notifications(user_id,notification_type,title,message,payment_id,financial_event_key) VALUES (?,'PAYMENT_SENT','Payment sent',?,?,?)",f.b,"You sent 10000 VND. Receipt #"+id,id,"payment:"+id+":PAYMENT_SENT");
   db.update("INSERT INTO notifications(user_id,notification_type,title,message,payment_id,financial_event_key) VALUES (?,'PAYMENT_RECEIVED','Payment received',?,?,?)",f.a,"You received 10000 VND. Receipt #"+id,id,"payment:"+id+":PAYMENT_RECEIVED");return id;
  });
  assertEquals(160000,db.queryForObject("SELECT balance FROM wallets WHERE id=?",Long.class,f.walletA));
  assertEquals(140000,db.queryForObject("SELECT balance FROM wallets WHERE id=?",Long.class,f.walletB));
  assertEquals(1,db.queryForObject("SELECT payment_count FROM event_debt_balances WHERE debt_id=?",Integer.class,f.split));
  assertEquals(40000,db.queryForObject("SELECT remaining_amount FROM event_debt_balances WHERE debt_id=?",Long.class,f.split));
  int reverseTx=db.queryForObject("INSERT INTO transactions(user_id,category_id,amount,date,trip_id,group_budget_id) SELECT ?,category_id,20000,CURRENT_TIMESTAMP,trip_id,group_budget_id FROM transactions WHERE id=? RETURNING id",Integer.class,f.b,f.expense);
  db.update("INSERT INTO event_expense_splits(transaction_id,trip_id,user_id,share_amount) VALUES (?,?,?,10000)",reverseTx,f.event,f.b);
  db.update("UPDATE wallets SET balance=balance-20000 WHERE id=?",f.walletB);
  int reverseSplit=db.queryForObject("INSERT INTO event_expense_splits(transaction_id,trip_id,user_id,share_amount) VALUES (?,?,?,10000) RETURNING id",Integer.class,reverseTx,f.event,f.a);
  // min(40000 forward,10000 reverse), using the exact current obligation versions.
  var expected=new DebtOffsetService.Preview(10000,List.of(new DebtOffsetService.Allocation(f.split,10000,1),new DebtOffsetService.Allocation(reverseSplit,10000,0)));
  int proposal=proposal(db,f.event,f.b,f.a,"pending",expected);
  int applied=proposal(db,f.event,f.b,f.a,"applied",expected);
  var preOffsetWallets=rows(db,"wallets",false);
  tx.executeWithoutResult(st->{
   db.update("UPDATE debt_offset_proposals SET status='APPLIED',resolved_at=clock_timestamp() AT TIME ZONE 'UTC' WHERE id=?",applied);
   for(var allocation:expected.allocations()){
    long remaining=db.queryForObject("SELECT remaining_amount FROM event_debt_balances WHERE debt_id=?",Long.class,allocation.debtId());
    db.update("UPDATE event_expense_splits SET settlement_version=settlement_version+1,is_settled=?,settled_at=CASE WHEN ? THEN clock_timestamp() AT TIME ZONE 'UTC' ELSE NULL END WHERE id=?",remaining==0,remaining==0,allocation.debtId());
   }
   for(int party:List.of(f.a,f.b))db.update("INSERT INTO notifications(user_id,notification_type,title,message,offset_proposal_id,financial_event_key) VALUES (?,'OFFSET_APPLIED','Debt offset',?,?,?)",party,"Debt offset proposal #"+applied+": APPLIED",applied,"offset:"+applied+":OFFSET_APPLIED");
  });
  assertEquals(preOffsetWallets,rows(db,"wallets",false));
  assertEquals(2,db.queryForObject("SELECT settlement_version FROM event_expense_splits WHERE id=?",Long.class,f.split));
  assertEquals(1,db.queryForObject("SELECT settlement_version FROM event_expense_splits WHERE id=?",Long.class,reverseSplit));
  assertEquals(30000,db.queryForObject("SELECT remaining_amount FROM event_debt_balances WHERE debt_id=?",Long.class,f.split));
  assertEquals(0,db.queryForObject("SELECT remaining_amount FROM event_debt_balances WHERE debt_id=?",Long.class,reverseSplit));
  // Retired scope derives from its own old Event, not the moved parent.
  int hg=db.queryForObject("INSERT INTO group_budgets(owner_id,name,tag) VALUES (?,'Retired','OTHER') RETURNING id",Integer.class,f.a);
  int he=db.queryForObject("INSERT INTO trips(name,created_by,start_date,end_date,group_budget_id) VALUES ('Retired',?,CURRENT_DATE,CURRENT_DATE,?) RETURNING id",Integer.class,f.a,hg);
  db.update("INSERT INTO group_budget_members(group_budget_id,user_id,role,joined_at) VALUES (?,?,'OWNER',CURRENT_TIMESTAMP),(?,?,'MEMBER',CURRENT_TIMESTAMP),(?,?,'OWNER',CURRENT_TIMESTAMP)",hg,f.a,hg,f.b,f.other,f.a);
  int moved=db.queryForObject("INSERT INTO transactions(user_id,category_id,amount,date,trip_id,group_budget_id) SELECT user_id,category_id,200,CURRENT_TIMESTAMP,?,? FROM transactions WHERE id=? RETURNING id",Integer.class,he,hg,f.expense);
  db.update("INSERT INTO event_expense_splits(transaction_id,trip_id,user_id,share_amount) VALUES (?,?,?,100)",moved,he,f.a);
  int retired=db.queryForObject("INSERT INTO event_expense_splits(transaction_id,trip_id,user_id,share_amount) VALUES (?,?,?,100) RETURNING id",Integer.class,moved,he,f.b);
  int reverseHistory=db.queryForObject("INSERT INTO transactions(user_id,category_id,amount,date,trip_id,group_budget_id) SELECT ?,category_id,200,CURRENT_TIMESTAMP,?,? FROM transactions WHERE id=? RETURNING id",Integer.class,f.b,he,hg,f.expense);
  db.update("INSERT INTO event_expense_splits(transaction_id,trip_id,user_id,share_amount) VALUES (?,?,?,100)",reverseHistory,he,f.b);
  int reverseHistorySplit=db.queryForObject("INSERT INTO event_expense_splits(transaction_id,trip_id,user_id,share_amount) VALUES (?,?,?,100) RETURNING id",Integer.class,reverseHistory,he,f.a);
  proposal(db,he,f.b,f.a,"retired-plan",new DebtOffsetService.Preview(100,List.of(new DebtOffsetService.Allocation(retired,100,0),new DebtOffsetService.Allocation(reverseHistorySplit,100,0))));
  tx.executeWithoutResult(st->{db.update("UPDATE event_expense_splits SET retired_at=CURRENT_TIMESTAMP WHERE transaction_id=?",moved);db.update("UPDATE transactions SET trip_id=NULL,group_budget_id=? WHERE id=?",f.other,moved);});
  int legacy=db.queryForObject("INSERT INTO transactions(user_id,category_id,amount,date,trip_id,group_budget_id) SELECT user_id,category_id,100,CURRENT_TIMESTAMP,trip_id,group_budget_id FROM transactions WHERE id=? RETURNING id",Integer.class,f.expense);
  db.update("INSERT INTO event_expense_splits(transaction_id,trip_id,user_id,share_amount,legacy_settled,is_settled,settled_at) VALUES (?,?,?,100,true,true,CURRENT_TIMESTAMP)",legacy,f.event,f.b);
  var beforeSplits=rows(db,"event_expense_splits",false);var beforeProposals=rows(db,"debt_offset_proposals",false);var beforePayments=rows(db,"member_payments",false);var wallets=rows(db,"wallets",false);var allocations=rows(db,"debt_offset_allocations",false);var debt=db.queryForList("SELECT * FROM event_debt_balances ORDER BY debt_id");var notifications=rows(db,"notifications",false);var userRows=rows(db,"users",false);var transactions=rows(db,"transactions",false);
  migrate(f);
  assertEquals(beforeSplits,rows(db,"event_expense_splits",true));assertEquals(beforeProposals,rows(db,"debt_offset_proposals",true));assertEquals(beforePayments,rows(db,"member_payments",false));assertEquals(wallets,rows(db,"wallets",false));assertEquals(allocations,rows(db,"debt_offset_allocations",false));assertEquals(debt,db.queryForList("SELECT * FROM event_debt_balances ORDER BY debt_id"));
  assertEquals(hg,db.queryForObject("SELECT DISTINCT group_budget_id FROM event_expense_splits WHERE transaction_id=?",Integer.class,moved));
  assertEquals(notifications,rows(db,"notifications",false));assertEquals(userRows,rows(db,"users",false));assertEquals(transactions,rows(db,"transactions",false));
  assertTrue(db.queryForList("SELECT tgenabled::text FROM pg_trigger WHERE tgrelid IN ('event_expense_splits'::regclass,'debt_offset_proposals'::regclass)",String.class).stream().allMatch("O"::equals));
  var debts=new DebtQueryService(db);var payments=new MemberPaymentService(db,new FinancialMutationGuard(new NamedParameterJdbcTemplate(db)),debts);
  assertEquals(receipt,payments.pay(f.b,f.split,request).id());assertEquals(beforePayments,rows(db,"member_payments",false));assertEquals(wallets,rows(db,"wallets",false));assertEquals(beforeSplits,rows(db,"event_expense_splits",true));
  var offsets=new DebtOffsetService(db,new FinancialMutationGuard(new NamedParameterJdbcTemplate(db)),debts);

  var replayed=new org.springframework.transaction.support.TransactionTemplate(manager).execute(st->offsets.proposeGroup(f.group,f.b,f.a,"pending",expected));assertEquals(proposal,replayed.id());
  assertThrows(IllegalStateException.class,()->tx.execute(st->offsets.proposeGroup(f.group,f.b,f.a,"pending",new DebtOffsetService.Preview(expected.amount()+1,expected.allocations()))));
  assertEquals(beforeProposals,rows(db,"debt_offset_proposals",true));assertEquals(allocations,rows(db,"debt_offset_allocations",false));
  assertEquals(notifications,rows(db,"notifications",false));
  var changed=new MemberPaymentService.PaymentRequest(f.a,f.walletB,f.walletA,amount+1,key,version,route);
  assertThrows(IllegalStateException.class,()->payments.pay(f.b,f.split,changed));
  assertEquals(wallets,rows(db,"wallets",false));assertEquals(beforePayments,rows(db,"member_payments",false));assertEquals(beforeSplits,rows(db,"event_expense_splits",true));assertEquals(notifications,rows(db,"notifications",false));
  System.out.println("M3 preserved historical debt/receipt/key/fingerprint/split/proposal rows; replay receipt="+receipt+" schema="+f.schema);
 }
 int proposal(JdbcTemplate db,int event,int actor,int counterparty,String key,DebtOffsetService.Preview plan){
  var outgoing=db.queryForList("SELECT * FROM event_debt_balances WHERE trip_id=? AND debtor_user_id=? AND creditor_user_id=? AND remaining_amount>0 ORDER BY created_at,debt_id",event,actor,counterparty);
  var incoming=db.queryForList("SELECT * FROM event_debt_balances WHERE trip_id=? AND debtor_user_id=? AND creditor_user_id=? AND remaining_amount>0 ORDER BY created_at,debt_id",event,counterparty,actor);
  long max=Math.min(outgoing.stream().mapToLong(r->((Number)r.get("remaining_amount")).longValue()).sum(),incoming.stream().mapToLong(r->((Number)r.get("remaining_amount")).longValue()).sum());
  assertEquals(max,plan.amount());var actual=new ArrayList<DebtOffsetService.Allocation>();
  for(var direction:List.of(outgoing,incoming)){long left=max;for(var row:direction){if(left==0)break;long part=Math.min(left,((Number)row.get("remaining_amount")).longValue());actual.add(new DebtOffsetService.Allocation(((Number)row.get("debt_id")).intValue(),part,((Number)row.get("settlement_version")).longValue()));left-=part;}assertEquals(0,left);}
  actual.sort(Comparator.comparingInt(DebtOffsetService.Allocation::debtId));assertEquals(plan.allocations(),actual);
  int id=db.queryForObject("INSERT INTO debt_offset_proposals(trip_id,proposer_user_id,counterparty_user_id,amount,request_key) VALUES (?,?,?,?,?) RETURNING id",Integer.class,event,actor,counterparty,plan.amount(),key);
  for(var a:plan.allocations())db.update("INSERT INTO debt_offset_allocations(proposal_id,debt_split_id,amount,expected_version) VALUES (?,?,?,?)",id,a.debtId(),a.amount(),a.expectedVersion());
  db.update("INSERT INTO notifications(user_id,notification_type,title,message,offset_proposal_id,financial_event_key) VALUES (?,'OFFSET_PROPOSED','Debt offset',?,?,?)",counterparty,"A member proposed a bilateral debt offset of "+plan.amount()+" VND. Review proposal #"+id,id,"offset:"+id+":OFFSET_PROPOSED");return id;
 }
 @Test void inconsistentActiveScopeFailsWithoutPartialSchemaChanges(){
  var f=fixture();var db=f.db;db.update("UPDATE transactions SET group_budget_id=?,trip_id=NULL WHERE id=?",f.other,f.expense);
  var columns=db.queryForList("SELECT table_name,column_name,data_type FROM information_schema.columns WHERE table_schema=? ORDER BY table_name,ordinal_position",f.schema);
  var constraints=db.queryForList("SELECT conname,pg_get_constraintdef(oid) FROM pg_constraint WHERE connamespace=?::regnamespace ORDER BY conname",f.schema);
  var transactions=rows(db,"transactions",false);var wallets=rows(db,"wallets",false);
  var before=rows(db,"event_expense_splits",false);assertThrows(org.flywaydb.core.api.FlywayException.class,()->migrate(f));assertEquals(before,rows(db,"event_expense_splits",false));assertEquals(transactions,rows(db,"transactions",false));assertEquals(wallets,rows(db,"wallets",false));
  assertEquals(columns,db.queryForList("SELECT table_name,column_name,data_type FROM information_schema.columns WHERE table_schema=? ORDER BY table_name,ordinal_position",f.schema));assertEquals(constraints,db.queryForList("SELECT conname,pg_get_constraintdef(oid) FROM pg_constraint WHERE connamespace=?::regnamespace ORDER BY conname",f.schema));
  assertEquals(0,db.queryForObject("SELECT count(*) FROM information_schema.columns WHERE table_schema=? AND table_name='event_expense_splits' AND column_name='group_budget_id'",Integer.class,f.schema));assertEquals(0,db.queryForObject("SELECT count(*) FROM flyway_schema_history WHERE version='18'",Integer.class));
 }
}
