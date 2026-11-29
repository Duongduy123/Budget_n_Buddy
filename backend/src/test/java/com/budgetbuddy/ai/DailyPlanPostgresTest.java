package com.budgetbuddy.ai;

import com.budgetbuddy.ai.dto.*;
import com.budgetbuddy.auth.*;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.jdbc.core.JdbcTemplate;
import java.time.LocalDate;
import java.util.*;
import java.util.concurrent.*;
import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest(properties={
 "spring.datasource.url=${BB_TEST_DB_URL:jdbc:postgresql://localhost:55432/bb_test}",
 "spring.datasource.username=${BB_TEST_DB_USER:bb_test}","spring.datasource.password=${BB_TEST_DB_PASSWORD:bb_local_acceptance}",
 "budgetbuddy.alert-worker.scheduler-enabled=false","budgetbuddy.push.worker-enabled=false",
 "budgetbuddy.push.transport-mode=simulated","budgetbuddy.ai.mode=simulated"})
@ActiveProfiles("postgres")
class DailyPlanPostgresTest {
    @Autowired DailyPlanService service;
    @Autowired UserRepository users;
    @Autowired JdbcTemplate jdbc;
    @Autowired org.springframework.transaction.PlatformTransactionManager txManager;
    int actor() { return users.saveAndFlush(new UserEntity("Plan test",UUID.randomUUID()+"@test.invalid","hash")).getId(); }
    DailyItineraryDto proposal(String name,long amount,long budget) {
        var item=new DailyItineraryItemDto(); item.setActivityTitle(name); item.setTimeSlot("12:00");
        item.setCategoryId(jdbc.queryForObject("SELECT min(id) FROM categories WHERE user_id IS NULL AND is_active",Integer.class));
        item.setEstimatedAmount(amount);
        return new DailyItineraryDto("Day",budget,amount,List.of(item));
    }
    DailyPlanService.Receipt save(int actor,DailyPlanService.Mode mode,Long version,String key,DailyItineraryDto dto) {
        return service.savePlan(actor,LocalDate.of(2026,11,29),mode,version,key,dto);
    }
    List<Map<String,Object>> snapshot(int plan) {
        return jdbc.queryForList("SELECT activity_title,estimated_amount,id FROM daily_plan_items WHERE plan_id=? ORDER BY id",plan);
    }
    @Test void appendReplayConsentBudgetAndHistoryAreProtected() {
        int actor=actor(); var original=save(actor,DailyPlanService.Mode.CREATE,null,"create",proposal("Lunch",100,500));
        var append=proposal("Game",150,500);
        var receipt=save(actor,DailyPlanService.Mode.APPEND,0L,"append",append);
        assertEquals(receipt,save(actor,DailyPlanService.Mode.APPEND,0L,"append",append));
        assertEquals(2,snapshot(original.planId()).size());
        assertEquals(250L,jdbc.queryForObject("SELECT allocated_amount FROM daily_plans WHERE id=?",Long.class,original.planId()));
        assertEquals("IDEMPOTENCY_CONFLICT",assertThrows(PlanConflictException.class,()->save(actor,DailyPlanService.Mode.APPEND,0L,"append",proposal("Other",150,500))).code());
        assertEquals("PLAN_STALE",assertThrows(PlanConflictException.class,()->save(actor,DailyPlanService.Mode.REPLACE,0L,"old",append)).code());
        assertEquals("PLAN_BUDGET_EXCEEDED",assertThrows(PlanConflictException.class,()->save(actor,DailyPlanService.Mode.APPEND,1L,"over",proposal("More",300,500))).code());
        jdbc.update("UPDATE daily_plan_items SET is_completed=true WHERE plan_id=?",original.planId());
        assertEquals("PLAN_HAS_HISTORY",assertThrows(PlanConflictException.class,()->save(actor,DailyPlanService.Mode.REPLACE,1L,"replace",append)).code());
        assertEquals(2,jdbc.queryForObject("SELECT count(*) FROM daily_plan_requests WHERE user_id=?",Integer.class,actor));
        assertThrows(NoSuchElementException.class,()->service.receipt(actor(),"append"));
    }
    List<Object> race(Callable<Object> a,Callable<Object> b) throws Exception {
        var pool=Executors.newFixedThreadPool(2); var ready=new CountDownLatch(2); var go=new CountDownLatch(1);
        try {
            List<Future<Object>> jobs=new ArrayList<>();
            for(var task:List.of(a,b)) jobs.add(pool.submit(()->{ ready.countDown(); assertTrue(go.await(5,TimeUnit.SECONDS));
                try { return task.call(); } catch(PlanConflictException ex) { return ex.code(); } }));
            assertTrue(ready.await(5,TimeUnit.SECONDS)); go.countDown();
            return List.of(jobs.get(0).get(10,TimeUnit.SECONDS),jobs.get(1).get(10,TimeUnit.SECONDS));
        } finally { go.countDown(); pool.shutdownNow(); }
    }
    @Test void concurrentCreateProducesOnePlanAndOneConflict() throws Exception {
        int actor=actor();
        var result=race(()->save(actor,DailyPlanService.Mode.CREATE,null,"a",proposal("A",100,500)),
                ()->save(actor,DailyPlanService.Mode.CREATE,null,"b",proposal("B",200,500)));
        assertEquals(1,result.stream().filter(x->x instanceof DailyPlanService.Receipt).count());
        assertTrue(result.contains("PLAN_ALREADY_EXISTS"));
        assertEquals(1,jdbc.queryForObject("SELECT count(*) FROM daily_plans WHERE user_id=?",Integer.class,actor));
        assertEquals(1,jdbc.queryForObject("SELECT count(*) FROM daily_plan_requests WHERE user_id=?",Integer.class,actor));
    }
    @Test void secondCreateWaitsForTheFirstTransactionToCommit() throws Exception {
        int actor=actor(); var saved=new CountDownLatch(1);var release=new CountDownLatch(1);var entered=new CountDownLatch(1);
        var pool=Executors.newFixedThreadPool(2);
        try {
            var first=pool.submit(()->new org.springframework.transaction.support.TransactionTemplate(txManager).execute(status->{
                var result=save(actor,DailyPlanService.Mode.CREATE,null,"first",proposal("First",100,500));
                saved.countDown();
                try { assertTrue(release.await(5,TimeUnit.SECONDS)); } catch(InterruptedException ex) { throw new RuntimeException(ex); }
                return result;
            }));
            assertTrue(saved.await(5,TimeUnit.SECONDS));
            var second=pool.submit(()->{ entered.countDown();return save(actor,DailyPlanService.Mode.CREATE,null,"second",proposal("Second",200,500)); });
            assertTrue(entered.await(5,TimeUnit.SECONDS));
            assertThrows(TimeoutException.class,()->second.get(200,TimeUnit.MILLISECONDS));
            release.countDown();first.get(5,TimeUnit.SECONDS);
            var failure=assertThrows(ExecutionException.class,()->second.get(5,TimeUnit.SECONDS));
            assertEquals("PLAN_ALREADY_EXISTS",((PlanConflictException)failure.getCause()).code());
            assertEquals(1,jdbc.queryForObject("SELECT count(*) FROM daily_plans WHERE user_id=?",Integer.class,actor));
        } finally { release.countDown();pool.shutdownNow(); }
    }
    @Test void concurrentReplacementNeverMixesItemsAndDuplicateAppendExecutesOnce() throws Exception {
        int actor=actor(); var plan=save(actor,DailyPlanService.Mode.CREATE,null,"create",proposal("Old",50,500));
        var result=race(()->save(actor,DailyPlanService.Mode.REPLACE,0L,"a",proposal("A",100,500)),
                ()->save(actor,DailyPlanService.Mode.REPLACE,0L,"b",proposal("B",200,500)));
        assertTrue(result.contains("PLAN_STALE")); assertEquals(1,snapshot(plan.planId()).size());
        var row=snapshot(plan.planId()).get(0);
        assertEquals(row.get("estimated_amount"),jdbc.queryForObject("SELECT allocated_amount FROM daily_plans WHERE id=?",Long.class,plan.planId()));
        var append=proposal("Append",100,500);
        result=race(()->save(actor,DailyPlanService.Mode.APPEND,1L,"same",append),()->save(actor,DailyPlanService.Mode.APPEND,1L,"same",append));
        assertEquals(result.get(0),result.get(1)); assertEquals(2,snapshot(plan.planId()).size());
    }
    @Test void databaseFailureAfterDeletionRollsBackThenSameKeyCanRetry() {
        int actor=actor();var plan=save(actor,DailyPlanService.Mode.CREATE,null,"create",proposal("Old",50,500));
        var before=snapshot(plan.planId());
        String function="plan_failure_"+actor;
        jdbc.execute("CREATE FUNCTION "+function+"() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN IF NEW.plan_id="+plan.planId()+" AND NEW.activity_title='FAIL_INSERT' THEN RAISE EXCEPTION 'synthetic failure'; END IF; RETURN NEW; END $$");
        jdbc.execute("CREATE TRIGGER "+function+" BEFORE INSERT ON daily_plan_items FOR EACH ROW EXECUTE FUNCTION "+function+"()");
        var replacement=proposal("FAIL_INSERT",100,500);
        try {
            assertThrows(RuntimeException.class,()->save(actor,DailyPlanService.Mode.REPLACE,0L,"retry",replacement));
            assertEquals(before,snapshot(plan.planId()));
            assertEquals(0L,jdbc.queryForObject("SELECT version FROM daily_plans WHERE id=?",Long.class,plan.planId()));
            assertEquals(50L,jdbc.queryForObject("SELECT allocated_amount FROM daily_plans WHERE id=?",Long.class,plan.planId()));
            assertEquals(0,jdbc.queryForObject("SELECT count(*) FROM daily_plan_requests WHERE user_id=? AND request_key='retry'",Integer.class,actor));
        } finally {
            jdbc.execute("DROP TRIGGER "+function+" ON daily_plan_items"); jdbc.execute("DROP FUNCTION "+function+"()");
        }
        var receipt=save(actor,DailyPlanService.Mode.REPLACE,0L,"retry",replacement);
        assertEquals(receipt,save(actor,DailyPlanService.Mode.REPLACE,0L,"retry",replacement));
        assertEquals(1,snapshot(plan.planId()).size());
    }
}
