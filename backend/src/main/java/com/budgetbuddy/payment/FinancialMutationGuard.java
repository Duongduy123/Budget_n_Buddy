package com.budgetbuddy.payment;

import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import java.util.*;

/**
 * Acquire user rows in ascending order before event, expense and wallet locks.
 * Historical members are included so account closure and settlements coordinate.
 * A changed discovery snapshot aborts before any financial mutation; the caller can retry.
 */
@Service
@Transactional(propagation = Propagation.MANDATORY)
public class FinancialMutationGuard {
    private final NamedParameterJdbcTemplate jdbc;
    public FinancialMutationGuard(NamedParameterJdbcTemplate jdbc) { this.jdbc = jdbc; }

    public void forUser(Integer userId) {
        lockScope(List.of(), Collections.singletonList(userId), List.of());
        requireActive(userId);
    }

    public void forEvent(Integer eventId, Integer actorId, Integer... additionalUsers) {
        List<Integer> users = new ArrayList<>(Arrays.asList(additionalUsers));
        users.add(actorId);
        lockScope(Collections.singletonList(eventId), users, List.of());
        requireActive(actorId);
        if (Boolean.TRUE.equals(jdbc.queryForObject("SELECT EXISTS (SELECT 1 FROM trips WHERE id=:id AND archived_at IS NOT NULL)",
                Map.of("id", eventId), Boolean.class))) throw new IllegalStateException("Event is archived");
    }

    public void forExpense(Integer expenseId, Integer targetEventId) {
        lockScope(Collections.singletonList(targetEventId), List.of(), Collections.singletonList(expenseId));
    }

    public void forExpenseActor(Integer expenseId, Integer targetEventId, Integer actorId) {
        if (actorId == null) throw new SecurityException("Authenticated actor required");
        lockScope(Collections.singletonList(targetEventId), List.of(actorId), Collections.singletonList(expenseId));
        requireActive(actorId);
    }

    public void forNewExpense(Integer eventId, Integer payerId) {
        lockScope(Collections.singletonList(eventId), Collections.singletonList(payerId), List.of());
        requireActive(payerId);
    }

    public void forAccountClosure(int userId) {
        List<Integer> events = jdbc.queryForList("""
            SELECT t.id FROM trips t WHERE t.created_by=:id
            OR EXISTS (SELECT 1 FROM group_budget_members m WHERE m.group_budget_id=t.group_budget_id AND m.user_id=:id)
            OR EXISTS (SELECT 1 FROM transactions x WHERE x.trip_id=t.id AND (x.user_id=:id OR x.paid_by_user_id=:id))
            OR EXISTS (SELECT 1 FROM event_expense_splits s WHERE s.trip_id=t.id AND s.user_id=:id)
            """, Map.of("id", userId), Integer.class);
        lockScope(events, List.of(userId), List.of());
        requireActive(userId);
    }

    public void lockScope(Collection<Integer> suppliedEvents, Collection<Integer> suppliedUsers,
                          Collection<Integer> expenseIds) {
        if (!org.springframework.transaction.support.TransactionSynchronizationManager.isActualTransactionActive()) {
            throw new IllegalStateException("Financial mutations require a database transaction");
        }
        Scope before = discover(suppliedEvents, suppliedUsers, expenseIds);
        if (!before.users.isEmpty()) jdbc.queryForList(
                "SELECT id FROM users WHERE id IN (:ids) ORDER BY id FOR UPDATE",
                Map.of("ids", before.users), Integer.class);
        if (!before.groups.isEmpty()) jdbc.queryForList(
                "SELECT id FROM group_budgets WHERE id IN (:ids) ORDER BY id FOR UPDATE",
                Map.of("ids", before.groups), Integer.class);
        if (!before.events.isEmpty()) jdbc.queryForList(
                "SELECT id FROM trips WHERE id IN (:ids) ORDER BY id FOR UPDATE",
                Map.of("ids", before.events), Integer.class);
        Scope after = discover(suppliedEvents, suppliedUsers, expenseIds);
        if (!before.equals(after)) throw new IllegalStateException("Financial participants changed; retry the operation");
    }

    private record Scope(SortedSet<Integer> events, SortedSet<Integer> users, SortedSet<Integer> groups) {}

    private Scope discover(Collection<Integer> events, Collection<Integer> users, Collection<Integer> expenses) {
        SortedSet<Integer> eventIds = nonNull(events), userIds = nonNull(users);
        SortedSet<Integer> transactionIds = nonNull(expenses);
        if (!transactionIds.isEmpty()) {
            jdbc.query("SELECT trip_id,user_id,paid_by_user_id FROM transactions WHERE id IN (:ids)",
                    Map.of("ids", transactionIds), rs -> {
                        Integer event = rs.getObject("trip_id", Integer.class);
                        Integer payer = rs.getObject("paid_by_user_id", Integer.class);
                        if (event != null) eventIds.add(event);
                        userIds.add(rs.getInt("user_id"));
                        if (payer != null) userIds.add(payer);
                    });
        }
        if (!eventIds.isEmpty()) {
            userIds.addAll(jdbc.queryForList("""
                SELECT m.user_id FROM group_budget_members m JOIN trips t ON t.group_budget_id=m.group_budget_id WHERE t.id IN (:ids)
                UNION SELECT created_by FROM trips WHERE id IN (:ids)
                UNION SELECT user_id FROM transactions WHERE trip_id IN (:ids)
                UNION SELECT paid_by_user_id FROM transactions WHERE trip_id IN (:ids) AND paid_by_user_id IS NOT NULL
                UNION SELECT user_id FROM event_expense_splits WHERE trip_id IN (:ids)
                """, Map.of("ids", eventIds), Integer.class));
        }
        SortedSet<Integer> groupIds = new TreeSet<>();
        if (!eventIds.isEmpty()) groupIds.addAll(jdbc.queryForList("SELECT group_budget_id FROM trips WHERE id IN (:ids)", Map.of("ids",eventIds),Integer.class));
        return new Scope(eventIds, userIds, groupIds);
    }

    private static SortedSet<Integer> nonNull(Collection<Integer> ids) {
        SortedSet<Integer> result = new TreeSet<>();
        ids.stream().filter(Objects::nonNull).forEach(result::add);
        return result;
    }

    public void requireActive(Integer userId) {
        if (userId == null || !Boolean.TRUE.equals(jdbc.queryForObject(
                "SELECT EXISTS (SELECT 1 FROM users WHERE id=:id AND deleted_at IS NULL)",
                Map.of("id", userId), Boolean.class))) {
            throw new SecurityException("An active account is required");
        }
    }
}
