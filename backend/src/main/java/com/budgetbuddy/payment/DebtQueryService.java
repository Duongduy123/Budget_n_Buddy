package com.budgetbuddy.payment;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.util.List;
import java.util.NoSuchElementException;

/** Reads the same database view used by all settlement-related business rules. */
@Service
@Transactional(readOnly = true)
public class DebtQueryService {
    private final JdbcTemplate jdbc;
    public DebtQueryService(JdbcTemplate jdbc) { this.jdbc = jdbc; }

    private static final RowMapper<DebtBalance> MAPPER = (rs, row) -> new DebtBalance(
            rs.getInt("debt_id"), rs.getInt("transaction_id"), rs.getObject("trip_id",Integer.class),
            rs.getInt("debtor_user_id"), rs.getInt("creditor_user_id"),
            rs.getBigDecimal("original_amount").longValueExact(),
            rs.getBigDecimal("paid_amount").longValueExact(),
            rs.getBigDecimal("offset_amount").longValueExact(),
            rs.getBigDecimal("legacy_settled_amount").longValueExact(),
            rs.getBigDecimal("remaining_amount").longValueExact(), rs.getInt("payment_count"),
            rs.getObject("receiving_wallet_id", Integer.class), rs.getLong("settlement_version"),rs.getInt("group_budget_id"));

    public List<DebtBalance> listForEvent(int eventId) {
        return jdbc.query("SELECT * FROM group_debt_balances WHERE group_budget_id = (SELECT group_budget_id FROM trips WHERE id=?) ORDER BY created_at, debt_id",
                MAPPER, eventId);
    }

    public int groupForEvent(int event){return jdbc.queryForObject("SELECT group_budget_id FROM trips WHERE id=?",Integer.class,event);}
    public List<DebtBalance> listForGroup(int group){return jdbc.query("SELECT * FROM group_debt_balances WHERE group_budget_id=? ORDER BY created_at,debt_id",MAPPER,group);}
    public List<DebtBalance> listForGroupMember(int group,int actor){
        requireGroupMembership(group,actor);
        return jdbc.query("SELECT d.* FROM group_debt_balances d JOIN group_budget_members m ON m.group_budget_id=d.group_budget_id AND m.user_id=? JOIN users u ON u.id=m.user_id AND u.deleted_at IS NULL WHERE d.group_budget_id=? AND (m.left_at IS NULL OR d.debtor_user_id=? OR d.creditor_user_id=?) ORDER BY d.created_at,d.debt_id",MAPPER,actor,group,actor,actor);
    }
    public void requireGroupMembership(int group,int actor){
        if(!Boolean.TRUE.equals(jdbc.queryForObject("SELECT EXISTS(SELECT 1 FROM group_budget_members m JOIN users u ON u.id=m.user_id WHERE m.group_budget_id=? AND m.user_id=? AND u.deleted_at IS NULL)",Boolean.class,group,actor)))throw new SecurityException("Group membership required");
    }

    public List<DebtBalance> listForActor(int actorId) {
        return jdbc.query("""
                SELECT d.* FROM group_debt_balances d
                JOIN users u ON u.id=? AND u.deleted_at IS NULL
                WHERE d.debtor_user_id=u.id OR d.creditor_user_id=u.id
                ORDER BY d.created_at,d.debt_id
                """, MAPPER,actorId);
    }

    public List<DebtBalance> listForMember(int eventId, int actorId) {
        requireMembership(eventId, actorId);
        // Authorization and debt rows must use the same statement snapshot. A prior
        // membership check alone cannot authorize data committed after departure.
        return jdbc.query("""
                SELECT d.* FROM group_debt_balances d
                JOIN trips t ON t.id = d.trip_id
                JOIN group_budget_members m ON m.group_budget_id = t.group_budget_id AND m.user_id = ?
                JOIN users u ON u.id = m.user_id AND u.deleted_at IS NULL
                WHERE d.trip_id = ?
                  AND (m.left_at IS NULL OR d.debtor_user_id = ? OR d.creditor_user_id = ?)
                ORDER BY d.created_at, d.debt_id
                """, MAPPER, actorId, eventId, actorId, actorId);
    }

    public DebtBalance get(int debtId) {
        return find(debtId).orElseThrow(() -> new NoSuchElementException("Debt not found"));
    }

    public java.util.Optional<DebtBalance> find(int debtId) {
        return jdbc.query("SELECT * FROM group_debt_balances WHERE debt_id = ?", MAPPER, debtId)
                .stream().findFirst();
    }

    public void requireMembership(int eventId, int actorId) {
        Boolean allowed = jdbc.queryForObject("""
                SELECT EXISTS (SELECT 1 FROM trips t JOIN group_budget_members m
                    ON m.group_budget_id = t.group_budget_id
                    JOIN users u ON u.id = m.user_id AND u.deleted_at IS NULL
                    WHERE t.id = ? AND m.user_id = ?)
                """, Boolean.class, eventId, actorId);
        if (!Boolean.TRUE.equals(allowed)) throw new SecurityException("Event membership required");
    }
}
