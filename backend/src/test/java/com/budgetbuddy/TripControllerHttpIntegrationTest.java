package com.budgetbuddy;
import com.budgetbuddy.auth.*;
import com.budgetbuddy.event.*;
import com.budgetbuddy.transaction.*;
import com.budgetbuddy.category.*;
import com.budgetbuddy.common.security.AuthenticatedUserResolver;
import org.junit.jupiter.api.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.jdbc.core.JdbcTemplate;
import java.time.*;
import java.util.*;
import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

/** Real authenticated MVC replacement for the obsolete hand-wired Slice-3B HTTP fixture.
 * Maintains 20 API cases; archive preserves records and wrong-source detach is 409. */
@SpringBootTest(properties={"spring.datasource.url=${BB_TEST_DB_URL}",
 "spring.datasource.username=bb_test","spring.datasource.password=bb_local_acceptance",
 "budgetbuddy.alert-worker.scheduler-enabled=false","budgetbuddy.push.worker-enabled=false",
 "budgetbuddy.push.transport-mode=simulated","budgetbuddy.ai.mode=simulated"})
@AutoConfigureMockMvc
@ActiveProfiles("postgres")
@Transactional
class TripControllerHttpIntegrationTest {
 @Autowired MockMvc http;@Autowired UserRepository users;@Autowired AuthService auth;
 @Autowired TripService events;@Autowired TransactionService expenses;@Autowired TransactionRepository transactions;
 @Autowired CategoryRepository categories;@Autowired JdbcTemplate db;
 @jakarta.persistence.PersistenceContext jakarta.persistence.EntityManager em;
 int owner,member,out;String ot,mt,xt;
 int user(){return users.saveAndFlush(new UserEntity("HTTP fixture",UUID.randomUUID()+"@example.test","hash")).getId();}
 String token(int id){String token=UUID.randomUUID().toString();auth.registerToken(token,id);return "Bearer "+token;}
 @BeforeEach void setup(){owner=user();member=user();out=user();ot=token(owner);mt=token(member);xt=token(out);}
 TripEntity event(){var e=events.createTrip(owner,"HTTP Event",LocalDate.now(),LocalDate.now().plusDays(2),500000L);em.flush();return e;}
 String payload(String name){return "{\"name\":\""+name+"\",\"startDate\":\""+LocalDate.now()+"\",\"endDate\":\""+LocalDate.now().plusDays(2)+"\",\"totalLimit\":500000}";}
 TransactionEntity expense(int recorder){return expenses.createTransaction(new TransactionEntity(recorder,categories.findByUserIdIsNullAndIsActiveTrue().get(0).getId(),100000L,LocalDateTime.now()));}
 @Test void anonymousListDenied()throws Exception{http.perform(get("/api/trips")).andExpect(status().isUnauthorized());}
 @Test void validActorCreatesOwnEvent()throws Exception{http.perform(post("/api/trips").header("Authorization",ot).contentType("application/json").content(payload("Created"))).andExpect(status().isCreated()).andExpect(jsonPath("$.createdBy").value(owner)).andExpect(jsonPath("$.groupBudgetId").isNumber());}
 @Test void trackingOnlyCreate()throws Exception{http.perform(post("/api/trips").header("Authorization",ot).contentType("application/json").content(payload("Tracking").replace("500000","null"))).andExpect(status().isCreated());}
 @Test void outsiderCannotRead()throws Exception{var e=event();http.perform(get("/api/trips/"+e.getId()).header("Authorization",xt)).andExpect(status().isForbidden());}
 @Test void ownerUpdatesAndArchives()throws Exception{var e=event();http.perform(put("/api/trips/"+e.getId()).header("Authorization",ot).contentType("application/json").content(payload("Renamed"))).andExpect(status().isOk()).andExpect(jsonPath("$.name").value("Renamed"));http.perform(delete("/api/trips/"+e.getId()).header("Authorization",ot)).andExpect(status().isNoContent());em.flush();assertNotNull(db.queryForObject("SELECT archived_at FROM trips WHERE id=?",LocalDateTime.class,e.getId()));}
 @Test void activeMemberCanRead()throws Exception{var e=event();events.addMember(e.getId(),owner,member);http.perform(get("/api/trips/"+e.getId()).header("Authorization",mt)).andExpect(status().isOk());}
 @Test void memberCannotUpdate()throws Exception{var e=event();events.addMember(e.getId(),owner,member);http.perform(put("/api/trips/"+e.getId()).header("Authorization",mt).contentType("application/json").content(payload("Denied"))).andExpect(status().isForbidden());}
 @Test void ownerAddsMember()throws Exception{var e=event();http.perform(post("/api/trips/"+e.getId()+"/members").header("Authorization",ot).contentType("application/json").content("{\"userId\":"+member+"}")).andExpect(status().isCreated());}
 @Test void memberCannotAddOtherMember()throws Exception{var e=event();events.addMember(e.getId(),owner,member);http.perform(post("/api/trips/"+e.getId()+"/members").header("Authorization",mt).contentType("application/json").content("{\"userId\":"+out+"}")).andExpect(status().isForbidden());}
 @Test void duplicateMemberConflicts()throws Exception{var e=event();events.addMember(e.getId(),owner,member);http.perform(post("/api/trips/"+e.getId()+"/members").header("Authorization",ot).contentType("application/json").content("{\"userId\":"+member+"}")).andExpect(status().isConflict());}
 @Test void memberLeaveRevokesBroadAccess()throws Exception{var e=event();events.addMember(e.getId(),owner,member);http.perform(post("/api/trips/"+e.getId()+"/leave").header("Authorization",mt)).andExpect(status().isNoContent());http.perform(get("/api/trips/"+e.getId()).header("Authorization",mt)).andExpect(status().isForbidden());}
 @Test void ownerCannotLeaveWithoutTransfer()throws Exception{var e=event();http.perform(post("/api/trips/"+e.getId()+"/leave").header("Authorization",ot)).andExpect(status().isConflict());}
 @Test void ownerChangesLimit()throws Exception{var e=event();http.perform(put("/api/trips/"+e.getId()+"/budget").header("Authorization",ot).contentType("application/json").content("{\"totalLimit\":700000}")).andExpect(status().isOk());}
 @Test void attachAndDetachOwnExpense()throws Exception{var e=event();var t=expense(owner);http.perform(post("/api/trips/"+e.getId()+"/transactions/"+t.getId()).header("Authorization",ot)).andExpect(status().isOk()).andExpect(jsonPath("$.groupBudgetId").value(e.getGroupBudgetId()));http.perform(delete("/api/trips/"+e.getId()+"/transactions/"+t.getId()).header("Authorization",ot)).andExpect(status().isNoContent());}
 @Test void cannotAttachAnotherRecordersExpense()throws Exception{var e=event();events.addMember(e.getId(),owner,member);var t=expense(member);http.perform(post("/api/trips/"+e.getId()+"/transactions/"+t.getId()).header("Authorization",ot)).andExpect(status().isForbidden());}
 @Test void invalidDatesRejected()throws Exception{http.perform(post("/api/trips").header("Authorization",ot).contentType("application/json").content("{\"name\":\"Invalid\",\"startDate\":\"2026-12-05\",\"endDate\":\"2026-12-01\"}")).andExpect(status().isBadRequest());}
 @Test void archiveKeepsExpenseMirror()throws Exception{var e=event();var t=expense(owner);events.attachTransaction(e.getId(),t.getId(),owner);http.perform(delete("/api/trips/"+e.getId()).header("Authorization",ot)).andExpect(status().isNoContent());em.flush();em.clear();var kept=transactions.findById(t.getId()).orElseThrow();assertEquals(e.getId(),kept.getTripId());assertEquals(e.getGroupBudgetId(),kept.getGroupBudgetId());}
 @Test void spoofedOwnerIgnored()throws Exception{http.perform(post("/api/trips").header("Authorization",ot).contentType("application/json").content(payload("Spoof").replace("\"totalLimit\":500000","\"totalLimit\":500000,\"createdBy\":"+out))).andExpect(status().isCreated()).andExpect(jsonPath("$.createdBy").value(owner));}
 @Test void invalidBearerCannotUseUserIdFallback()throws Exception{http.perform(get("/api/trips?userId="+owner).header("Authorization","Bearer invalid")).andExpect(status().isUnauthorized());}
 @Test void staleDetachConflictsAndKeepsCurrentGroup()throws Exception{var a=event();var b=event();var t=expense(owner);events.attachTransaction(b.getId(),t.getId(),owner);http.perform(delete("/api/trips/"+a.getId()+"/transactions/"+t.getId()).header("Authorization",ot)).andExpect(status().isConflict());assertEquals(b.getGroupBudgetId(),transactions.findById(t.getId()).orElseThrow().getGroupBudgetId());http.perform(delete("/api/trips/"+b.getId()+"/transactions/"+t.getId()).header("Authorization",ot)).andExpect(status().isNoContent());}
}
