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
@SpringBootTest(properties={"spring.datasource.url=${BB_TEST_DB_URL}","spring.datasource.username=bb_test","spring.datasource.password=bb_local_acceptance","budgetbuddy.alert-worker.scheduler-enabled=false","budgetbuddy.push.worker-enabled=false","budgetbuddy.push.transport-mode=simulated","budgetbuddy.ai.mode=simulated"})
@AutoConfigureMockMvc
@ActiveProfiles("postgres")
class GroupScopeRemediationPostgresTest {
 @Autowired MockMvc http; @Autowired UserRepository users; @Autowired AuthService auth;
 @Autowired GroupBudgetService groups; @Autowired TripService events; @Autowired TransactionService expenses;
 @Autowired JdbcTemplate db; @Autowired MemberPaymentService payments; @Autowired DebtQueryService debts;
 @Autowired DebtOffsetService offsets; @Autowired org.springframework.transaction.PlatformTransactionManager tm;
 @SpyBean FinancialMutationGuard guard; @Autowired TransactionRepository repository;
 int user(){return users.saveAndFlush(new UserEntity("Scope review",UUID.randomUUID()+"@test.invalid","unused")).getId();}
 String token(int id){String t=UUID.randomUUID().toString();auth.registerToken(t,id);return "Bearer "+t;}
 TripEntity event(int actor){groups.create(actor,"ID spacer","OTHER",null);var e=events.createTrip(actor,"Review",LocalDate.now(),LocalDate.now(),null);assertNotEquals(e.getId(),e.getGroupBudgetId());return e;}
 int wallet(int actor,long balance){return db.queryForObject("INSERT INTO wallets(user_id,name,balance,is_default) VALUES (?,'Cash',?,true) RETURNING id",Integer.class,actor,balance);}
 TransactionEntity expense(int actor,Integer trip,Integer wallet){var t=new TransactionEntity(actor,db.queryForObject("SELECT id FROM categories WHERE user_id IS NULL LIMIT 1",Integer.class),40000L,LocalDateTime.now(),"Review","MANUAL",trip);if(wallet!=null)t.setWalletId(wallet);return t;}
 String snapshot(){StringBuilder b=new StringBuilder();for(String table:List.of("transactions","event_expense_splits","wallets","member_payments","notifications","debt_offset_proposals","debt_offset_allocations","alert_evaluation_jobs","group_alert_evaluation_jobs"))b.append(table).append(db.queryForList("SELECT row_to_json(x)::text AS row FROM "+table+" x ORDER BY row_to_json(x)::text"));return b.toString();}
 List<Map<String,Object>> splits(int id){return db.queryForList("SELECT * FROM event_expense_splits WHERE transaction_id=? ORDER BY id",id);}
 @Test void sameScopeHttpAttachPreservesManualPaidAndPendingConsent() throws Exception {
  int a=user(),b=user();var e=event(a);events.addMember(e.getId(),a,b);int wa=wallet(a,200000),wb=wallet(b,100000);
  var t=expense(a,e.getId(),wa);t.setSplitMode("MANUAL");t.setSplitAmounts(Map.of(a,10000L,b,30000L));var saved=expenses.createTransaction(t);
  var explicitEdit=new TransactionEntity();explicitEdit.setSplitMode("MANUAL");explicitEdit.setSplitAmounts(Map.of(a,10000L,b,30000L));expenses.updateTransaction(saved.getId(),explicitEdit,a);
  assertEquals(2,db.queryForObject("SELECT count(*) FROM event_expense_splits WHERE transaction_id=? AND retired_at IS NOT NULL",Integer.class,saved.getId()));
  var reverse=expense(b,e.getId(),wb);expenses.createTransaction(reverse);
  var proposal=offsets.propose(e.getId(),b,a,"noop-plan",offsets.preview(e.getId(),b,a));
  String bearer=token(a);
  for(boolean paid:List.of(false,true)){
   if(paid){var d=debts.listForEvent(e.getId()).stream().filter(x->x.transactionId()==saved.getId()).findFirst().orElseThrow();var route=payments.debtDestination(d.id(),b);payments.pay(b,d.id(),new MemberPaymentService.PaymentRequest(a,wb,wa,10000L,"noop-paid",d.version(),route.routingVersion()));}
   String before=snapshot();
   for(String path:List.of("/api/events/"+e.getId(),"/api/trips/"+e.getId(),"/api/group-budgets/"+e.getGroupBudgetId()))http.perform(post(path+"/transactions/"+saved.getId()).header("Authorization",bearer)).andExpect(status().isOk()).andExpect(jsonPath("$.groupBudgetId").value(e.getGroupBudgetId())).andExpect(jsonPath("$.splitMode").doesNotExist());
   assertEquals(before,snapshot());assertEquals("PENDING",offsets.get(proposal.id(),a).status());
  }
  int stranger=user();String before=snapshot();http.perform(post("/api/events/"+e.getId()+"/transactions/"+saved.getId()).header("Authorization",token(stranger))).andExpect(status().isForbidden());assertEquals(before,snapshot());
  auth.deleteUser(stranger);http.perform(post("/api/events/"+e.getId()+"/transactions/"+saved.getId()).header("Authorization",token(stranger))).andExpect(status().isUnauthorized());
 }
 @Test void realFilterAdapterMatrixAndParity() throws Exception {
  int a=user(),b=user(),outsider=user(),former=user();var e=event(a);events.addMember(e.getId(),a,b);events.addMember(e.getId(),a,former);events.leaveTrip(e.getId(),former);
  var p=expenses.createTransaction(expense(a,null,null));String g="/api/group-budgets/"+e.getGroupBudgetId(),legacy="/api/events/"+e.getId();String bearer=token(a);
  http.perform(post(g+"/transactions/"+p.getId()).header("Authorization",bearer)).andExpect(status().isOk()).andExpect(jsonPath("$.tripId").value(e.getId())).andExpect(jsonPath("$.groupBudgetId").value(e.getGroupBudgetId()));
  var mapper=new com.fasterxml.jackson.databind.ObjectMapper();var canonical=mapper.readTree(http.perform(get(g+"/transactions").header("Authorization",bearer)).andExpect(status().isOk()).andReturn().getResponse().getContentAsString());var old=mapper.readTree(http.perform(get(legacy+"/transactions").header("Authorization",bearer)).andExpect(status().isOk()).andReturn().getResponse().getContentAsString());assertEquals(old,canonical);assertFalse(canonical.get(0).has("splitMode"));
  for(int actor:List.of(outsider,former,b)){
   String authz=token(actor),before=snapshot();if(actor!=b)http.perform(get(g+"/transactions").header("Authorization",authz)).andExpect(status().isForbidden());else http.perform(get(g+"/transactions").header("Authorization",authz)).andExpect(status().isOk());
   http.perform(post(g+"/transactions/"+p.getId()).header("Authorization",authz)).andExpect(status().isForbidden());http.perform(delete(g+"/transactions/"+p.getId()).header("Authorization",authz)).andExpect(status().isForbidden());assertEquals(before,snapshot());
  }
  var other=event(a);String before=snapshot();http.perform(delete("/api/group-budgets/"+other.getGroupBudgetId()+"/transactions/"+p.getId()).header("Authorization",bearer)).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("FINANCIAL_SCOPE_CHANGED"));assertEquals(before,snapshot());
  int off=(Integer)groups.create(a,"Off","OTHER",null).get("id");before=snapshot();String offroute="/api/group-budgets/"+off+"/transactions";
  http.perform(get(offroute).header("Authorization",bearer)).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("GROUP_FINANCE_NOT_ENABLED"));http.perform(post(offroute+"/"+p.getId()).header("Authorization",bearer)).andExpect(status().isConflict());http.perform(delete(offroute+"/"+p.getId()).header("Authorization",bearer)).andExpect(status().isConflict());assertEquals(before,snapshot());
  http.perform(delete(g+"/transactions/"+p.getId()).header("Authorization",bearer)).andExpect(status().isNoContent());assertNull(expenses.getTransactionById(p.getId()).orElseThrow().getGroupBudgetId());
  events.deleteTrip(e.getId(),a);before=snapshot();http.perform(get(g+"/transactions").header("Authorization",bearer)).andExpect(status().isNotFound());http.perform(post(g+"/transactions/"+p.getId()).header("Authorization",bearer)).andExpect(status().isNotFound());http.perform(delete(g+"/transactions/"+p.getId()).header("Authorization",bearer)).andExpect(status().isNotFound());assertEquals(before,snapshot());
 }
 @Test void staleDetachAfterDiscoveryCannotMutateDestination() throws Exception {
  int a=user();var first=event(a);var second=event(a);int w=wallet(a,100000);var t=expenses.createTransaction(expense(a,first.getId(),w));
  CountDownLatch entered=new CountDownLatch(1),resume=new CountDownLatch(1);
  doAnswer(call->{entered.countDown();assertTrue(resume.await(10,TimeUnit.SECONDS));return call.callRealMethod();}).when(org.springframework.test.util.AopTestUtils.<FinancialMutationGuard>getUltimateTargetObject(guard)).forExpenseActor(t.getId(),null,a);
  var pool=Executors.newSingleThreadExecutor();try{
   var pending=pool.submit(()->{try{events.detachTransaction(first.getId(),t.getId(),a);return null;}catch(Exception e){return e;}});assertTrue(entered.await(10,TimeUnit.SECONDS));
   var move=new TransactionEntity();move.setGroupBudgetId(second.getGroupBudgetId());expenses.updateTransaction(t.getId(),move,a);String before=snapshot();resume.countDown();var failure=assertInstanceOf(org.springframework.web.server.ResponseStatusException.class,pending.get(10,TimeUnit.SECONDS));assertEquals("FINANCIAL_SCOPE_CHANGED",failure.getReason());assertEquals(before,snapshot());assertEquals(second.getGroupBudgetId(),expenses.getTransactionById(t.getId()).orElseThrow().getGroupBudgetId());
  }finally{resume.countDown();pool.shutdownNow();}
 }
 void awaitBlocked(String app){long end=System.nanoTime()+TimeUnit.SECONDS.toNanos(10);while(System.nanoTime()<end){db.execute("SELECT pg_stat_clear_snapshot()");if(db.queryForObject("SELECT count(*) FROM pg_stat_activity WHERE application_name=? AND wait_event_type='Lock' AND cardinality(pg_blocking_pids(pid))>0",Integer.class,app)>0){System.out.println("Verified PostgreSQL blocking: "+app);return;}Thread.onSpinWait();}fail("No database lock evidence: "+app);}
 @Test void paymentFirstAndMoveFirstSerializeWithExactSideEffects() throws Exception {
  for(boolean paymentFirst:List.of(true,false)){
   int creditor=user(),debtor=user();int target=wallet(creditor,100000),source=wallet(debtor,100000);var a=event(creditor);var b=event(creditor);events.addMember(a.getId(),creditor,debtor);
   var t=expense(creditor,a.getId(),target);var saved=expenses.createTransaction(t);var d=debts.listForEvent(a.getId()).get(0);var dest=payments.debtDestination(d.id(),debtor);var req=new MemberPaymentService.PaymentRequest(creditor,source,target,20000L,"race-"+UUID.randomUUID(),d.version(),dest.routingVersion());
   var move=new TransactionEntity();move.setGroupBudgetId(b.getGroupBudgetId());String app="gb021_"+UUID.randomUUID().toString().replace("-","");var pool=Executors.newSingleThreadExecutor();var pending=new java.util.concurrent.atomic.AtomicReference<Future<Exception>>();var receipt=new java.util.concurrent.atomic.AtomicReference<MemberPaymentService.Receipt>();var old=splits(saved.getId());
   try{
    new org.springframework.transaction.support.TransactionTemplate(tm).execute(st->{
     guard.forEvent(a.getId(),creditor);
     pending.set(pool.submit(()->{try{return new org.springframework.transaction.support.TransactionTemplate(tm).execute(s->{db.execute("SET LOCAL application_name='"+app+"'");if(paymentFirst)expenses.updateTransaction(saved.getId(),move,creditor);else payments.pay(debtor,d.id(),req);return null;});}catch(Exception e){return e;}}));awaitBlocked(app);
     if(paymentFirst)receipt.set(payments.pay(debtor,d.id(),req));else expenses.updateTransaction(saved.getId(),move,creditor);return null;
    });
    Exception rejected=pending.get().get(15,TimeUnit.SECONDS);assertNotNull(rejected);
    if(paymentFirst){assertInstanceOf(IllegalStateException.class,rejected);assertTrue(rejected.getMessage().contains("payments or offsets"));assertEquals(a.getGroupBudgetId(),expenses.getTransactionById(saved.getId()).orElseThrow().getGroupBudgetId());assertEquals(80000L,db.queryForObject("SELECT balance FROM wallets WHERE id=?",Long.class,source));assertEquals(80000L,db.queryForObject("SELECT balance FROM wallets WHERE id=?",Long.class,target));assertEquals(0,debts.get(d.id()).remainingAmount());assertEquals(1,debts.get(d.id()).paymentCount());assertEquals(1,db.queryForObject("SELECT count(*) FROM member_payments WHERE sender_user_id=? AND request_key=?",Integer.class,debtor,req.idempotencyKey()));assertEquals(2,db.queryForObject("SELECT count(*) FROM notifications WHERE payment_id=?",Integer.class,receipt.get().id()));String before=snapshot();assertEquals(receipt.get(),payments.pay(debtor,d.id(),req));assertEquals(before,snapshot());assertEquals(old.size(),splits(saved.getId()).size());for(int i=0;i<old.size();i++){var current=splits(saved.getId()).get(i);for(String field:List.of("id","trip_id","user_id","share_amount"))assertEquals(old.get(i).get(field),current.get(field));}assertTrue(splits(saved.getId()).stream().allMatch(x->x.get("retired_at")==null));}
    else{assertInstanceOf(NoSuchElementException.class,rejected);assertEquals("Debt not found",rejected.getMessage());assertTrue(debts.find(d.id()).isEmpty());assertEquals(b.getGroupBudgetId(),expenses.getTransactionById(saved.getId()).orElseThrow().getGroupBudgetId());assertEquals(100000L,db.queryForObject("SELECT balance FROM wallets WHERE id=?",Long.class,source));assertEquals(60000L,db.queryForObject("SELECT balance FROM wallets WHERE id=?",Long.class,target));assertEquals(0,db.queryForObject("SELECT count(*) FROM member_payments WHERE sender_user_id=?",Integer.class,debtor));assertEquals(0,db.queryForObject("SELECT count(*) FROM notifications WHERE user_id IN (?,?)",Integer.class,creditor,debtor));assertEquals(1,db.queryForObject("SELECT count(*) FROM event_expense_splits WHERE transaction_id=? AND retired_at IS NULL AND trip_id=? AND share_amount=40000",Integer.class,saved.getId(),b.getId()));for(var row:old)assertNotNull(db.queryForObject("SELECT retired_at FROM event_expense_splits WHERE id=?",java.sql.Timestamp.class,row.get("id")));}
   }finally{pool.shutdownNow();}
  }
 }
 @Test void departureBetweenAccessCheckAndExpenseQueryDoesNotLeakLaterRows() throws Exception {
  for(boolean canonical:List.of(false,true)){
   int a=user(),d=user();var e=event(a);events.addMember(e.getId(),a,d);expenses.createTransaction(expense(a,e.getId(),null));CountDownLatch entered=new CountDownLatch(1),resume=new CountDownLatch(1);
   org.aopalliance.intercept.MethodInterceptor barrier=call->{if(call.getMethod().getName().equals("findAuthorizedByGroup") && Objects.equals(call.getArguments()[1],d)){entered.countDown();assertTrue(resume.await(10,TimeUnit.SECONDS));}return call.proceed();};
   var advised=(org.springframework.aop.framework.Advised)repository;advised.addAdvice(0,barrier);
   var pool=Executors.newSingleThreadExecutor();try{var read=pool.submit(()->canonical?(List<?>)groups.transactions(e.getGroupBudgetId(),d):events.getEventTransactions(e.getId(),d));assertTrue(entered.await(10,TimeUnit.SECONDS));events.leaveTrip(e.getId(),d);expenses.createTransaction(expense(a,e.getId(),null));resume.countDown();assertTrue(read.get(10,TimeUnit.SECONDS).isEmpty());}finally{resume.countDown();pool.shutdownNow();advised.removeAdvice(barrier);}
  }
 }
}
