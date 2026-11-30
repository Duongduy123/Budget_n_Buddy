package com.budgetbuddy.event;
import com.budgetbuddy.auth.*;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.mock.web.MockHttpSession;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.jdbc.core.JdbcTemplate;
import java.util.*;
import java.time.*;
import java.util.concurrent.*;
import com.budgetbuddy.transaction.*;
import com.budgetbuddy.payment.*;
import org.springframework.boot.test.mock.mockito.SpyBean;
import static org.mockito.Mockito.*;
import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;
@SpringBootTest(properties={"spring.datasource.url=${BB_TEST_DB_URL}","spring.datasource.username=bb_test","spring.datasource.password=bb_local_acceptance","budgetbuddy.alert-worker.scheduler-enabled=false","budgetbuddy.push.worker-enabled=false","budgetbuddy.push.transport-mode=simulated","budgetbuddy.ai.mode=simulated","budgetbuddy.groups.standalone-financial-enabled=true"})
@AutoConfigureMockMvc
@ActiveProfiles("postgres")
class GroupSettlementPostgresTest {
 @Autowired MockMvc http; @Autowired UserRepository users; @Autowired AuthService auth; @Autowired GroupBudgetService groups;
 @Autowired TransactionService expenses; @Autowired MemberPaymentService payments; @Autowired DebtQueryService debts; @Autowired DebtOffsetService offsets; @Autowired JdbcTemplate db; @Autowired GroupFinancialReadService reads;
 @Autowired org.springframework.transaction.PlatformTransactionManager tm;
 int user(){return users.saveAndFlush(new UserEntity("Group",UUID.randomUUID()+"@test.invalid","unused")).getId();}
 int wallet(int u){return db.queryForObject("INSERT INTO wallets(user_id,name,balance,is_default) VALUES (?,'Cash',200000,true) RETURNING id",Integer.class,u);}
 int group(int a,int b){int g=(Integer)groups.create(a,"Standalone","FRIENDS",null).get("id");groups.add(g,a,b,null);return g;}
 TransactionEntity expense(int a,int g,int w){var t=new TransactionEntity(a,db.queryForObject("SELECT id FROM categories WHERE user_id IS NULL LIMIT 1",Integer.class),100000L,LocalDateTime.now());t.setGroupBudgetId(g);t.setWalletId(w);t.setSplitMode("EQUAL");return expenses.createTransaction(t);}
 String token(int a){String t=UUID.randomUUID().toString();auth.registerToken(t,a);return "Bearer "+t;}
 MemberPaymentService.PaymentRequest request(int debtor,int creditor,int wallet,int debt,long amount,String key){var d=debts.get(debt);var dest=payments.debtDestination(debt,debtor);return new MemberPaymentService.PaymentRequest(creditor,wallet,dest.walletId(),amount,key,d.version(),dest.routingVersion());}
 String state(){var b=new StringBuilder();for(String table:List.of("wallets","transactions","event_expense_splits","member_payments","notifications","debt_offset_proposals","debt_offset_allocations"))b.append(db.queryForList("SELECT row_to_json(x)::text FROM "+table+" x ORDER BY row_to_json(x)::text"));return b.toString();}
 @Test void standaloneAllocationPaymentsHistoricalAccessAndArchive() throws Exception {
  int a=user(),b=user(),wa=wallet(a),wb=wallet(b),g=group(a,b);var t=expense(a,g,wa);assertNull(t.getTripId());var d=debts.listForGroupMember(g,b).get(0);assertEquals(g,d.groupBudgetId());assertNull(d.eventId());assertEquals(50000,d.remainingAmount());assertNull(reads.summary(g,a).get("remainingBudget"));assertEquals(100000L,reads.summary(g,a).get("totalSpent"));
  String route="/api/group-budgets/"+g,authA=token(a);
  http.perform(get(route+"/summary").header("Authorization",authA)).andExpect(status().isOk()).andExpect(jsonPath("$.totalSpent").value(100000)).andExpect(jsonPath("$.remainingBudget").isEmpty());
  http.perform(get(route+"/members/summary").header("Authorization",authA)).andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(2));
  http.perform(get(route+"/debts").header("Authorization",authA)).andExpect(status().isOk()).andExpect(jsonPath("$[0].groupBudgetId").value(g)).andExpect(jsonPath("$[0].eventId").isEmpty());
  http.perform(get(route+"/transactions/"+t.getId()+"/splits").header("Authorization",authA)).andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(2));
  http.perform(get(route+"/summary").header("Authorization",token(user()))).andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("GROUP_ACCESS_DENIED"));
  var edit=new TransactionEntity();edit.setSplitMode("MANUAL");edit.setSplitAmounts(Map.of(a,50000L,b,50000L));expenses.updateTransaction(t.getId(),edit,a);assertTrue(debts.find(d.id()).isEmpty());d=debts.listForGroup(g).get(0);final int debt=d.id();
  assertThrows(Exception.class,()->groups.archive(g,a));assertThrows(IllegalStateException.class,()->auth.deleteUser(b));
  var first=request(b,a,wb,debt,20000,"part1");var receipt=payments.pay(b,debt,first);var forbiddenEdit=new TransactionEntity();forbiddenEdit.setNote("paid");assertThrows(IllegalStateException.class,()->expenses.updateTransaction(t.getId(),forbiddenEdit,a));assertThrows(IllegalStateException.class,()->expenses.deleteTransaction(t.getId(),a));String before=state();assertEquals(receipt,payments.pay(b,debt,first));assertEquals(before,state());
  payments.pay(b,debt,request(b,a,wb,debt,10000,"part2"));assertThrows(IllegalStateException.class,()->payments.pay(b,debt,request(b,a,wb,debt,10000,"badthird")));
  String authz=token(b);before=state();http.perform(post("/api/debts/"+debt+"/payments").header("Authorization",authz).contentType("application/json").content("{\"amount\":40000.9,\"idempotencyKey\":\"fraction\"}")).andExpect(status().isBadRequest());assertEquals(before,state());
  payments.pay(b,debt,request(b,a,wb,debt,20000,"part3"));assertEquals(0,debts.get(debt).remainingAmount());assertEquals(3,debts.get(debt).paymentCount());assertEquals(150000L,db.queryForObject("SELECT balance FROM wallets WHERE id=?",Long.class,wa));assertEquals(150000L,db.queryForObject("SELECT balance FROM wallets WHERE id=?",Long.class,wb));
  groups.remove(g,b,b,true);assertEquals(1,debts.listForGroupMember(g,b).size());assertEquals(3,payments.history(debt,b).size());assertThrows(SecurityException.class,()->reads.summary(g,b));groups.archive(g,a);assertEquals(receipt,payments.pay(b,debt,first));assertThrows(Exception.class,()->expense(a,g,wa));
 }
 @Test void reciprocalNetZeroBlocksArchiveAndExactOffsetConsentSurvivesHistory(){
  int a=user(),b=user(),wa=wallet(a),wb=wallet(b),g=group(a,b);var forward=expense(a,g,wa);expense(b,g,wb);assertThrows(Exception.class,()->groups.archive(g,a));String before=state();var preview=offsets.previewGroup(g,a,b);var changed=new DebtOffsetService.Preview(preview.amount(),List.of());assertThrows(IllegalStateException.class,()->offsets.proposeGroup(g,a,b,"bad",changed));assertEquals(before,state());
  var p=offsets.proposeGroup(g,a,b,"offset",preview);assertNull(p.eventId());assertEquals(g,p.groupBudgetId());long balance=db.queryForObject("SELECT sum(balance) FROM wallets WHERE id IN (?,?)",Long.class,wa,wb);assertEquals("APPLIED",offsets.resolve(p.id(),b,"accept").status());assertEquals(balance,db.queryForObject("SELECT sum(balance) FROM wallets WHERE id IN (?,?)",Long.class,wa,wb));var edit=new TransactionEntity();edit.setNote("offset-paid");assertThrows(IllegalStateException.class,()->expenses.updateTransaction(forward.getId(),edit,a));assertEquals(0L,reads.summary(g,a).get("totalOutstandingDebt"));groups.archive(g,a);assertEquals("APPLIED",offsets.get(p.id(),a).status());
 }
 @Test void deferredParentScopeConstraintRollsBackAndRetiredProvenanceCannotChange(){
  int a=user(),b=user(),w=wallet(a),g=group(a,b),other=group(a,b);var t=expense(a,g,w);String before=state();
  assertThrows(Exception.class,()->new org.springframework.transaction.support.TransactionTemplate(tm).execute(st->{db.update("UPDATE transactions SET group_budget_id=? WHERE id=?",other,t.getId());return null;}));assertEquals(before,state());
  var move=new TransactionEntity();move.setGroupBudgetId(other);expenses.updateTransaction(t.getId(),move,a);assertEquals(other,expenses.getTransactionById(t.getId()).orElseThrow().getGroupBudgetId());assertEquals(2,db.queryForObject("SELECT count(*) FROM event_expense_splits WHERE transaction_id=? AND group_budget_id=? AND retired_at IS NOT NULL",Integer.class,t.getId(),g));assertThrows(Exception.class,()->db.update("UPDATE event_expense_splits SET group_budget_id=? WHERE transaction_id=? AND retired_at IS NOT NULL",other,t.getId()));
 }

 @Test void archivedGroupStalesPendingConsentAndPreservesReplay(){
  int a=user(),b=user(),wa=wallet(a),wb=wallet(b),g=group(a,b);expense(a,g,wa);expense(b,g,wb);var preview=offsets.previewGroup(g,a,b);var p=offsets.proposeGroup(g,a,b,"archive-plan",preview);
  for(var d:debts.listForGroup(g)){int from=d.debtorUserId()==a?wa:wb;payments.pay(d.debtorUserId(),d.id(),request(d.debtorUserId(),d.creditorUserId(),from,d.id(),d.remainingAmount(),"settle-"+d.id()));}
  long wallets=db.queryForObject("SELECT sum(balance) FROM wallets WHERE id IN (?,?)",Long.class,wa,wb);groups.archive(g,a);assertEquals("STALE",offsets.get(p.id(),a).status());assertEquals(3,db.queryForObject("SELECT count(*) FROM notifications WHERE offset_proposal_id=?",Integer.class,p.id()));String before=state();groups.archive(g,a);assertEquals(before,state());assertEquals(wallets,db.queryForObject("SELECT sum(balance) FROM wallets WHERE id IN (?,?)",Long.class,wa,wb));assertEquals(p.id(),offsets.proposeGroup(g,a,b,"archive-plan",preview).id());
 }
 @Test void standaloneArchiveAndExpenseSerializeWithDatabaseWaitEvidence() throws Exception {
  for(boolean archiveFirst:List.of(true,false)){
   int a=user(),b=user(),w=wallet(a),g=group(a,b);String app="gb03_"+UUID.randomUUID().toString().replace("-","");var pool=Executors.newSingleThreadExecutor();var pending=new java.util.concurrent.atomic.AtomicReference<Future<Exception>>();
   try{
    new org.springframework.transaction.support.TransactionTemplate(tm).execute(st->{
     db.queryForList("SELECT id FROM users WHERE id IN (?,?) ORDER BY id FOR UPDATE",a,b);
     pending.set(pool.submit(()->{try{return new org.springframework.transaction.support.TransactionTemplate(tm).execute(tx->{db.execute("SET LOCAL application_name='"+app+"'");if(archiveFirst)expense(a,g,w);else groups.archive(g,a);return null;});}catch(Exception e){return e;}}));
     long end=System.nanoTime()+TimeUnit.SECONDS.toNanos(10);boolean blocked=false;while(System.nanoTime()<end){db.execute("SELECT pg_stat_clear_snapshot()");if(db.queryForObject("SELECT count(*) FROM pg_stat_activity WHERE application_name=? AND wait_event_type='Lock' AND cardinality(pg_blocking_pids(pid))>0",Integer.class,app)>0){blocked=true;break;}Thread.onSpinWait();}assertTrue(blocked);System.out.println("Verified standalone archive/expense blocking: "+app);
     if(archiveFirst)groups.archive(g,a);else expense(a,g,w);return null;
    });
    assertNotNull(pending.get().get(15,TimeUnit.SECONDS));assertEquals(archiveFirst?200000L:100000L,db.queryForObject("SELECT balance FROM wallets WHERE id=?",Long.class,w));assertEquals(archiveFirst?0:1,db.queryForObject("SELECT count(*) FROM transactions WHERE group_budget_id=?",Integer.class,g));assertEquals(archiveFirst?1:0,db.queryForObject("SELECT count(*) FROM group_budgets WHERE id=? AND archived_at IS NOT NULL",Integer.class,g));assertEquals(0,db.queryForObject("SELECT count(*) FROM member_payments WHERE sender_user_id IN (?,?)",Integer.class,a,b));assertEquals(0,db.queryForObject("SELECT count(*) FROM notifications WHERE user_id IN (?,?)",Integer.class,a,b));
   }finally{pool.shutdownNow();}
  }
 }

 @Test void deferredOffsetAndChildScopeChecksRejectCrossGroupRows(){
  int a=user(),b=user(),wa=wallet(a),wb=wallet(b),g=group(a,b),other=group(a,b);var t=expense(a,g,wa);expense(b,g,wb);expense(a,other,wa);var p=offsets.proposeGroup(g,a,b,"scope-check",offsets.previewGroup(g,a,b));int foreign=debts.listForGroup(other).get(0).id();String before=state();
  assertThrows(Exception.class,()->new org.springframework.transaction.support.TransactionTemplate(tm).execute(st->{db.update("INSERT INTO debt_offset_allocations(proposal_id,debt_split_id,amount,expected_version) VALUES (?,?,1,0)",p.id(),foreign);return null;}));assertEquals(before,state());
  assertThrows(Exception.class,()->new org.springframework.transaction.support.TransactionTemplate(tm).execute(st->{db.update("INSERT INTO event_expense_splits(transaction_id,group_budget_id,user_id,share_amount) VALUES (?,?,?,1)",t.getId(),other,user());return null;}));assertEquals(before,state());
  assertThrows(Exception.class,()->new org.springframework.transaction.support.TransactionTemplate(tm).execute(st->{db.update("UPDATE transactions SET deleted_at=CURRENT_TIMESTAMP,deleted_by_user_id=?,deletion_reason='invalid scope fixture' WHERE id=?",a,t.getId());return null;}));assertEquals(before,state());
 }
}
