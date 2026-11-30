package com.budgetbuddy.event;
import com.budgetbuddy.auth.*;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.junit.jupiter.api.Test;
import java.util.*;
import java.time.LocalDate;
import static org.junit.jupiter.api.Assertions.*;
@SpringBootTest(properties={"spring.datasource.url=${BB_TEST_DB_URL}","spring.datasource.username=bb_test","spring.datasource.password=bb_local_acceptance","budgetbuddy.alert-worker.scheduler-enabled=false","budgetbuddy.push.worker-enabled=false","budgetbuddy.push.transport-mode=simulated","budgetbuddy.ai.mode=simulated"})
@org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc(addFilters=false)
@ActiveProfiles("postgres")
class GroupBudgetManagementPostgresTest {
 @org.springframework.boot.test.mock.mockito.SpyBean GroupBudgetMemberRepository memberRepository;
 @Autowired org.springframework.test.web.servlet.MockMvc http;
 @Autowired GroupBudgetService groups; @Autowired UserRepository users; @Autowired TripService events; @Autowired JdbcTemplate db;
 int user(){return users.saveAndFlush(new UserEntity("GB test",UUID.randomUUID()+"@test.invalid","unused")).getId();}
 @Test void tagsCreationMembershipAndAuthorization(){int owner=user(),member=user(),outsider=user();for(var tag:GroupBudgetTag.values()){var group=groups.create(owner,"  Test  ",tag.name(),null);int id=(Integer)group.get("id");assertEquals("Test",group.get("name"));assertNull(group.get("eventId"));assertEquals(0,db.queryForObject("SELECT count(*) FROM trips WHERE group_budget_id=?",Integer.class,id));groups.add(id,owner,member,null);assertEquals(1,groups.list(member,"STANDALONE").stream().filter(g->g.get("id").equals(id)).count());assertThrows(Exception.class,()->groups.patch(id,member,"bad",null));assertThrows(Exception.class,()->groups.get(id,outsider));groups.transfer(id,owner,member);assertEquals(member,groups.get(id,member).get("ownerId"));groups.remove(id,owner,owner,true);groups.add(id,member,owner,null);assertEquals(2,groups.members(id,member).size());}}
 @Test void eventDefaultsAndIndependentNames(){int owner=user();var event=events.createTrip(owner,"Event",LocalDate.now(),LocalDate.now(),null);int id=event.getGroupBudgetId();assertEquals("OTHER",groups.get(id,owner).get("tag"));groups.patch(id,owner,"Group",null);assertEquals("Event",events.getTripById(event.getId(),owner).getName());assertThrows(Exception.class,()->groups.archive(id,owner));}
 @Test void concurrentTransfersHaveExactlyOneWinner() throws Exception {
 int owner=user(),a=user(),b=user();int id=(Integer)groups.create(owner,"Race","WORK",null).get("id");groups.add(id,owner,a,null);groups.add(id,owner,b,null);
 var pool=java.util.concurrent.Executors.newFixedThreadPool(2);var ready=new java.util.concurrent.CyclicBarrier(2);
 try {var tasks=new java.util.ArrayList<java.util.concurrent.Future<Boolean>>();for(int target:List.of(a,b))tasks.add(pool.submit(()->{ready.await();try{groups.transfer(id,owner,target);return true;}catch(org.springframework.web.server.ResponseStatusException e){assertEquals(403,e.getStatusCode().value());return false;}}));int wins=0;for(var task:tasks)if(task.get(15,java.util.concurrent.TimeUnit.SECONDS))wins++;assertEquals(1,wins);assertEquals(1,db.queryForObject("SELECT count(*) FROM group_budget_members WHERE group_budget_id=? AND role='OWNER' AND left_at IS NULL",Integer.class,id));assertEquals(db.queryForObject("SELECT owner_id FROM group_budgets WHERE id=?",Integer.class,id),db.queryForObject("SELECT user_id FROM group_budget_members WHERE group_budget_id=? AND role='OWNER'",Integer.class,id));}finally{pool.shutdownNow();}
 }
 @Test void groupScopeBindingPreservesPresence() throws Exception {var mapper=new com.fasterxml.jackson.databind.ObjectMapper();var input=mapper.readValue("{\"groupBudgetId\":null}",com.budgetbuddy.transaction.TransactionEntity.class);assertTrue(input.isGroupBudgetSpecified());assertNull(input.getGroupBudgetId());}

 @Test void httpValidationAndScopeDenial() throws Exception {
 int owner=user();int standalone=(Integer)groups.create(owner,"Off","WORK",null).get("id");String attr=com.budgetbuddy.common.security.AuthenticatedUserResolver.AUTHENTICATED_USER_ID;
 http.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post("/api/group-budgets").requestAttr(attr,owner).contentType("application/json").content("{\"name\":\"HTTP\",\"tag\":\"WORK\",\"totalLimit\":40000.9}")).andExpect(org.springframework.test.web.servlet.result.MockMvcResultMatchers.status().isBadRequest());
 http.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post("/api/transactions").requestAttr(attr,owner).contentType("application/json").content("{\"groupBudgetId\":"+standalone+",\"amount\":40000}")).andExpect(org.springframework.test.web.servlet.result.MockMvcResultMatchers.status().isConflict());
 http.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get("/api/group-budgets")).andExpect(org.springframework.test.web.servlet.result.MockMvcResultMatchers.status().isUnauthorized());
 }
 @Test void eventFailureRollsBackGroupAndEvent(){int owner=user();int beforeGroups=db.queryForObject("SELECT count(*) FROM group_budgets",Integer.class);int beforeEvents=db.queryForObject("SELECT count(*) FROM trips",Integer.class);org.mockito.Mockito.doThrow(new IllegalStateException("injected")).when(memberRepository).save(org.mockito.ArgumentMatchers.any(GroupBudgetMemberEntity.class));try{var failure=assertThrows(org.springframework.dao.InvalidDataAccessApiUsageException.class,()->events.createTrip(owner,"Rollback",LocalDate.now(),LocalDate.now(),null));assertEquals("injected",failure.getMostSpecificCause().getMessage());}finally{org.mockito.Mockito.reset(memberRepository);}assertEquals(beforeGroups,db.queryForObject("SELECT count(*) FROM group_budgets",Integer.class));assertEquals(beforeEvents,db.queryForObject("SELECT count(*) FROM trips",Integer.class));}
 @Test void validation(){int owner=user();assertThrows(Exception.class,()->groups.create(owner," ","OTHER",null));assertThrows(Exception.class,()->groups.create(owner,"ok","UNKNOWN",null));assertThrows(Exception.class,()->groups.create(owner,"ok","WORK",0L));}

 @Test void membershipOwnershipJsonAcrossStandaloneAndEventRoutes() throws Exception {
  for(boolean linked:List.of(false,true)) {
   int original=user(), successor=user();
   TripEntity event=linked?events.createTrip(original,"Ownership",LocalDate.now(),LocalDate.now(),null):null;
   int group=linked?event.getGroupBudgetId():(Integer)groups.create(original,"Ownership","WORK",null).get("id");
   String groupRoute="/api/group-budgets/"+group;
   java.util.List<String> routes=new java.util.ArrayList<>(List.of(groupRoute));
   if(linked){routes.add("/api/events/"+event.getId());routes.add("/api/trips/"+event.getId());}
   for(String route:routes) assertMembershipJson(route,original,original,1,group);
   String attr=com.budgetbuddy.common.security.AuthenticatedUserResolver.AUTHENTICATED_USER_ID;
   var added=http.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post(groupRoute+"/members").requestAttr(attr,original).contentType("application/json").content("{\"userId\":"+successor+"}")).andExpect(org.springframework.test.web.servlet.result.MockMvcResultMatchers.status().isCreated()).andReturn();
   var json=new com.fasterxml.jackson.databind.ObjectMapper().readTree(added.getResponse().getContentAsString());
   assertEquals("MEMBER",json.path("role").asText());assertFalse(json.path("owner").asBoolean());assertFalse(json.path("isOwner").asBoolean());assertTrue(json.has("isOwner"));
   for(String route:routes)assertMembershipJson(route,original,original,2,group);
   groups.transfer(group,original,successor);
   for(String route:routes)assertMembershipJson(route,successor,successor,2,group);
   if(linked)assertEquals(successor,events.getTripById(event.getId(),successor).getCreatedBy());
  }
 }
 private void assertMembershipJson(String route,int actor,int owner,int size,int group) throws Exception {
  var result=http.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get(route+"/members").requestAttr(com.budgetbuddy.common.security.AuthenticatedUserResolver.AUTHENTICATED_USER_ID,actor)).andExpect(org.springframework.test.web.servlet.result.MockMvcResultMatchers.status().isOk()).andReturn();
  var rows=new com.fasterxml.jackson.databind.ObjectMapper().readTree(result.getResponse().getContentAsString());assertEquals(size,rows.size());
  assertEquals(owner,db.queryForObject("SELECT owner_id FROM group_budgets WHERE id=?",Integer.class,group));
  int owners=0;for(var row:rows){boolean expected=row.path("userId").asInt()==owner;assertEquals(expected?"OWNER":"MEMBER",row.path("role").asText());assertTrue(row.path("owner").isBoolean());assertTrue(row.path("isOwner").isBoolean());assertEquals(expected,row.path("owner").asBoolean());assertEquals(expected,row.path("isOwner").asBoolean());if(expected)owners++;}assertEquals(1,owners);
 }
 @Test void dtoCannotRetainContradictoryOwnerFlag() throws Exception {
  var dto=new com.budgetbuddy.event.dto.TripMemberDto(1,2,"Name","email","MEMBER",true,null);
  var mapper=new com.fasterxml.jackson.databind.ObjectMapper();
  assertFalse(mapper.valueToTree(dto).path("owner").asBoolean());assertFalse(mapper.valueToTree(dto).path("isOwner").asBoolean());
  dto.setRole("OWNER");dto.setOwner(false);assertTrue(mapper.valueToTree(dto).path("owner").asBoolean());assertTrue(mapper.valueToTree(dto).path("isOwner").asBoolean());
  dto.setRole("MEMBER");assertFalse(dto.isOwner());
 }
}
