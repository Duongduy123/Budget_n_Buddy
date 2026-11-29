package com.budgetbuddy.event;

import com.budgetbuddy.transaction.TransactionEntity;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.*;

/** Allocation participates in the financial transaction and locks the event against settlement. */
@Service
@Transactional
public class EventExpenseAllocationService {
    private com.budgetbuddy.payment.DebtQueryService debtQueries;
    @org.springframework.beans.factory.annotation.Autowired
    public void setDebtQueries(com.budgetbuddy.payment.DebtQueryService queries) { debtQueries = queries; }
    private com.budgetbuddy.payment.FinancialMutationGuard mutationGuard;
    @org.springframework.beans.factory.annotation.Autowired
    public void setMutationGuard(com.budgetbuddy.payment.FinancialMutationGuard guard) { mutationGuard = guard; }
    private final TripRepository trips;
    private final GroupBudgetMemberRepository members;
    private final EventExpenseSplitRepository splits;

    public EventExpenseAllocationService(TripRepository trips, GroupBudgetMemberRepository members,
                                        EventExpenseSplitRepository splits) {
        this.trips = trips;
        this.members = members;
        this.splits = splits;
    }

    public void assertEditable(TransactionEntity transaction) {
        if (mutationGuard != null) mutationGuard.forExpense(transaction.getId(), transaction.getTripId());
        if (transaction.getTripId() == null) return;
        lockEvent(transaction.getTripId());
        if (debtQueries != null && debtQueries.listForEvent(transaction.getTripId()).stream()
                .anyMatch(debt -> debt.transactionId() == transaction.getId()
                        && (debt.paidAmount() > 0 || debt.offsetAmount() > 0 || debt.legacySettledAmount() > 0))) {
            throw new IllegalStateException("Expenses with payments or offsets cannot be changed or deleted");
        }
        boolean settledObligation = splits.findByTransactionId(transaction.getId()).stream()
                .anyMatch(split -> split.isSettled() && split.getShareAmount() > 0
                        && !split.getUserId().equals(payer(transaction)));
        if (settledObligation) {
            throw new IllegalStateException("Settled expenses cannot be changed or deleted");
        }
    }

    public boolean hasSplits(Integer transactionId) {
        return !splits.findByTransactionId(transactionId).isEmpty();
    }

    public void removeSplits(TransactionEntity transaction) {
        assertEditable(transaction);
        splits.findByTransactionId(transaction.getId()).forEach(EventExpenseSplitEntity::retire);
        splits.flush();
    }

    public void replaceSplits(TransactionEntity transaction, String mode,
                              List<Integer> participantIds, Map<Integer, Long> manualAmounts) {
        if (transaction.getTripId() == null) {
            if (participantIds != null || manualAmounts != null || mode != null) {
                throw new IllegalArgumentException("Splits require an event");
            }
            return;
        }
        TripEntity event = lockEvent(transaction.getTripId());
        if (!Objects.equals(payer(transaction), transaction.getUserId())) {
            throw new SecurityException("The recorder must be the actual payer");
        }
        if (!members.existsByGroupBudgetIdAndUserIdAndLeftAtIsNull(event.getGroupBudgetId(), payer(transaction))) {
            throw new SecurityException("The payer must be an active event member");
        }
        assertEditable(transaction);
        List<EventExpenseSplitEntity> previous = splits.findByTransactionId(transaction.getId());
        if (mode == null && participantIds == null && manualAmounts == null && !previous.isEmpty()
                && previous.stream().mapToLong(EventExpenseSplitEntity::getShareAmount).sum() != transaction.getAmount()) {
            throw new IllegalArgumentException("Confirm equal splitting or provide manual shares for the changed amount");
        }
        String selectedMode = mode == null ? (manualAmounts == null ? "EQUAL" : "MANUAL") : mode;
        if (!Set.of("EQUAL", "MANUAL").contains(selectedMode)) {
            throw new IllegalArgumentException("splitMode must be EQUAL or MANUAL");
        }
        List<Integer> selected = participantIds;
        if (selected == null && manualAmounts != null) selected = new ArrayList<>(manualAmounts.keySet());
        if (selected == null && !previous.isEmpty()) selected = previous.stream().map(EventExpenseSplitEntity::getUserId).toList();
        if (selected == null) selected = members.findByGroupBudgetIdAndLeftAtIsNull(event.getGroupBudgetId())
                .stream().map(GroupBudgetMemberEntity::getUserId).toList();
        if (selected.isEmpty() || selected.stream().anyMatch(Objects::isNull) || new HashSet<>(selected).size() != selected.size()) {
            throw new IllegalArgumentException("Participants must be nonempty and unique");
        }
        Set<Integer> activeIds = new HashSet<>(members.findByGroupBudgetIdAndLeftAtIsNull(event.getGroupBudgetId())
                .stream().map(GroupBudgetMemberEntity::getUserId).toList());
        if (!activeIds.containsAll(selected)) throw new IllegalArgumentException("Participants must be active event members");
        SortedMap<Integer, Long> amounts = new TreeMap<>();
        if ("MANUAL".equals(selectedMode)) {
            if (manualAmounts == null || !manualAmounts.keySet().equals(new HashSet<>(selected))) {
                throw new IllegalArgumentException("Provide an amount for each selected participant");
            }
            long sum = 0;
            for (Map.Entry<Integer, Long> amount : manualAmounts.entrySet()) {
                if (amount.getValue() == null || amount.getValue() < 0) throw new IllegalArgumentException("Shares must be nonnegative VND");
                if (amount.getValue() > transaction.getAmount() - sum) {
                    throw new IllegalArgumentException("Shares exceed the expense amount");
                }
                sum += amount.getValue();
                amounts.put(amount.getKey(), amount.getValue());
            }
            if (sum != transaction.getAmount()) throw new IllegalArgumentException("Shares must sum to expense amount");
        } else {
            if (manualAmounts != null) throw new IllegalArgumentException("Equal splitting cannot include manual amounts");
            List<Integer> ordered = selected.stream().sorted().toList();
            long quotient = transaction.getAmount() / ordered.size();
            long remainder = transaction.getAmount() % ordered.size();
            for (int index = 0; index < ordered.size(); index++) {
                amounts.put(ordered.get(index), quotient + (index < remainder ? 1 : 0));
            }
        }
        previous.forEach(EventExpenseSplitEntity::retire);
        splits.flush();
        for (Map.Entry<Integer, Long> amount : amounts.entrySet()) {
            // Self-funded portions never create a payable obligation.
            splits.save(new EventExpenseSplitEntity(transaction.getId(), transaction.getTripId(), amount.getKey(), amount.getValue()));
        }
    }

    private TripEntity lockEvent(Integer id) {
        return trips.findLockedById(id).orElseThrow(() -> new NoSuchElementException("Event not found"));
    }

    private Integer payer(TransactionEntity transaction) {
        return transaction.getPaidByUserId() == null ? transaction.getUserId() : transaction.getPaidByUserId();
    }
}
