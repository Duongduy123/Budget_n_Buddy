package com.budgetbuddy;

import com.budgetbuddy.auth.*;
import com.budgetbuddy.category.*;
import com.budgetbuddy.event.*;
import com.budgetbuddy.transaction.*;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;
import java.time.*;
import java.util.*;
import static org.junit.jupiter.api.Assertions.*;

/**
 * Replaces the Slice-3B hand-wired service fixture with actual transactional beans.
 * Approved GB archive semantics preserve members, limits, expense scope and history.
 * The former physical-delete assertions are now explicit preservation assertions.
 */
@SpringBootTest(properties={"spring.datasource.url=${BB_TEST_DB_URL}",
 "spring.datasource.username=bb_test","spring.datasource.password=bb_local_acceptance",
 "budgetbuddy.alert-worker.scheduler-enabled=false","budgetbuddy.push.worker-enabled=false",
 "budgetbuddy.push.transport-mode=simulated","budgetbuddy.ai.mode=simulated"})
@ActiveProfiles("postgres")
@Transactional
class TripAndGroupBudgetServiceIntegrationTest {
 @jakarta.persistence.PersistenceContext jakarta.persistence.EntityManager em;
 @Autowired UserRepository users;
 @Autowired CategoryRepository categories;
 @Autowired TripService events;
 @Autowired TransactionService expenses;
 @Autowired TransactionRepository transactions;
 @Autowired GroupBudgetMemberRepository members;
 @Autowired JdbcTemplate db;
 int user(){return users.saveAndFlush(new UserEntity("Legacy service",UUID.randomUUID()+"@example.test","hash")).getId();}
 int category(){return categories.findByUserIdIsNullAndIsActiveTrue().get(0).getId();}
 TripEntity event(int owner,Long limit){var e=events.createTrip(owner,"Event",LocalDate.now(),LocalDate.now().plusDays(1),limit);em.flush();return e;}
 TransactionEntity expense(int owner){return expenses.createTransaction(new TransactionEntity(owner,category(),100000L,LocalDateTime.now()));}
 int count(String table){return db.queryForObject("SELECT count(*) FROM "+table,Integer.class);}
 @Test void atomicCreationHasMatchingOwnerAndGroup(){
  int owner=user();var e=event(owner,1000000L);
  assertEquals(owner,e.getCreatedBy());assertEquals(owner,db.queryForObject("SELECT owner_id FROM group_budgets WHERE id=?",Integer.class,e.getGroupBudgetId()));
  assertEquals(1,db.queryForObject("SELECT count(*) FROM group_budget_members WHERE group_budget_id=? AND user_id=? AND role='OWNER' AND left_at IS NULL",Integer.class,e.getGroupBudgetId(),owner));
 }
 @Test void invalidCreationLeavesNoGroupOrEvent(){
  int owner=user(),g=count("group_budgets"),t=count("trips");
  assertThrows(IllegalArgumentException.class,()->events.createTrip(owner,"Invalid",LocalDate.now().plusDays(1),LocalDate.now(),null));
  assertEquals(g,count("group_budgets"));assertEquals(t,count("trips"));
 }
 @Test void trackingOnlyHasNullLimit(){int owner=user();var e=event(owner,null);assertNull(db.queryForObject("SELECT total_limit FROM group_budgets WHERE id=?",Long.class,e.getGroupBudgetId()));}
 @Test void activeMemberCanReadAndOutsiderCannot(){int owner=user(),member=user(),out=user();var e=event(owner,null);events.addMember(e.getId(),owner,member);assertEquals(e.getId(),events.getTripById(e.getId(),member).getId());assertThrows(SecurityException.class,()->events.getTripById(e.getId(),out));}
 @Test void memberCannotChangeLimits(){int owner=user(),member=user();var e=event(owner,500000L);events.addMember(e.getId(),owner,member);assertThrows(SecurityException.class,()->events.updateGroupBudgetLimit(e.getId(),member,900000L));assertEquals(500000L,db.queryForObject("SELECT total_limit FROM group_budgets WHERE id=?",Long.class,e.getGroupBudgetId()));}
 @Test void duplicateMembershipDoesNotDuplicateRows(){int owner=user(),member=user();var e=event(owner,null);events.addMember(e.getId(),owner,member);assertThrows(IllegalStateException.class,()->events.addMember(e.getId(),owner,member));assertEquals(2,members.findByGroupBudgetIdAndLeftAtIsNull(e.getGroupBudgetId()).size());}
 @Test void departedMemberCannotReadBroadWorkspace(){int owner=user(),member=user();var e=event(owner,null);events.addMember(e.getId(),owner,member);events.leaveTrip(e.getId(),member);assertThrows(SecurityException.class,()->events.getTripById(e.getId(),member));assertEquals(2,members.findByGroupBudgetId(e.getGroupBudgetId()).size());}
 @Test void rejoinReactivatesSameMembership(){int owner=user(),member=user();var e=event(owner,null);events.addMember(e.getId(),owner,member);events.leaveTrip(e.getId(),member);events.addMember(e.getId(),owner,member);assertEquals(2,members.findByGroupBudgetIdAndLeftAtIsNull(e.getGroupBudgetId()).size());}
 @Test void soleOwnerCannotLeave(){int owner=user();var e=event(owner,null);assertThrows(IllegalStateException.class,()->events.leaveTrip(e.getId(),owner));assertEquals(1,members.findByGroupBudgetIdAndLeftAtIsNull(e.getGroupBudgetId()).size());}
 @Test void zeroLimitRejected(){int owner=user();var e=event(owner,null);assertThrows(IllegalArgumentException.class,()->events.updateGroupBudgetLimit(e.getId(),owner,0L));}
 @Test void privateCategoryCannotBecomeAnotherOwnersLimit(){int owner=user(),other=user();var e=event(owner,null);var privateCategory=categories.saveAndFlush(new CategoryEntity(other,"Private",true));assertThrows(SecurityException.class,()->events.setGroupCategoryLimit(e.getId(),owner,privateCategory.getId(),100000L));}
 @Test void attachAndDetachMaintainCanonicalScope(){int owner=user();var e=event(owner,null);var t=expense(owner);events.attachTransaction(e.getId(),t.getId(),owner);assertEquals(e.getGroupBudgetId(),transactions.findById(t.getId()).orElseThrow().getGroupBudgetId());events.detachTransaction(e.getId(),t.getId(),owner);var detached=transactions.findById(t.getId()).orElseThrow();assertNull(detached.getTripId());assertNull(detached.getGroupBudgetId());}
 @Test void anotherRecorderCannotAttachExpense(){int owner=user(),member=user();var e=event(owner,null);events.addMember(e.getId(),owner,member);var t=expense(member);assertThrows(SecurityException.class,()->events.attachTransaction(e.getId(),t.getId(),owner));assertNull(transactions.findById(t.getId()).orElseThrow().getGroupBudgetId());}
 @Test void outsiderCannotAttachExpense(){int owner=user(),out=user();var e=event(owner,null);var t=expense(out);assertThrows(SecurityException.class,()->events.attachTransaction(e.getId(),t.getId(),out));assertNull(transactions.findById(t.getId()).orElseThrow().getGroupBudgetId());}
 @Test void archivePreservesExpenseAndTripMirror(){int owner=user();var e=event(owner,null);var t=expense(owner);events.attachTransaction(e.getId(),t.getId(),owner);events.deleteTrip(e.getId(),owner);em.flush();var kept=transactions.findById(t.getId()).orElseThrow();assertEquals(e.getId(),kept.getTripId());assertEquals(e.getGroupBudgetId(),kept.getGroupBudgetId());assertEquals(100000L,kept.getAmount());}
 @Test void archivePairsEventAndGroup(){int owner=user();var e=event(owner,null);events.deleteTrip(e.getId(),owner);em.flush();assertEquals(1,db.queryForObject("SELECT count(*) FROM trips t JOIN group_budgets g ON g.id=t.group_budget_id WHERE t.id=? AND t.archived_at IS NOT NULL AND g.archived_at IS NOT NULL",Integer.class,e.getId()));}
 @Test void archiveRetainsMembershipAndLimits(){int owner=user();var e=event(owner,null);events.setGroupCategoryLimit(e.getId(),owner,category(),100000L);events.deleteTrip(e.getId(),owner);em.flush();assertEquals(1,db.queryForObject("SELECT count(*) FROM group_budget_members WHERE group_budget_id=?",Integer.class,e.getGroupBudgetId()));assertEquals(1,db.queryForObject("SELECT count(*) FROM group_budget_category_limits WHERE group_budget_id=?",Integer.class,e.getGroupBudgetId()));}
 @Test void incompleteWriterCannotBypassValidation(){int owner=user();var writer=new TransactionService(transactions,categories);assertThrows(IllegalStateException.class,()->writer.createTransaction(new TransactionEntity(owner,category(),50000L,LocalDateTime.now())));}
 @Test void negativeExpenseIsRejectedWithoutRows(){int owner=user(),before=count("transactions");assertThrows(IllegalArgumentException.class,()->expenses.createTransaction(new TransactionEntity(owner,category(),-1L,LocalDateTime.now())));assertEquals(before,count("transactions"));}
}
