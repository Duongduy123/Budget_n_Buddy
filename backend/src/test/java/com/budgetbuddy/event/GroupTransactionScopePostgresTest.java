package com.budgetbuddy.event;
import com.budgetbuddy.auth.*;
import com.budgetbuddy.transaction.*;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.jdbc.core.JdbcTemplate;
import java.time.*;import java.util.*;
import static org.junit.jupiter.api.Assertions.*;
@SpringBootTest(properties={"spring.datasource.url=${BB_TEST_DB_URL}","spring.datasource.username=bb_test","spring.datasource.password=bb_local_acceptance","budgetbuddy.alert-worker.scheduler-enabled=false","budgetbuddy.push.worker-enabled=false","budgetbuddy.push.transport-mode=simulated","budgetbuddy.ai.mode=simulated"})
@ActiveProfiles("postgres")
class GroupTransactionScopePostgresTest {
 @Autowired TransactionService expenses;@Autowired TripService events;@Autowired GroupBudgetService groups;@Autowired UserRepository users;@Autowired JdbcTemplate db;
 int user(){return users.saveAndFlush(new UserEntity("Scope",UUID.randomUUID()+"@test.invalid","unused")).getId();}
 TransactionEntity input(int user){return new TransactionEntity(user,db.queryForObject("SELECT id FROM categories WHERE user_id IS NULL LIMIT 1",Integer.class),40000L,LocalDateTime.now(),"Scope","MANUAL",null);}
 @Test void normalizedEventScopesAndMovesPreserveHistoryAndWallet(){
 int actor=user(),member=user();var a=events.createTrip(actor,"A",LocalDate.now(),LocalDate.now(),null);var b=events.createTrip(actor,"B",LocalDate.now(),LocalDate.now(),null);events.addMember(a.getId(),actor,member);events.addMember(b.getId(),actor,member);
 int wallet=db.queryForObject("INSERT INTO wallets(user_id,name,balance) VALUES (?,'Scope wallet',200000) RETURNING id",Integer.class,actor);
 var create=input(actor);create.setGroupBudgetId(a.getGroupBudgetId());create.setWalletId(wallet);var saved=expenses.createTransaction(create);assertEquals(a.getId(),saved.getTripId());assertEquals(a.getGroupBudgetId(),saved.getGroupBudgetId());
 var oldSplits=db.queryForList("SELECT id FROM event_expense_splits WHERE transaction_id=?",Integer.class,saved.getId());
 var omitted=new TransactionEntity();omitted.setNote("Updated");assertEquals(a.getGroupBudgetId(),expenses.updateTransaction(saved.getId(),omitted,actor).getGroupBudgetId());
 var move=new TransactionEntity();move.setGroupBudgetId(b.getGroupBudgetId());var moved=expenses.updateTransaction(saved.getId(),move,actor);assertEquals(b.getId(),moved.getTripId());
 for(int id:oldSplits){assertEquals(a.getId(),db.queryForObject("SELECT trip_id FROM event_expense_splits WHERE id=?",Integer.class,id));assertNotNull(db.queryForObject("SELECT retired_at FROM event_expense_splits WHERE id=?",java.sql.Timestamp.class,id));}
 assertEquals(160000L,db.queryForObject("SELECT balance FROM wallets WHERE id=?",Long.class,wallet));
 var detach=new TransactionEntity();detach.setGroupBudgetId(null);assertNull(expenses.updateTransaction(saved.getId(),detach,actor).getTripId());assertEquals(160000L,db.queryForObject("SELECT balance FROM wallets WHERE id=?",Long.class,wallet));
 events.attachTransaction(a.getId(),saved.getId(),actor);assertEquals(a.getGroupBudgetId(),expenses.getTransactionById(saved.getId()).orElseThrow().getGroupBudgetId());events.detachTransaction(a.getId(),saved.getId(),actor);assertNull(expenses.getTransactionById(saved.getId()).orElseThrow().getGroupBudgetId());
 }
 @Test void legacyDualConflictsStandaloneAndAuthorization(){int actor=user(),outsider=user();var a=events.createTrip(actor,"A",LocalDate.now(),LocalDate.now(),null);var b=events.createTrip(actor,"B",LocalDate.now(),LocalDate.now(),null);
 var legacy=input(actor);legacy.setTripId(a.getId());assertEquals(a.getGroupBudgetId(),expenses.createTransaction(legacy).getGroupBudgetId());
 var dual=input(actor);dual.setTripId(a.getId());dual.setGroupBudgetId(a.getGroupBudgetId());assertEquals(a.getId(),expenses.createTransaction(dual).getTripId());
 var conflict=input(actor);conflict.setTripId(a.getId());conflict.setGroupBudgetId(b.getGroupBudgetId());assertThrows(org.springframework.web.server.ResponseStatusException.class,()->expenses.createTransaction(conflict));
 var mixed=input(actor);mixed.setTripId(null);mixed.setGroupBudgetId(a.getGroupBudgetId());assertThrows(org.springframework.web.server.ResponseStatusException.class,()->expenses.createTransaction(mixed));
 int standalone=(Integer)groups.create(actor,"Off","WORK",null).get("id");var off=input(actor);off.setGroupBudgetId(standalone);var failure=assertThrows(org.springframework.web.server.ResponseStatusException.class,()->expenses.createTransaction(off));assertEquals("GROUP_FINANCE_NOT_ENABLED",failure.getReason());
 var unauthorized=input(outsider);unauthorized.setGroupBudgetId(a.getGroupBudgetId());assertThrows(SecurityException.class,()->expenses.createTransaction(unauthorized));
 var personal=input(actor);personal.setGroupBudgetId(null);assertNull(expenses.createTransaction(personal).getTripId());
 assertThrows(org.springframework.dao.DataAccessException.class,()->db.update("UPDATE transactions SET group_budget_id=? WHERE id=?",b.getGroupBudgetId(),legacy.getId()));assertThrows(org.springframework.dao.DataAccessException.class,()->db.update("UPDATE transactions SET trip_id=NULL WHERE id=?",legacy.getId()));
 }

 @Test void settledExpenseCannotMoveOrDetach(){int actor=user(),member=user();var a=events.createTrip(actor,"Locked",LocalDate.now(),LocalDate.now(),null);var b=events.createTrip(actor,"Target",LocalDate.now(),LocalDate.now(),null);events.addMember(a.getId(),actor,member);var input=input(actor);input.setTripId(a.getId());var saved=expenses.createTransaction(input);
 db.update("UPDATE event_expense_splits SET is_settled=true,settled_at=CURRENT_TIMESTAMP WHERE transaction_id=? AND user_id=?",saved.getId(),member);
 var before=db.queryForList("SELECT id,trip_id,retired_at FROM event_expense_splits WHERE transaction_id=? ORDER BY id",saved.getId());
 var move=new TransactionEntity();move.setGroupBudgetId(b.getGroupBudgetId());assertThrows(IllegalStateException.class,()->expenses.updateTransaction(saved.getId(),move,actor));assertThrows(IllegalStateException.class,()->events.detachTransaction(a.getId(),saved.getId(),actor));assertEquals(before,db.queryForList("SELECT id,trip_id,retired_at FROM event_expense_splits WHERE transaction_id=? ORDER BY id",saved.getId()));assertEquals(a.getGroupBudgetId(),expenses.getTransactionById(saved.getId()).orElseThrow().getGroupBudgetId());
 }
}
