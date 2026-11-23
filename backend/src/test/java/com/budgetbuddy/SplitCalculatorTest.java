package com.budgetbuddy;

import com.budgetbuddy.dto.SplitSummaryDto;
import com.budgetbuddy.service.SplitCalculator;
import com.budgetbuddy.service.SplitCalculator.ExpenseInput;
import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;

/**
 * Pure unit tests (no Spring, no database) for the split-bill rules ported from group_management.
 * Covers a normal case, remainder handling, partial splits, empty data and a net-zero invariant.
 */
class SplitCalculatorTest {

    private static final Map<Integer, String> NAMES = Map.of(1, "An", 2, "Binh", 3, "Chi");

    private static long sum(Map<Integer, Long> m) {
        return m.values().stream().mapToLong(Long::longValue).sum();
    }

    @Test
    void equalSplitAmongAllMembersWhenSplitListEmpty() {
        SplitSummaryDto s = SplitCalculator.compute(List.of(1, 2, 3), NAMES,
                List.of(new ExpenseInput(300_000, 1, List.of())));

        assertEquals(300_000L, s.getTotalSpent());
        assertEquals(100_000L, s.getShareByUser().get(2));
        assertEquals(200_000L, s.getNetBalanceByUser().get(1));
        assertEquals(-100_000L, s.getNetBalanceByUser().get(2));
        assertEquals(2, s.getSettlementDebts().size());
        assertEquals(0L, sum(s.getNetBalanceByUser()));
    }

    @Test
    void remainderIsDistributedSoSharesSumToAmount() {
        SplitSummaryDto s = SplitCalculator.compute(List.of(1, 2, 3), NAMES,
                List.of(new ExpenseInput(100_000, 1, List.of(1, 2, 3))));

        assertEquals(100_000L, sum(s.getShareByUser()));
        assertEquals(0L, sum(s.getNetBalanceByUser()));
        assertEquals(33_334L, s.getShareByUser().get(1));
        assertEquals(33_333L, s.getShareByUser().get(2));
        assertEquals(33_333L, s.getShareByUser().get(3));
    }

    @Test
    void partialSplitOnlyChargesSelectedMembers() {
        SplitSummaryDto s = SplitCalculator.compute(List.of(1, 2, 3), NAMES,
                List.of(new ExpenseInput(90_000, 2, List.of(1, 2))));

        assertEquals(45_000L, s.getShareByUser().get(1));
        assertEquals(0L, s.getShareByUser().get(3));
        assertEquals(1, s.getSettlementDebts().size());
        SplitSummaryDto.DebtDto debt = s.getSettlementDebts().get(0);
        assertEquals(1, debt.getFromUserId());
        assertEquals(2, debt.getToUserId());
        assertEquals(45_000L, debt.getAmount());
        assertEquals("An", debt.getFromUserName());
    }

    @Test
    void noExpensesMeansNoDebts() {
        SplitSummaryDto s = SplitCalculator.compute(List.of(1, 2), NAMES, List.of());
        assertEquals(0L, s.getTotalSpent());
        assertTrue(s.getSettlementDebts().isEmpty());
        assertEquals(0L, s.getNetBalanceByUser().get(1));
    }

    @Test
    void debtsFullySettleAllBalancesAcrossManyExpenses() {
        SplitSummaryDto s = SplitCalculator.compute(List.of(1, 2, 3), NAMES, List.of(
                new ExpenseInput(250_001, 1, List.of(1, 2, 3)),
                new ExpenseInput(120_000, 2, List.of(2, 3)),
                new ExpenseInput(77_777, 3, List.of())));

        assertEquals(0L, sum(s.getNetBalanceByUser()));
        long owed = s.getSettlementDebts().stream().mapToLong(SplitSummaryDto.DebtDto::getAmount).sum();
        long expected = s.getNetBalanceByUser().values().stream().filter(v -> v > 0).mapToLong(Long::longValue).sum();
        assertEquals(expected, owed);
    }
}
