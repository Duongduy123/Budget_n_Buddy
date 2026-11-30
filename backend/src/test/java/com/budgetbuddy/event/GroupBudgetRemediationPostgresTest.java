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
import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;
@SpringBootTest(properties={"spring.datasource.url=${BB_TEST_DB_URL}","spring.datasource.username=bb_test","spring.datasource.password=bb_local_acceptance","budgetbuddy.alert-worker.scheduler-enabled=false","budgetbuddy.push.worker-enabled=false","budgetbuddy.push.transport-mode=simulated","budgetbuddy.ai.mode=simulated"})
@AutoConfigureMockMvc
@ActiveProfiles("postgres")
class GroupBudgetRemediationPostgresTest {
 @Autowired MockMvc http; @Autowired UserRepository users; @Autowired GroupBudgetService groups; @Autowired AuthService auth; @Autowired JdbcTemplate db;
 int user(){return users.saveAndFlush(new UserEntity("Review",UUID.randomUUID()+"@test.invalid","unused")).getId();}
 Map<Integer,String> tokens=new HashMap<>(); String token(int user){return tokens.computeIfAbsent(user,id->{String t=UUID.randomUUID().toString();auth.registerToken(t,id);return "Bearer "+t;});} MockHttpSession session(int user){var s=new MockHttpSession();s.setAttribute(AuthController.SESSION_USER_ID_KEY,user);return s;}
 @Test void realFilterAndRoleBoundary() throws Exception {
  int owner=user(),member=user(),stranger=user();int group=(Integer)groups.create(owner,"Review","WORK",null).get("id");groups.add(group,owner,member,null);
  http.perform(get("/api/group-budgets")).andExpect(status().isUnauthorized());
  http.perform(get("/api/group-budgets").header("Authorization","Bearer invalid")).andExpect(status().isUnauthorized());
  http.perform(get("/api/group-budgets/"+group).header("Authorization",token(owner))).andExpect(status().isOk());
  http.perform(get("/api/group-budgets/"+group).header("Authorization",token(stranger))).andExpect(status().isForbidden());
  http.perform(patch("/api/group-budgets/"+group).header("Authorization",token(member)).contentType("application/json").content("{\"name\":\"denied\"}")).andExpect(status().isForbidden());
  http.perform(post("/api/transactions").header("Authorization",token(owner)).contentType("application/json").content("{\"groupBudgetId\":"+group+"}")).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("GROUP_FINANCE_NOT_ENABLED"));
  auth.deleteUser(member);http.perform(get("/api/group-budgets").header("Authorization",token(member))).andExpect(status().isUnauthorized());
 }
 @Test void sequentialClosureAndArchive() {
  int owner=user(),member=user();int group=(Integer)groups.create(owner,"Review","FAMILY",null).get("id");groups.add(group,owner,member,null);
  assertThrows(IllegalStateException.class,()->auth.deleteUser(owner));auth.deleteUser(member);
  assertNotNull(db.queryForObject("SELECT left_at FROM group_budget_members WHERE group_budget_id=? AND user_id=?",java.sql.Timestamp.class,group,member));
  assertThrows(SecurityException.class,()->groups.transfer(group,owner,member));groups.archive(group,owner);groups.archive(group,owner);
  assertNotNull(db.queryForObject("SELECT archived_at FROM group_budgets WHERE id=?",java.sql.Timestamp.class,group));assertThrows(Exception.class,()->groups.patch(group,owner,"denied",null));auth.deleteUser(owner);
 }
 @Test void missingMemberHasSafeContract() throws Exception {
  int owner=user();int group=(Integer)groups.create(owner,"Review","WORK",null).get("id");
  http.perform(post("/api/group-budgets/"+group+"/members").header("Authorization",token(owner)).contentType("application/json").content("{\"email\":\""+UUID.randomUUID()+"@test.invalid\"}")).andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("MEMBER_NOT_FOUND"));
 }

 @Autowired org.springframework.transaction.PlatformTransactionManager tm;
 @Test void closureWinsAgainstPendingMutationTransferAddAndRejoin() throws Exception {
  for(String scenario:List.of("actor","transfer","add","rejoin")){
   int owner=user(),target=user();int group=(Integer)groups.create(owner,"Race","WORK",null).get("id");
   if(!scenario.equals("add"))groups.add(group,owner,target,null);
   if(scenario.equals("rejoin"))groups.remove(group,owner,target,false);
   var pool=java.util.concurrent.Executors.newSingleThreadExecutor();
   String app="gb01_"+UUID.randomUUID().toString().replace("-","");
   java.util.concurrent.atomic.AtomicReference<java.util.concurrent.Future<?>> pending=new java.util.concurrent.atomic.AtomicReference<>();
   try{
    new org.springframework.transaction.support.TransactionTemplate(tm).execute(status->{
     db.queryForList("SELECT id FROM users WHERE id IN (?,?) ORDER BY id FOR UPDATE",Integer.class,owner,target);
     pending.set(pool.submit(()->new org.springframework.transaction.support.TransactionTemplate(tm).execute(st->{
      db.execute("SET LOCAL application_name='"+app+"'");
      if(scenario.equals("actor"))groups.patch(group,target,"Unauthorized",null);
      else if(scenario.equals("transfer"))groups.transfer(group,owner,target);
      else groups.add(group,owner,target,null);return null;
     })));
     long deadline=System.nanoTime()+java.util.concurrent.TimeUnit.SECONDS.toNanos(10);boolean blocked=false;
     while(System.nanoTime()<deadline){db.execute("SELECT pg_stat_clear_snapshot()");if(db.queryForObject("SELECT count(*) FROM pg_stat_activity WHERE application_name=? AND wait_event_type='Lock'",Integer.class,app)>0){blocked=true;break;}try{Thread.sleep(10);}catch(InterruptedException e){throw new RuntimeException(e);}}
     assertTrue(blocked,"actual PostgreSQL lock wait required: "+scenario);auth.deleteUser(target);return null;
    });
    var failure=assertThrows(java.util.concurrent.ExecutionException.class,()->pending.get().get(15,java.util.concurrent.TimeUnit.SECONDS));
    if(scenario.equals("actor")||scenario.equals("transfer"))assertInstanceOf(SecurityException.class,failure.getCause());
    else {var rejected=assertInstanceOf(org.springframework.web.server.ResponseStatusException.class,failure.getCause());assertEquals(404,rejected.getStatusCode().value());assertEquals("MEMBER_NOT_FOUND",rejected.getReason());}
    assertEquals(owner,groups.get(group,owner).get("ownerId"));assertEquals("Race",groups.get(group,owner).get("name"));
    assertEquals(1,db.queryForObject("SELECT count(*) FROM group_budget_members WHERE group_budget_id=? AND role='OWNER' AND left_at IS NULL",Integer.class,group));
    assertEquals(0,db.queryForObject("SELECT count(*) FROM group_budget_members WHERE group_budget_id=? AND user_id=? AND left_at IS NULL",Integer.class,group,target));
   }finally{pool.shutdownNow();}
  }
 }
 @Test void fullFilterCookieAndErrorBoundaries() throws Exception {
  int owner=user(),member=user();int group=(Integer)groups.create(owner,"Checks","WORK",null).get("id");groups.add(group,owner,member,null);
  // Persist a real Spring Session rather than injecting MockHttpSession past JDBC filters.
  
  org.springframework.session.Session session=(org.springframework.session.Session)sessions.createSession();session.setAttribute(AuthController.SESSION_USER_ID_KEY,owner);sessions.save(session);
  String encoded=java.util.Base64.getEncoder().encodeToString(session.getId().getBytes(java.nio.charset.StandardCharsets.UTF_8));
  http.perform(get("/api/group-budgets/"+group).cookie(new jakarta.servlet.http.Cookie("SESSION",encoded))).andExpect(status().isOk());
  int before=db.queryForObject("SELECT count(*) FROM group_budget_members WHERE group_budget_id=?",Integer.class,group);
  for(String email:List.of("","bad"))http.perform(post("/api/group-budgets/"+group+"/members").header("Authorization",token(owner)).contentType("application/json").content("{\"email\":\""+email+"\"}")).andExpect(status().isBadRequest());
  int closed=user();String closedEmail=users.findById(closed).orElseThrow().getEmail();auth.deleteUser(closed);
  http.perform(post("/api/group-budgets/"+group+"/members").header("Authorization",token(owner)).contentType("application/json").content("{\"email\":\""+closedEmail+"\"}")).andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("MEMBER_NOT_FOUND"));
  assertEquals(before,db.queryForObject("SELECT count(*) FROM group_budget_members WHERE group_budget_id=?",Integer.class,group));
  int category=db.queryForObject("SELECT id FROM categories WHERE user_id IS NULL LIMIT 1",Integer.class);
  int expense=new org.springframework.transaction.support.TransactionTemplate(tm).execute(st->db.queryForObject("INSERT INTO transactions(user_id,category_id,amount,date) VALUES (?,?,100,CURRENT_TIMESTAMP) RETURNING id",Integer.class,owner,category));
  long txs=db.queryForObject("SELECT count(*) FROM transactions",Long.class);var balances=db.queryForList("SELECT id,balance FROM wallets ORDER BY id");
  for(String route:List.of("/api/transactions","/api/transactions/"+expense))for(String value:List.of(Integer.toString(group))){
   var request=!route.equals("/api/transactions")?put(route):post(route);
   http.perform(request.header("Authorization",token(owner)).contentType("application/json").content("{\"groupBudgetId\":"+value+"}")).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("GROUP_FINANCE_NOT_ENABLED"));
  }
  assertEquals(txs,db.queryForObject("SELECT count(*) FROM transactions",Long.class));assertEquals(balances,db.queryForList("SELECT id,balance FROM wallets ORDER BY id"));
  http.perform(post("/api/transactions").header("Authorization",token(owner)).contentType("application/json").content("{bad")).andExpect(status().isBadRequest());
  for(String action:List.of("leave","transfer-ownership"))assertThrows(Exception.class,()->{if(action.equals("leave"))groups.remove(group,owner,owner,true);else groups.transfer(group,member,owner);});
  assertThrows(Exception.class,()->groups.budget(group,member,100L));assertThrows(Exception.class,()->groups.archive(group,member));assertThrows(Exception.class,()->groups.remove(group,member,owner,false));
  assertEquals(100L,groups.budget(group,owner,100L).get("totalLimit"));assertNull(groups.budget(group,owner,null).get("totalLimit"));
  assertThrows(IllegalArgumentException.class,()->groups.create(owner,"x".repeat(256),"WORK",null));assertEquals(255,groups.create(owner,"x".repeat(255),"WORK",null).get("name").toString().length());
  assertTrue(groups.list(owner,"ALL").stream().anyMatch(g->g.get("id").equals(group)));assertFalse(groups.list(owner,"EVENT_LINKED").stream().anyMatch(g->g.get("id").equals(group)));
 }
 @Autowired org.springframework.session.SessionRepository sessions;

 @Test void managementRoleAndValidationMatrix() throws Exception {
  int owner=user(),member=user(),outsider=user();int group=(Integer)groups.create(owner,"Matrix","OTHER",null).get("id");groups.add(group,owner,member,null);
  String route="/api/group-budgets/"+group;
  int category=db.queryForObject("SELECT id FROM categories WHERE user_id IS NULL AND is_active=true LIMIT 1",Integer.class);
  for(int actor:List.of(member,outsider)){
   http.perform(put(route+"/budget").header("Authorization",token(actor)).contentType("application/json").content("{\"totalLimit\":100}")).andExpect(status().isForbidden());
   http.perform(put(route+"/budget/categories/"+category).header("Authorization",token(actor)).contentType("application/json").content("{\"limit\":100}")).andExpect(status().isForbidden());
   http.perform(delete(route).header("Authorization",token(actor))).andExpect(status().isForbidden());
   http.perform(post(route+"/members").header("Authorization",token(actor)).contentType("application/json").content("{\"userId\":"+outsider+"}")).andExpect(status().isForbidden());
   http.perform(post(route+"/transfer-ownership").header("Authorization",token(actor)).contentType("application/json").content("{\"userId\":"+owner+"}")).andExpect(status().isForbidden());
  }
  http.perform(post(route+"/leave").header("Authorization",token(owner))).andExpect(status().isConflict());
  http.perform(delete(route+"/members/"+owner).header("Authorization",token(owner))).andExpect(status().isConflict());
  for(String body:List.of("{}","{\"name\":null,\"tag\":\"WORK\"}","{\"name\":\"ok\"}","{\"name\":\"ok\",\"tag\":null}"))http.perform(post("/api/group-budgets").header("Authorization",token(owner)).contentType("application/json").content(body)).andExpect(status().isBadRequest());
  http.perform(put(route+"/budget/categories/"+category).header("Authorization",token(owner)).contentType("application/json").content("{\"limit\":100}")).andExpect(status().isOk());
  http.perform(put(route+"/budget/categories/"+category).header("Authorization",token(owner)).contentType("application/json").content("{\"limit\":0}")).andExpect(status().isBadRequest());
  http.perform(get("/api/group-budgets").header("Authorization",token(owner))).andExpect(status().isOk()).andExpect(jsonPath("$[?(@.id == "+group+")]").isNotEmpty());
  String email=users.findById(member).orElseThrow().getEmail();http.perform(post(route+"/members").header("Authorization",token(owner)).contentType("application/json").content("{\"userId\":"+outsider+",\"email\":\""+email+"\"}")).andExpect(status().isBadRequest());
  groups.archive(group,owner);
  http.perform(put(route+"/budget").header("Authorization",token(owner)).contentType("application/json").content("{\"totalLimit\":100}")).andExpect(status().isNotFound());
  assertFalse(groups.list(owner,"ALL").stream().anyMatch(g->g.get("id").equals(group)));
 }
}

