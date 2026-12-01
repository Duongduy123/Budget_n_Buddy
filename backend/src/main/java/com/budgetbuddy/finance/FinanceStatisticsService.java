package com.budgetbuddy.finance;

import com.budgetbuddy.transaction.TransactionRepository;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.List;

/**
 * Authoritative personal statistics for the authenticated actor only.
 * <ul>
 *   <li>Gross recorded expenses reuse the exact repository aggregate used by the personal summary and
 *       budget utilization (live rows, local expense date, half-open month).</li>
 *   <li>Receivables/payables are the current snapshot of {@code group_debt_balances} (never netted,
 *       independent of current membership or archive state).</li>
 *   <li>Repayments are confirmed DEBT_PAYMENT receipts aggregated over ALL receipts by UTC creation time
 *       mapped into the Asia/Ho_Chi_Minh calendar month. Direct transfers are not counted.</li>
 * </ul>
 * One REPEATABLE_READ read-only transaction gives all parts the same PostgreSQL snapshot.
 */
@Service
public class FinanceStatisticsService {
    public static final ZoneId ZONE = ZoneId.of("Asia/Ho_Chi_Minh");
    private final JdbcTemplate jdbc;
    private final TransactionRepository transactions;

    public FinanceStatisticsService(JdbcTemplate jdbc, TransactionRepository transactions) {
        this.jdbc = jdbc;
        this.transactions = transactions;
    }

    @Transactional(readOnly = true, isolation = Isolation.REPEATABLE_READ)
    public FinanceStatisticsDto statistics(int actor, Integer year, Integer month) {
        OffsetDateTime asOf = OffsetDateTime.now(ZONE);
        if ((year == null) != (month == null)) throw new IllegalArgumentException("year and month must be supplied together");
        int y = year != null ? year : asOf.getYear();
        int m = month != null ? month : asOf.getMonthValue();
        if (m < 1 || m > 12 || y < 2000 || y > 2100) throw new IllegalArgumentException("Invalid statistics period");
        LocalDate first = LocalDate.of(y, m, 1);
        LocalDate next = first.plusMonths(1);

        // Expense dates are stored as local (Asia/Ho_Chi_Minh) date-times: same boundaries as the personal summary.
        LocalDateTime from = first.atStartOfDay();
        LocalDateTime to = next.atStartOfDay();
        Long gross = transactions.sumAmountByUserIdAndDateRange(actor, from, to);
        Long count = transactions.countByUserIdAndDateRange(actor, from, to);

        // Receipt timestamps are UTC without offset.
        LocalDateTime fromUtc = first.atStartOfDay(ZONE).withZoneSameInstant(ZoneOffset.UTC).toLocalDateTime();
        LocalDateTime toUtc = next.atStartOfDay(ZONE).withZoneSameInstant(ZoneOffset.UTC).toLocalDateTime();

        return new FinanceStatisticsDto(
                new FinanceStatisticsDto.Period(y, m, first.toString(), next.toString(), ZONE.getId()),
                "VND", asOf.format(DateTimeFormatter.ISO_OFFSET_DATE_TIME),
                new FinanceStatisticsDto.RecordedExpenses(gross == null ? 0L : gross, count == null ? 0 : Math.toIntExact(count)),
                outstanding(actor), repayments(actor, fromUtc, toUtc));
    }

    private record Row(int userId, String name, long receivable, long payable, int receivableCount, int payableCount) {}

    private FinanceStatisticsDto.Outstanding outstanding(int actor) {
        List<Row> rows = jdbc.query("""
                SELECT o.id AS other_id, CASE WHEN o.deleted_at IS NULL THEN o.name END AS other_name,
                       COALESCE(SUM(d.remaining_amount) FILTER (WHERE d.creditor_user_id = ?), 0) AS receivable,
                       COALESCE(SUM(d.remaining_amount) FILTER (WHERE d.debtor_user_id = ?), 0) AS payable,
                       COUNT(*) FILTER (WHERE d.creditor_user_id = ?) AS receivable_count,
                       COUNT(*) FILTER (WHERE d.debtor_user_id = ?) AS payable_count
                FROM group_debt_balances d
                JOIN users o ON o.id = CASE WHEN d.creditor_user_id = ? THEN d.debtor_user_id ELSE d.creditor_user_id END
                WHERE d.remaining_amount > 0 AND (d.creditor_user_id = ? OR d.debtor_user_id = ?)
                GROUP BY o.id, o.name, o.deleted_at
                ORDER BY o.id
                """, (rs, i) -> new Row(rs.getInt("other_id"), rs.getString("other_name"),
                        rs.getBigDecimal("receivable").longValueExact(), rs.getBigDecimal("payable").longValueExact(),
                        rs.getInt("receivable_count"), rs.getInt("payable_count")),
                actor, actor, actor, actor, actor, actor, actor);
        long receivables = 0, payables = 0;
        int receivableCount = 0, payableCount = 0;
        List<FinanceStatisticsDto.Counterparty> counterparties = new ArrayList<>();
        for (Row r : rows) {
            receivables = Math.addExact(receivables, r.receivable());
            payables = Math.addExact(payables, r.payable());
            receivableCount += r.receivableCount();
            payableCount += r.payableCount();
            if (r.receivable() != 0 || r.payable() != 0) {
                counterparties.add(new FinanceStatisticsDto.Counterparty(r.userId(), r.name(), r.receivable(), r.payable(),
                        r.receivableCount() + r.payableCount()));
            }
        }
        return new FinanceStatisticsDto.Outstanding(receivables, payables, receivableCount, payableCount, counterparties);
    }

    private FinanceStatisticsDto.DebtRepayments repayments(int actor, LocalDateTime fromUtc, LocalDateTime toUtc) {
        return jdbc.queryForObject("""
                SELECT COALESCE(SUM(amount) FILTER (WHERE recipient_user_id = ?), 0) AS received,
                       COALESCE(SUM(amount) FILTER (WHERE sender_user_id = ?), 0) AS sent,
                       COUNT(*) FILTER (WHERE recipient_user_id = ?) AS received_count,
                       COUNT(*) FILTER (WHERE sender_user_id = ?) AS sent_count
                FROM member_payments
                WHERE payment_type = 'DEBT_PAYMENT' AND created_at >= ? AND created_at < ?
                  AND (sender_user_id = ? OR recipient_user_id = ?)
                """, (rs, i) -> new FinanceStatisticsDto.DebtRepayments(rs.getBigDecimal("received").longValueExact(),
                        rs.getBigDecimal("sent").longValueExact(), rs.getInt("received_count"), rs.getInt("sent_count")),
                actor, actor, actor, actor, fromUtc, toUtc, actor, actor);
    }
}
