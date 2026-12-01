package com.budgetbuddy.payment;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.util.*;

@Service
@Transactional(readOnly = true)
public class DebtOffsetService {
    public record Allocation(int debtId, long amount, long expectedVersion) {}
    public record Preview(long amount, List<Allocation> allocations) {}
    public record Proposal(int id, Integer eventId, int proposerUserId, int counterpartyUserId,
                           long amount, String status, List<Allocation> allocations, int groupBudgetId) {}
    private final JdbcTemplate jdbc;
    private final FinancialMutationGuard guard;
    private final DebtQueryService debts;
    public DebtOffsetService(JdbcTemplate jdbc, FinancialMutationGuard guard, DebtQueryService debts) {
        this.jdbc = jdbc;
        this.guard = guard;
        this.debts = debts;
    }

    public List<Proposal> list(int event, int actor) { return listGroup(debts.groupForEvent(event),actor); }
    public List<Proposal> listGroup(int event, int actor) {
        debts.requireGroupMembership(event,actor);
        var rows = jdbc.queryForList("SELECT * FROM debt_offset_proposals WHERE group_budget_id=? AND (proposer_user_id=? OR counterparty_user_id=?) ORDER BY id DESC", event, actor, actor);
        Map<Integer, List<Allocation>> allocations = new HashMap<>();
        jdbc.query("""
                SELECT a.* FROM debt_offset_allocations a JOIN debt_offset_proposals p ON p.id=a.proposal_id
                WHERE p.group_budget_id=? AND (p.proposer_user_id=? OR p.counterparty_user_id=?) ORDER BY a.debt_split_id
                """, rs -> {
                    allocations.computeIfAbsent(rs.getInt("proposal_id"), ignored -> new ArrayList<>())
                            .add(new Allocation(rs.getInt("debt_split_id"), rs.getLong("amount"), rs.getLong("expected_version")));
                }, event, actor, actor);
        return rows.stream().map(row -> toProposal(row, allocations.getOrDefault(((Number)row.get("id")).intValue(), List.of()))).toList();
    }

    public Proposal get(int id,int actor) {
        var rows=jdbc.queryForList("SELECT * FROM debt_offset_proposals WHERE id=? AND (proposer_user_id=? OR counterparty_user_id=?)",id,actor,actor);
        if(rows.isEmpty()) throw new NoSuchElementException("Offset proposal not found");
        var row=rows.get(0);
        var allocations=jdbc.query("SELECT * FROM debt_offset_allocations WHERE proposal_id=? ORDER BY debt_split_id",
                (rs,n)->new Allocation(rs.getInt("debt_split_id"),rs.getLong("amount"),rs.getLong("expected_version")),id);
        return toProposal(row, allocations);
    }

    private Proposal toProposal(Map<String, Object> row, List<Allocation> allocations) {
        return new Proposal(((Number) row.get("id")).intValue(), (Integer) row.get("trip_id"),
                ((Number) row.get("proposer_user_id")).intValue(), ((Number) row.get("counterparty_user_id")).intValue(),
                ((Number) row.get("amount")).longValue(), (String) row.get("status"), List.copyOf(allocations),((Number)row.get("group_budget_id")).intValue());
    }

    @Transactional
    public Proposal propose(int event,int actor,int counterparty,String key, Preview expected) { return proposeGroup(debts.groupForEvent(event),actor,counterparty,key,expected); }
    @Transactional
    public Proposal proposeGroup(int event,int actor,int counterparty,String key, Preview expected) {
        if(actor==counterparty || key==null || key.isBlank() || key.length()>100) throw new IllegalArgumentException("Choose another member and a valid request key");
        guard.forGroup(event,actor,counterparty); guard.requireActive(counterparty);
        debts.requireGroupMembership(event,actor); debts.requireGroupMembership(event,counterparty);
        var previous=jdbc.queryForList("SELECT id,group_budget_id,counterparty_user_id FROM debt_offset_proposals WHERE proposer_user_id=? AND request_key=?",actor,key);
        if(!previous.isEmpty()) {
            var old=previous.get(0);
            if(((Number)old.get("group_budget_id")).intValue()!=event || ((Number)old.get("counterparty_user_id")).intValue()!=counterparty) throw new IllegalStateException("Request key already used for another proposal");
            Proposal stored = get(((Number)old.get("id")).intValue(),actor);
            requireSamePlan(new Preview(stored.amount(), stored.allocations()), expected);
            return stored;
        }
        if(jdbc.queryForObject("SELECT count(*) FROM group_budgets WHERE id=? AND archived_at IS NULL",Integer.class,event)!=1)throw new IllegalStateException("Group is archived");
        Preview plan = buildPreview(event, actor, counterparty);
        requireSamePlan(plan, expected);
        long amount = plan.amount();
        int id=jdbc.queryForObject("INSERT INTO debt_offset_proposals(group_budget_id,trip_id,proposer_user_id,counterparty_user_id,amount,request_key) VALUES (?,(SELECT id FROM trips WHERE group_budget_id=?),?,?,?,?) RETURNING id",
                Integer.class,event,event,actor,counterparty,amount,key);
        for (Allocation allocation : plan.allocations()) {
            jdbc.update("INSERT INTO debt_offset_allocations(proposal_id,debt_split_id,amount,expected_version) VALUES (?,?,?,?)",
                    id, allocation.debtId(), allocation.amount(), allocation.expectedVersion());
        }
        notify(counterparty,id,"OFFSET_PROPOSED","Một thành viên đề xuất bù trừ công nợ hai chiều "+MemberPaymentService.vnd(amount)+" VND. Hãy xem đề xuất #"+id);
        return get(id,actor);
    }

    private static long total(List<DebtBalance> debts) {
        long total = 0;
        for (DebtBalance debt : debts) total = Math.addExact(total, debt.remainingAmount());
        return total;
    }

    public Preview preview(int event, int actor, int counterparty) { return previewGroup(debts.groupForEvent(event),actor,counterparty); }
    public Preview previewGroup(int event, int actor, int counterparty) {
        debts.requireGroupMembership(event, actor);
        debts.requireGroupMembership(event, counterparty);
        if (actor == counterparty) throw new IllegalArgumentException("Choose another member");
        return buildPreview(event, actor, counterparty);
    }

    private Preview buildPreview(int event, int actor, int counterparty) {
        List<DebtBalance> all=debts.listForGroup(event);
        var outgoing=all.stream().filter(d->d.debtorUserId()==actor && d.creditorUserId()==counterparty && d.remainingAmount()>0).toList();
        var incoming=all.stream().filter(d->d.debtorUserId()==counterparty && d.creditorUserId()==actor && d.remainingAmount()>0).toList();
        long amount=Math.min(total(outgoing),total(incoming));
        if(amount<=0) throw new IllegalStateException("No reciprocal outstanding debts to offset");
        List<Allocation> allocations = new ArrayList<>();
        allocations.addAll(allocate(outgoing, amount));
        allocations.addAll(allocate(incoming, amount));
        allocations.sort(Comparator.comparingInt(Allocation::debtId));
        return new Preview(amount, List.copyOf(allocations));
    }

    private static void requireSamePlan(Preview actual, Preview expected) {
        if (!actual.equals(expected)) throw new IllegalStateException("Offset plan changed; review it again");
    }

    private List<Allocation> allocate(List<DebtBalance> balances, long amount) {
        List<Allocation> allocations = new ArrayList<>();
        for (DebtBalance debt : balances) {
            if (amount == 0) break;
            long applied = Math.min(amount, debt.remainingAmount());
            allocations.add(new Allocation(debt.id(), applied, debt.version()));
            amount -= applied;
        }
        if (amount != 0) throw new IllegalStateException("Inconsistent offset allocation");
        return allocations;
    }

    @Transactional
    public Proposal resolve(int id, int actor, String action) {
        Proposal found = get(id, actor);
        guard.forGroup(found.groupBudgetId(), actor, found.proposerUserId(), found.counterpartyUserId());
        jdbc.queryForList("SELECT id FROM debt_offset_proposals WHERE id=? FOR UPDATE", id);
        Proposal proposal = get(id, actor);
        jdbc.queryForList("SELECT id FROM event_expense_splits WHERE id IN (SELECT debt_split_id FROM debt_offset_allocations WHERE proposal_id=?) ORDER BY id FOR UPDATE",id);
        String status = authorizedStatus(proposal, actor, action);
        if (!proposal.status().equals("PENDING")) {
            if (proposal.status().equals(status) || proposal.status().equals("STALE")) return proposal;
            throw new IllegalStateException("Proposal is already resolved");
        }
        if (action.equals("accept")) {
            guard.requireActive(proposal.proposerUserId());
            guard.requireActive(proposal.counterpartyUserId());
            if (hasChangedAllocations(proposal)) status = "STALE";
        }
        jdbc.update("UPDATE debt_offset_proposals SET status=?,resolved_at=(clock_timestamp() AT TIME ZONE 'UTC') WHERE id=?", status, id);
        if (status.equals("APPLIED")) {
            for (Allocation allocation : proposal.allocations()) {
                DebtBalance debt = debts.get(allocation.debtId());
                boolean settled = debt.remainingAmount() == 0;
                jdbc.update("""
                        UPDATE event_expense_splits SET settlement_version=settlement_version+1,is_settled=?,
                        settled_at=CASE WHEN ? THEN (clock_timestamp() AT TIME ZONE 'UTC') ELSE NULL END WHERE id=?
                        """, settled, settled, allocation.debtId());
            }
        }
        String message = "Đề xuất bù trừ công nợ #" + id + ": " + statusLabel(status);
        notify(proposal.proposerUserId(), id, "OFFSET_" + status, message);
        notify(proposal.counterpartyUserId(), id, "OFFSET_" + status, message);
        return get(id, actor);
    }

    private String authorizedStatus(Proposal proposal, int actor, String action) {
        return switch (action) {
            case "accept", "reject" -> {
                if (actor != proposal.counterpartyUserId()) throw new SecurityException("Only the other party can accept or reject");
                yield action.equals("accept") ? "APPLIED" : "REJECTED";
            }
            case "cancel" -> {
                if (actor != proposal.proposerUserId()) throw new SecurityException("Only the proposer can cancel");
                yield "CANCELLED";
            }
            default -> throw new IllegalArgumentException("Unknown offset action");
        };
    }

    private boolean hasChangedAllocations(Proposal proposal) {
        for (Allocation allocation : proposal.allocations()) {
            DebtBalance debt = debts.find(allocation.debtId()).orElse(null);
            if (debt == null || debt.version() != allocation.expectedVersion()
                    || debt.remainingAmount() < allocation.amount()) return true;
        }
        return false;
    }

    private static String statusLabel(String status) {
        return switch (status) {
            case "APPLIED" -> "đã áp dụng";
            case "REJECTED" -> "đã bị từ chối";
            case "CANCELLED" -> "đã được hủy";
            case "STALE" -> "đã hết hiệu lực";
            default -> status;
        };
    }

    private void notify(int user,int proposal,String type,String message) {
        jdbc.update("INSERT INTO notifications(user_id,notification_type,title,message,offset_proposal_id,financial_event_key) VALUES (?,?,'Bù trừ công nợ',?,?,?)",
                user,type,message,proposal,"offset:"+proposal+":"+type);
    }
}
