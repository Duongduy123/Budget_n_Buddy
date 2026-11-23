package com.budgetbuddy.service;

import com.budgetbuddy.dto.SplitSummaryDto;

import java.util.ArrayList;
import java.util.Collection;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.TreeSet;

/**
 * Pure split-bill computation (no Spring, no database) so it can be unit tested in isolation.
 *
 * Rules:
 *  - Each expense is divided among its split members (empty list = all members).
 *  - Whole-VND division: the remainder (amount % n) is handed out one VND at a time to the
 *    lowest user ids, so shares always add up to the exact amount (the original port lost the remainder).
 *  - net = paid - share; the sum of all net balances is always 0.
 *  - Debts are simplified greedily (largest debtor pays largest creditor first).
 */
public final class SplitCalculator {

    private SplitCalculator() {}

    /** One expense as seen by the calculator. */
    public record ExpenseInput(long amount, Integer payerId, Collection<Integer> splitIds) {}

    public static SplitSummaryDto compute(Collection<Integer> memberIds,
                                          Map<Integer, String> userNames,
                                          List<ExpenseInput> expenses) {
        TreeSet<Integer> everyone = new TreeSet<>(memberIds);
        Map<Integer, Long> paid = new LinkedHashMap<>();
        Map<Integer, Long> share = new LinkedHashMap<>();
        for (Integer id : everyone) {
            paid.put(id, 0L);
            share.put(id, 0L);
        }

        long total = 0;
        for (ExpenseInput e : expenses) {
            total += e.amount();
            everyone.add(e.payerId());
            paid.merge(e.payerId(), e.amount(), Long::sum);
            share.putIfAbsent(e.payerId(), 0L);

            TreeSet<Integer> participants = new TreeSet<>();
            if (e.splitIds() != null) participants.addAll(e.splitIds());
            if (participants.isEmpty()) participants.addAll(memberIds);
            if (participants.isEmpty()) participants.add(e.payerId());

            long base = e.amount() / participants.size();
            long remainder = e.amount() % participants.size();
            int index = 0;
            for (Integer uid : participants) {
                long part = base + (index < remainder ? 1 : 0);
                share.merge(uid, part, Long::sum);
                paid.putIfAbsent(uid, 0L);
                everyone.add(uid);
                index++;
            }
        }

        Map<Integer, Long> net = new LinkedHashMap<>();
        for (Integer id : everyone) {
            net.put(id, paid.getOrDefault(id, 0L) - share.getOrDefault(id, 0L));
        }

        SplitSummaryDto summary = new SplitSummaryDto();
        summary.setTotalSpent(total);
        summary.setPaidByUser(paid);
        summary.setShareByUser(share);
        summary.setNetBalanceByUser(net);
        summary.setSettlementDebts(simplifyDebts(net, userNames));
        return summary;
    }

    static List<SplitSummaryDto.DebtDto> simplifyDebts(Map<Integer, Long> net, Map<Integer, String> names) {
        List<long[]> debtors = new ArrayList<>();   // {userId, amountOwed}
        List<long[]> creditors = new ArrayList<>(); // {userId, amountToReceive}
        for (Map.Entry<Integer, Long> entry : net.entrySet()) {
            if (entry.getValue() < 0) debtors.add(new long[]{entry.getKey(), -entry.getValue()});
            else if (entry.getValue() > 0) creditors.add(new long[]{entry.getKey(), entry.getValue()});
        }
        Comparator<long[]> byAmountDescThenId = (a, b) -> a[1] != b[1] ? Long.compare(b[1], a[1]) : Long.compare(a[0], b[0]);
        debtors.sort(byAmountDescThenId);
        creditors.sort(byAmountDescThenId);

        List<SplitSummaryDto.DebtDto> result = new ArrayList<>();
        int d = 0;
        int c = 0;
        while (d < debtors.size() && c < creditors.size()) {
            long[] debtor = debtors.get(d);
            long[] creditor = creditors.get(c);
            long settle = Math.min(debtor[1], creditor[1]);
            if (settle > 0) {
                int from = (int) debtor[0];
                int to = (int) creditor[0];
                result.add(new SplitSummaryDto.DebtDto(
                        from, names.getOrDefault(from, String.valueOf(from)),
                        to, names.getOrDefault(to, String.valueOf(to)),
                        settle));
            }
            debtor[1] -= settle;
            creditor[1] -= settle;
            if (debtor[1] == 0) d++;
            if (creditor[1] == 0) c++;
        }
        return result;
    }
}
