package com.budgetbuddy.event;

import com.budgetbuddy.auth.UserEntity;
import com.budgetbuddy.auth.UserRepository;
import com.budgetbuddy.category.CategoryRepository;
import com.budgetbuddy.event.dto.EventMemberSummaryDto;
import com.budgetbuddy.transaction.TransactionEntity;
import com.budgetbuddy.transaction.TransactionService;
import com.budgetbuddy.wallet.WalletEntity;
import com.budgetbuddy.wallet.WalletRepository;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.*;

import static org.junit.jupiter.api.Assertions.*;

/** Uses a dedicated PostgreSQL database, with each service invocation committing independently. */
@SpringBootTest(properties = {
        "spring.datasource.url=${BB_ACCEPTANCE_DB_URL:jdbc:postgresql://localhost:55432/bb_test}",
        "spring.datasource.username=${BB_ACCEPTANCE_DB_USER:bb_test}",
        "spring.datasource.password=${BB_ACCEPTANCE_DB_PASSWORD:bb_local_acceptance}",
        "budgetbuddy.alert-worker.scheduler-enabled=false", "budgetbuddy.push.worker-enabled=false",
        "budgetbuddy.push.transport-mode=simulated", "budgetbuddy.ai.mode=simulated"
})
@ActiveProfiles("postgres")
class GroupExpensePostgresAcceptanceTest {
    @Autowired UserRepository users;
    @Autowired CategoryRepository categories;
    @Autowired WalletRepository wallets;
    @Autowired TripService events;
    @Autowired TransactionService transactions;
    @Autowired com.budgetbuddy.payment.MemberPaymentService payments;
    @Autowired com.budgetbuddy.payment.DebtQueryService debts;

    @Test
    void fourAccountsShareRemainderSettleReloadAndRetainHistory() {
        List<Integer> ids = createAccounts(5);
        Integer payer = ids.get(0);
        TripEntity event = events.createTrip(payer, "Shared dinner", LocalDate.now(), LocalDate.now(), 400000L);
        for (int index = 1; index < 4; index++) {
            UserEntity member = users.findById(ids.get(index)).orElseThrow();
            GroupBudgetMemberEntity added = events.addMemberByIdOrEmail(event.getId(), payer, null, member.getEmail());
            assertEquals(ids.get(index), added.getUserId());
        }
        WalletEntity wallet = wallets.saveAndFlush(new WalletEntity(payer, "Dinner wallet", "CASH", "MANUAL",
                200000L, "VND", false, null, true));
        TransactionEntity expense = expense(payer, event.getId(), 100001L);
        expense.setWalletId(wallet.getId());
        expense.setSplitMode("EQUAL");
        expense.setParticipantUserIds(ids.subList(0, 4));
        TransactionEntity saved = transactions.createTransaction(expense);
        assertEquals(99999L, wallets.findById(wallet.getId()).orElseThrow().getBalance());
        List<EventExpenseSplitEntity> splits = events.getExpenseSplits(event.getId(), saved.getId(), payer);
        assertEquals(4, splits.size());
        Map<Integer, Long> shares = new TreeMap<>();
        splits.forEach(split -> shares.put(split.getUserId(), split.getShareAmount()));
        assertEquals(25001L, shares.get(payer));
        for (int index = 1; index < 4; index++) assertEquals(25000L, shares.get(ids.get(index)));
        assertEquals(75000L, summary(event, payer, payer).getOutstandingReceivable());
        assertThrows(SecurityException.class, () -> events.getMemberSummaries(event.getId(), ids.get(4)));
        assertThrows(SecurityException.class, () -> events.settleEvent(event.getId(), ids.get(1), ids.get(1)));
        assertThrows(IllegalStateException.class, () -> events.settleEvent(event.getId(), payer, ids.get(1)));
        WalletEntity debtorWallet = wallets.saveAndFlush(new WalletEntity(ids.get(1), "Repayment", "CASH", "MANUAL",
                100000L, "VND", false, null, true));
        var debt = debts.listForEvent(event.getId()).stream().filter(row -> row.debtorUserId() == ids.get(1)).findFirst().orElseThrow();
        var request = new com.budgetbuddy.payment.MemberPaymentService.PaymentRequest(payer, debtorWallet.getId(), wallet.getId(),
                25000L, "group-acceptance", debt.version(), payments.debtDestination(debt.id(),ids.get(1)).routingVersion());
        var receipt = payments.pay(ids.get(1), debt.id(), request);
        assertEquals(receipt, payments.pay(ids.get(1), debt.id(), request));
        assertEquals(50000L, summary(event, payer, payer).getOutstandingReceivable());
        assertEquals(0L, summary(event, payer, ids.get(1)).getOutstandingPayable());
        assertEquals(25000L, summary(event, payer, ids.get(1)).getFairShare());
        assertEquals(100001L, events.getEventTransactions(event.getId(), payer).stream().mapToLong(TransactionEntity::getAmount).sum());
        TransactionEntity edited = new TransactionEntity();
        edited.setAmount(100002L);
        assertThrows(IllegalStateException.class, () -> transactions.updateTransaction(saved.getId(), edited));
        assertThrows(IllegalStateException.class, () -> transactions.deleteTransaction(saved.getId()));
        events.removeMember(event.getId(), payer, ids.get(1));
        assertFalse(summary(event, payer, ids.get(1)).isActive());
        assertEquals(25000L, summary(event, payer, ids.get(1)).getFairShare());
        events.transferOwnership(event.getId(), payer, ids.get(2));
        assertEquals(ids.get(2), events.getGroupBudget(event.getId(), payer).getOwnerId());
        assertThrows(SecurityException.class, () -> events.settleEvent(event.getId(), payer, ids.get(3)));
        assertThrows(IllegalStateException.class, () -> events.leaveTrip(event.getId(), ids.get(2)));
        events.leaveTrip(event.getId(), payer);
        assertEquals(50000L, summary(event, ids.get(2), payer).getOutstandingReceivable());
    }

    @Test
    void invalidManualAllocationRollsBackTheExpenseAndWallet() {
        List<Integer> ids = createAccounts(2);
        Integer payer = ids.get(0);
        TripEntity event = events.createTrip(payer, "Manual allocation", LocalDate.now(), LocalDate.now(), null);
        events.addMember(event.getId(), payer, ids.get(1));
        WalletEntity wallet = wallets.saveAndFlush(new WalletEntity(payer, "Cash", "CASH", "MANUAL", 200000L, "VND", false, null, true));
        TransactionEntity expense = expense(payer, event.getId(), 100000L);
        expense.setWalletId(wallet.getId());
        expense.setSplitMode("MANUAL");
        expense.setParticipantUserIds(ids);
        expense.setSplitAmounts(Map.of(payer, 40000L, ids.get(1), 50000L));
        assertThrows(IllegalArgumentException.class, () -> transactions.createTransaction(expense));
        assertEquals(200000L, wallets.findById(wallet.getId()).orElseThrow().getBalance());
        assertTrue(events.getEventTransactions(event.getId(), payer).isEmpty());
        expense.setId(null);
        expense.setSplitAmounts(Map.of(payer, 40000L, ids.get(1), 60000L));
        transactions.createTransaction(expense);
        assertEquals(60000L, summary(event, payer, payer).getOutstandingReceivable());
    }

    private EventMemberSummaryDto summary(TripEntity event, Integer actor, Integer user) {
        return events.getMemberSummaries(event.getId(), actor).stream()
                .filter(summary -> user.equals(summary.getUserId())).findFirst().orElseThrow();
    }

    private TransactionEntity expense(Integer payer, Integer eventId, long amount) {
        Integer categoryId = categories.findByUserIdIsNullAndIsActiveTrue().stream().findFirst().orElseThrow().getId();
        TransactionEntity expense = new TransactionEntity(payer, categoryId, amount, LocalDateTime.now(), "Dinner", "MANUAL", eventId);
        expense.setPaidByUserId(payer);
        return expense;
    }

    private List<Integer> createAccounts(int count) {
        List<Integer> ids = new ArrayList<>();
        String prefix = UUID.randomUUID().toString();
        for (int index = 0; index < count; index++) {
            ids.add(users.saveAndFlush(new UserEntity("Member " + index, prefix + index + "@acceptance.invalid", "unused-test-hash")).getId());
        }
        return ids;
    }
}
