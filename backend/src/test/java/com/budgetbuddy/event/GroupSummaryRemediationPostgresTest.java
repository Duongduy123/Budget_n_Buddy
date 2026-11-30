package com.budgetbuddy.event;

import com.budgetbuddy.auth.*;
import com.budgetbuddy.transaction.*;
import com.budgetbuddy.payment.*;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.util.ReflectionTestUtils;
import java.time.*;
import java.util.*;
import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

/** Historical summary, HTTP resource and mixed-ledger regressions. */
@SpringBootTest(properties={"spring.datasource.url=${BB_TEST_DB_URL}","spring.datasource.username=bb_test","spring.datasource.password=bb_local_acceptance","budgetbuddy.alert-worker.scheduler-enabled=false","budgetbuddy.push.worker-enabled=false","budgetbuddy.push.transport-mode=simulated","budgetbuddy.ai.mode=simulated","budgetbuddy.groups.standalone-financial-enabled=true"})
@AutoConfigureMockMvc @ActiveProfiles("postgres")
class GroupSummaryRemediationPostgresTest {
 @Autowired UserRepository users; @Autowired AuthService auth; @Autowired GroupBudgetService groups;
 @Autowired TripService events; @Autowired TransactionService expenses; @Autowired MemberPaymentService payments;
 @Autowired DebtQueryService debts; @Autowired DebtOffsetService offsets; @Autowired GroupFinancialReadService reads;
 @Autowired GroupFinancialCapability capability; @Autowired JdbcTemplate db; @Autowired MockMvc http;
 int user(){return users.saveAndFlush(new UserEntity("Review",UUID.randomUUID()+"@review.invalid","unused")).getId();}
 int wallet(int u){return db.queryForObject("INSERT INTO wallets(user_id,name,balance,is_default) VALUES (?,'Review wallet',1000000,true) RETURNING id",Integer.class,u);}
 int group(int a,int b){int g=(Integer)groups.create(a,"Review","OTHER",null).get("id");groups.add(g,a,b,null);return g;}
 TransactionEntity expense(int a,int g,int w,long amount){var t=new TransactionEntity(a,db.queryForObject("SELECT id FROM categories WHERE user_id IS NULL LIMIT 1",Integer.class),amount,LocalDateTime.now());t.setGroupBudgetId(g);t.setWalletId(w);t.setSplitMode("EQUAL");return expenses.createTransaction(t);}
 MemberPaymentService.PaymentRequest req(int debt,int debtor,int creditor,int w,long amount){var d=debts.get(debt);var dest=payments.debtDestination(debt,debtor);return new MemberPaymentService.PaymentRequest(creditor,w,dest.walletId(),amount,UUID.randomUUID().toString(),d.version(),dest.routingVersion());}
 String token(int u){String t=UUID.randomUUID().toString();auth.registerToken(t,u);return "Bearer "+t;}
 String state(){var s=new StringBuilder();for(String t:List.of("wallets","transactions","event_expense_splits","member_payments","notifications","debt_offset_proposals","debt_offset_allocations"))s.append(db.queryForList("SELECT to_jsonb(x)::text FROM "+t+" x ORDER BY to_jsonb(x)::text"));return s.toString();}

 @Test void historicalParticipantWithoutMembershipMustRemainInEventSummary(){
  int a=user(),b=user(),c=user(),left=user(),excluded=user(),wa=wallet(a),wb=wallet(b);var event=events.createTrip(a,"Historical",LocalDate.now(),LocalDate.now(),null);int g=event.getGroupBudgetId();
  for(int u:List.of(b,c,left,excluded))events.addMember(event.getId(),a,u);
  var paid=expense(b,g,wb,120000);var edit=new TransactionEntity();edit.setSplitMode("MANUAL");edit.setSplitAmounts(Map.of(a,20000L,b,30000L,c,70000L));expenses.updateTransaction(paid.getId(),edit,b);
  var dead=expense(a,g,wa,10000);expenses.deleteTransaction(dead.getId(),a);
  // Legacy unallocated expense and retired-only participant must be handled separately.
  int category=db.queryForObject("SELECT category_id FROM transactions WHERE id=?",Integer.class,paid.getId());
  db.update("INSERT INTO transactions(user_id,category_id,amount,date,trip_id,group_budget_id) VALUES (?,?,5000,CURRENT_TIMESTAMP,?,?)",b,category,event.getId(),g);
  db.update("UPDATE group_budget_members SET left_at=CURRENT_TIMESTAMP WHERE group_budget_id=? AND user_id=?",g,left);
  for(int u:List.of(b,c,excluded))db.update("DELETE FROM group_budget_members WHERE group_budget_id=? AND user_id=?",g,u);
  String before=state();var canonical=reads.members(g,a);var legacy=events.getMemberSummaries(event.getId(),a);
  assertEquals(4,canonical.size());assertEquals(125000L,reads.summary(g,a).get("totalSpent"));
  assertEquals(125000,canonical.stream().mapToLong(x->x.getTotalPaid()).sum());
  for(var result:List.of(canonical,legacy)){
   assertEquals(List.of(a,b,c,left),result.stream().map(x->x.getUserId()).toList());
   var payer=result.stream().filter(x->x.getUserId()==b).findFirst().orElseThrow();
   assertFalse(payer.isActive());assertEquals("MEMBER",payer.getRole());assertEquals(125000,payer.getTotalPaid());assertEquals(30000,payer.getFairShare());assertEquals(95000,payer.getNetBalance());assertEquals(90000,payer.getOutstandingReceivable());assertEquals(0,payer.getOutstandingPayable());assertEquals(2,payer.getTransactionCount());assertEquals(5000,payer.getUnallocatedAmount());
   var splitOnly=result.stream().filter(x->x.getUserId()==c).findFirst().orElseThrow();assertFalse(splitOnly.isActive());assertEquals(0,splitOnly.getTotalPaid());assertEquals(70000,splitOnly.getFairShare());assertEquals(-70000,splitOnly.getNetBalance());assertEquals(70000,splitOnly.getOutstandingPayable());assertEquals(0,splitOnly.getOutstandingReceivable());assertEquals(0,splitOnly.getTransactionCount());assertEquals(0,splitOnly.getUnallocatedAmount());
   assertFalse(result.stream().filter(x->x.getUserId()==left).findFirst().orElseThrow().isActive());assertEquals("OWNER",result.stream().filter(x->x.getUserId()==a).findFirst().orElseThrow().getRole());
  }
  assertEquals(before,state());assertEquals(0,db.queryForObject("SELECT count(*) FROM group_budget_members WHERE group_budget_id=? AND user_id IN (?,?)",Integer.class,g,b,c));
  for(int denied:List.of(b,c,left,user())){assertThrows(SecurityException.class,()->reads.members(g,denied));assertThrows(SecurityException.class,()->events.getMemberSummaries(event.getId(),denied));}
 }

 @Test void broadReadHttpResourceAndAuthorizationMatrix() throws Exception {
  int a=user(),b=user(),wa=wallet(a),g=group(a,b);var t=expense(a,g,wa,100000);String owner=token(a),member=token(b),outsider=token(user());
  for(String suffix:List.of("/summary","/members/summary","/transactions/"+t.getId()+"/splits")){
   String route="/api/group-budgets/"+g+suffix;
   for(String authorized:List.of(owner,member))http.perform(get(route).header("Authorization",authorized)).andExpect(status().isOk());
   http.perform(get(route).header("Authorization",outsider)).andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("GROUP_ACCESS_DENIED"));
   http.perform(get("/api/group-budgets/2147483647"+suffix).header("Authorization",owner)).andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("GROUP_NOT_FOUND"));
  }
  groups.remove(g,b,b,true);
  for(String suffix:List.of("/summary","/members/summary","/transactions/"+t.getId()+"/splits"))http.perform(get("/api/group-budgets/"+g+suffix).header("Authorization",member)).andExpect(status().isForbidden());
  var d=debts.listForGroup(g).get(0);int wb=wallet(b);var request=req(d.id(),b,a,wb,d.remainingAmount());var receipt=payments.pay(b,d.id(),request);groups.archive(g,a);
  for(String suffix:List.of("/summary","/members/summary","/transactions/"+t.getId()+"/splits"))http.perform(get("/api/group-budgets/"+g+suffix).header("Authorization",owner)).andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("GROUP_NOT_FOUND"));
  assertEquals(receipt,payments.pay(b,d.id(),request));assertEquals(receipt,payments.receipt(receipt.id(),b));assertEquals(1,debts.listForGroupMember(g,b).size());
 }

 @Test void multiplePaymentsAndAppliedOffsetsArePreaggregatedAndEventTotalsStayCompatible(){
  int a=user(),b=user(),wa=wallet(a),wb=wallet(b);var e=events.createTrip(a,"Aggregation",LocalDate.now(),LocalDate.now(),500000L);events.addMember(e.getId(),a,b);int g=e.getGroupBudgetId();
  expense(a,g,wa,200000);int debt=debts.listForGroup(g).get(0).id();
  payments.pay(b,debt,req(debt,b,a,wb,10000));payments.pay(b,debt,req(debt,b,a,wb,10000));
  for(int i=0;i<2;i++){expense(b,g,wb,20000);var p=offsets.propose(e.getId(),a,b,"offset-"+i,offsets.preview(e.getId(),a,b));var balances=db.queryForList("SELECT id,balance FROM wallets WHERE id IN (?,?) ORDER BY id",wa,wb);assertEquals("APPLIED",offsets.resolve(p.id(),b,"accept").status());assertEquals(balances,db.queryForList("SELECT id,balance FROM wallets WHERE id IN (?,?) ORDER BY id",wa,wb));}
  var d=debts.get(debt);assertEquals(100000,d.originalAmount());assertEquals(20000,d.paidAmount());assertEquals(20000,d.offsetAmount());assertEquals(60000,d.remainingAmount());assertEquals(2,d.paymentCount());assertEquals(4,d.version());
  var summary=reads.summary(g,a);assertEquals(240000L,summary.get("totalSpent"));assertEquals(260000L,summary.get("remainingBudget"));assertEquals(60000L,summary.get("totalOutstandingDebt"));assertEquals(0L,summary.get("unallocatedAmount"));
  var eventSummary=events.getMemberSummaries(e.getId(),a);var groupSummary=reads.members(g,a);assertEquals(eventSummary.size(),groupSummary.size());
  var sa=eventSummary.stream().filter(x->x.getUserId()==a).findFirst().orElseThrow();var sb=eventSummary.stream().filter(x->x.getUserId()==b).findFirst().orElseThrow();
  assertEquals(200000,sa.getTotalPaid());assertEquals(120000,sa.getFairShare());assertEquals(80000,sa.getNetBalance());assertEquals(60000,sa.getOutstandingReceivable());assertEquals(40000,sb.getTotalPaid());assertEquals(120000,sb.getFairShare());assertEquals(-80000,sb.getNetBalance());assertEquals(60000,sb.getOutstandingPayable());
  assertEquals(db.queryForList("SELECT debt_id,remaining_amount,payment_count FROM group_debt_balances WHERE group_budget_id=? ORDER BY debt_id",g),db.queryForList("SELECT debt_id,remaining_amount,payment_count FROM event_debt_balances WHERE trip_id=? ORDER BY debt_id",e.getId()));
 }

 @Test void disabledCapabilityRejectsExpenseMutationsButAllowsExistingDebtRecovery(){
  int a=user(),b=user(),wa=wallet(a),wb=wallet(b),g=group(a,b);var t=expense(a,g,wa,100000);int debt=debts.listForGroup(g).get(0).id();var payment=req(debt,b,a,wb,10000);
  ReflectionTestUtils.setField(capability,"enabled",false);
  try{
   String before=state();var update=new TransactionEntity();update.setNote("disabled");var personal=new TransactionEntity();personal.setGroupBudgetId(null);
   assertThrows(org.springframework.web.server.ResponseStatusException.class,()->expense(a,g,wa,100));
   assertThrows(org.springframework.web.server.ResponseStatusException.class,()->expenses.updateTransaction(t.getId(),update,a));
   assertThrows(org.springframework.web.server.ResponseStatusException.class,()->expenses.updateTransaction(t.getId(),personal,a));
   assertThrows(org.springframework.web.server.ResponseStatusException.class,()->expenses.deleteTransaction(t.getId(),a));
   assertThrows(org.springframework.web.server.ResponseStatusException.class,()->expenses.associateWithGroup(t.getId(),g,a,false));
   assertThrows(org.springframework.web.server.ResponseStatusException.class,()->groups.associate(g,t.getId(),a,true));assertEquals(before,state());
   assertEquals(1,groups.transactions(g,a) instanceof List<?> l?l.size():-1);assertEquals(1,debts.listForGroupMember(g,b).size());
   var receipt=payments.pay(b,debt,payment);before=state();assertEquals(receipt,payments.pay(b,debt,payment));assertEquals(before,state());assertEquals(40000,debts.get(debt).remainingAmount());
  }finally{ReflectionTestUtils.setField(capability,"enabled",true);}
 }
}
