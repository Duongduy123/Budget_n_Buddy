package com.budgetbuddy.event;

import com.budgetbuddy.auth.UserEntity;
import com.budgetbuddy.auth.UserRepository;
import com.budgetbuddy.event.dto.EventMemberSummaryDto;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;

import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;

/**
 * GB-05A: the member summary is produced by the canonical SQL read service, so this legacy scenario now runs on
 * real PostgreSQL. Legacy expenses are represented the way migrated data exists (Event/group scope present, no
 * allocation rows), which is exactly what the financial data review view reports.
 */
@SpringBootTest(properties = {"spring.datasource.url=${BB_TEST_DB_URL}", "spring.datasource.username=bb_test",
        "spring.datasource.password=bb_local_acceptance", "budgetbuddy.alert-worker.scheduler-enabled=false",
        "budgetbuddy.push.worker-enabled=false", "budgetbuddy.push.transport-mode=simulated",
        "budgetbuddy.ai.mode=simulated"})
@ActiveProfiles("postgres")
class EventMemberSummaryTest {
    @Autowired UserRepository users;
    @Autowired TripService events;
    @Autowired JdbcTemplate db;

    int user(String name) { return users.saveAndFlush(new UserEntity(name, UUID.randomUUID() + "@summary.invalid", "unused")).getId(); }

    @Test
    @DisplayName("Legacy expenses remain unallocated without fabricated participant shares")
    void testMemberSummariesNetBalance() {
        int alice = user("Alice"), bob = user("Bob");
        var event = events.createTrip(alice, "Team Boardgame", LocalDate.now(), LocalDate.now(), null);
        events.addMember(event.getId(), alice, bob);
        int group = event.getGroupBudgetId(), category = db.queryForObject("SELECT id FROM categories WHERE user_id IS NULL LIMIT 1", Integer.class);
        for (long[] legacy : new long[][]{{alice, 300000}, {bob, 100000}})
            db.update("INSERT INTO transactions(user_id,paid_by_user_id,category_id,amount,date,trip_id,group_budget_id) VALUES (?,?,?,?,CURRENT_TIMESTAMP,?,?)",
                    legacy[0], legacy[0], category, legacy[1], event.getId(), group);

        List<EventMemberSummaryDto> summaries = events.getMemberSummaries(event.getId(), alice);
        assertEquals(2, summaries.size());
        var a = summaries.stream().filter(s -> s.getUserId() == alice).findFirst().orElseThrow();
        var b = summaries.stream().filter(s -> s.getUserId() == bob).findFirst().orElseThrow();

        // Existing transactions without allocation retain paid totals and expose unallocated amounts.
        assertEquals(300000L, a.getTotalPaid());
        assertEquals(0L, a.getFairShare());
        assertEquals(300000L, a.getUnallocatedAmount());
        assertEquals(300000L, a.getNetBalance());
        assertEquals(100000L, b.getTotalPaid());
        assertEquals(0L, b.getFairShare());
        assertEquals(100000L, b.getUnallocatedAmount());
        assertEquals(100000L, b.getNetBalance());
        assertEquals(0L, a.getOutstandingPayable() + a.getOutstandingReceivable() + b.getOutstandingPayable() + b.getOutstandingReceivable(),
                "no debt is fabricated from unallocated legacy expenses");
    }
}
