package com.budgetbuddy.finance;

import java.util.List;

/**
 * Personal finance statistics (D1-A: gross recorded expenses; obligations are a current snapshot;
 * debt repayments are money movements, never income or expenses). All money is whole VND.
 */
public record FinanceStatisticsDto(
        Period period, String currency, String asOf,
        RecordedExpenses recordedExpenses, Outstanding outstanding, DebtRepayments debtRepayments) {

    public record Period(int year, int month, String startDate, String endDateExclusive, String timezone) {}

    public record RecordedExpenses(long gross, int transactionCount) {}

    public record Outstanding(long receivables, long payables, int receivableCount, int payableCount,
                              List<Counterparty> counterparties) {}

    public record Counterparty(int userId, String name, long receivable, long payable, int debtCount) {}

    public record DebtRepayments(long received, long sent, int receivedCount, int sentCount) {}
}
