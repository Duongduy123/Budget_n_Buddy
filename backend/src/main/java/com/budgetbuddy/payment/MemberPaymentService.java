package com.budgetbuddy.payment;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.*;

/** All balance movements, receipt, obligation and durable notifications share one transaction. */
@Service
@Transactional(readOnly = true)
public class MemberPaymentService {
    public record PaymentRequest(Integer recipientUserId, Integer fromWalletId, Integer toWalletId,
                                 @com.fasterxml.jackson.databind.annotation.JsonDeserialize(using = WholeVndDeserializer.class) Long amount, String idempotencyKey, Long expectedDebtVersion, String expectedRoutingVersion) {}
    public record Destination(int userId, String name, int walletId, String walletName, String routingVersion) {}
    public record Receipt(int id, int senderUserId, int recipientUserId, int fromWalletId,
                          int toWalletId, long amount, String paymentType, Integer debtId,
                          Integer installmentNumber, java.time.LocalDateTime createdAt) {}
    private final JdbcTemplate jdbc;
    private final FinancialMutationGuard guard;
    private final DebtQueryService debts;
    public MemberPaymentService(JdbcTemplate jdbc, FinancialMutationGuard guard, DebtQueryService debts) {
        this.jdbc = jdbc; this.guard = guard; this.debts = debts;
    }

    public Destination findRecipient(String email, int actor) {
        if (email == null || email.isBlank()) throw new IllegalArgumentException("Recipient email required");
        int user = jdbc.query("SELECT id FROM users WHERE lower(email)=lower(?) AND deleted_at IS NULL",
                (rs, row) -> rs.getInt(1), email.trim()).stream().findFirst()
                .orElseThrow(() -> new NoSuchElementException("Recipient not found"));
        if (user == actor) throw new IllegalArgumentException("Select another recipient");
        return destination(user, null);
    }

    public Destination debtDestination(int debtId, int actor) {
        DebtBalance debt = debts.get(debtId);
        requireParty(debt, actor);
        return debtRoute(destination(debt.creditorUserId(), debt.receivingWalletId()), debtId);
    }

    private Destination debtRoute(Destination base, int debtId) {
        Long version = jdbc.queryForObject("SELECT receiving_route_version FROM event_expense_splits WHERE id=?", Long.class, debtId);
        return new Destination(base.userId(), base.name(), base.walletId(), base.walletName(), base.routingVersion()+":"+version);
    }

    private Destination destination(int recipient, Integer configuredWallet) {
        List<Destination> rows = jdbc.query("""
            SELECT u.id,u.name,u.receiving_route_version,w.id AS wallet_id,w.name AS wallet_name FROM users u
            JOIN wallets w ON w.user_id=u.id WHERE u.id=? AND u.deleted_at IS NULL
              AND w.archived_at IS NULL AND w.currency='VND'
              AND ((?::integer IS NULL AND w.is_default) OR w.id=?::integer)
            """, (rs, row) -> new Destination(rs.getInt("id"), rs.getString("name"),
                rs.getInt("wallet_id"), rs.getString("wallet_name"), rs.getString("receiving_route_version")), recipient, configuredWallet, configuredWallet);
        if (rows.size() != 1) throw new IllegalStateException("Recipient must configure an active VND receiving wallet");
        return rows.get(0);
    }

    @Transactional
    public Destination setReceivingWallet(int debtId, int actor, Integer walletId, long expectedVersion) {
        DebtBalance discovered = debts.get(debtId);
        guard.forGroup(discovered.groupBudgetId(), actor);
        jdbc.queryForList("SELECT id FROM event_expense_splits WHERE id=? FOR UPDATE",debtId);
        DebtBalance debt = debts.get(debtId);
        if (debt.creditorUserId() != actor) throw new SecurityException("Only the creditor selects a receiving wallet");
        if (debt.remainingAmount() == 0) throw new IllegalStateException("Debt is already settled");
        if (debt.version() != expectedVersion) throw new IllegalStateException("Debt changed; reload before updating");
        destination(actor, walletId);
        jdbc.update("UPDATE event_expense_splits SET receiving_wallet_id=?,receiving_route_version=receiving_route_version+1 WHERE id=?", walletId, debtId);
        return debtDestination(debtId, actor);
    }

    @Transactional
    public Receipt pay(int actor, Integer debtId, PaymentRequest request) {
        validate(request);
        String fingerprint = fingerprint(debtId + ":" + request.recipientUserId + ":" + request.fromWalletId
                + ":" + request.toWalletId + ":" + request.amount + ":" + request.expectedDebtVersion + ":" + request.expectedRoutingVersion);
        Receipt previous = replay(actor, request.idempotencyKey, fingerprint);
        if (previous != null) return previous;
        DebtBalance debt = debtId == null ? null : debts.get(debtId);
        int recipient;
        if (debt != null) {
            if (debt.debtorUserId() != actor) throw new SecurityException("Only the debtor can authorize payment");
            guard.forGroup(debt.groupBudgetId(), actor);
            jdbc.queryForList("SELECT id FROM event_expense_splits WHERE id=? FOR UPDATE",debtId);
            debt = debts.get(debtId);
            recipient = debt.creditorUserId();
            if (request.recipientUserId != null && request.recipientUserId != recipient) throw new IllegalArgumentException("Recipient differs from debt creditor");
        } else {
            if (request.recipientUserId == null) throw new IllegalArgumentException("Recipient required");
            recipient = request.recipientUserId;
            guard.lockScope(List.of(), List.of(actor, recipient), List.of());
        }
        guard.requireActive(actor);
        guard.requireActive(recipient);
        previous = replay(actor, request.idempotencyKey, fingerprint);
        if (previous != null) return previous;
        if (actor == recipient) throw new IllegalArgumentException("Select another recipient");
        Destination target = destination(recipient, debt == null ? null : debt.receivingWalletId());
        Destination resolvedTarget = target;
        target = debt == null ? resolvedTarget : debtRoute(resolvedTarget, debtId);
        if (request.toWalletId == null || target.walletId != request.toWalletId
                || !target.routingVersion.equals(request.expectedRoutingVersion)) {
            throw new IllegalStateException("Receiving wallet changed; review the destination again");
        }
        int installment = 0;
        if (debt != null) {
            if (request.expectedDebtVersion == null || request.expectedDebtVersion != debt.version()) throw new IllegalStateException("Debt changed; reload before paying");
            if (debt.remainingAmount() == 0 || request.amount > debt.remainingAmount()) throw new IllegalStateException("Payment exceeds remaining debt");
            if (debt.paymentCount() >= 3 || (debt.paymentCount() == 2 && request.amount != debt.remainingAmount())) {
                throw new IllegalStateException("The third successful payment must clear the remaining debt");
            }
            installment = debt.paymentCount() + 1;
        }
        int sourceId = request.fromWalletId == null ? destination(actor, null).walletId : request.fromWalletId;
        final int targetWalletId = target.walletId;
        List<Map<String,Object>> wallets = jdbc.queryForList("SELECT * FROM wallets WHERE id IN (?,?) ORDER BY id FOR UPDATE", sourceId, target.walletId);
        Map<String,Object> source = wallets.stream().filter(w -> ((Number) w.get("id")).intValue() == sourceId).findFirst()
                .orElseThrow(() -> new NoSuchElementException("Source wallet not found"));
        if (((Number) source.get("user_id")).intValue() != actor) throw new SecurityException("Source wallet belongs to another account");
        if (source.get("archived_at") != null || !"VND".equals(source.get("currency"))) throw new IllegalStateException("An active VND source wallet is required");
        Map<String,Object> dest = wallets.stream().filter(w -> ((Number) w.get("id")).intValue() == targetWalletId).findFirst().orElseThrow();
        long amount = request.amount;
        long sourceBalance = ((Number) source.get("balance")).longValue();
        long targetBalance = ((Number) dest.get("balance")).longValue();
        if (sourceBalance < amount) throw new IllegalStateException("Insufficient wallet balance");
        long newTargetBalance = Math.addExact(targetBalance, amount);
        int paymentId = jdbc.queryForObject("""
            INSERT INTO member_payments(sender_user_id,recipient_user_id,from_wallet_id,to_wallet_id,amount,
                payment_type,debt_split_id,installment_number,request_key,request_fingerprint)
            VALUES (?,?,?,?,?,?,?,?,?,?) RETURNING id
            """, Integer.class, actor, recipient, sourceId, target.walletId, amount,
                debtId == null ? "DIRECT_TRANSFER" : "DEBT_PAYMENT", debtId,
                debtId == null ? null : installment, request.idempotencyKey, fingerprint);
        jdbc.update("UPDATE wallets SET balance=? WHERE id=?", sourceBalance - amount, sourceId);
        jdbc.update("UPDATE wallets SET balance=? WHERE id=?", newTargetBalance, target.walletId);
        if (debt != null) {
            boolean settled = debt.remainingAmount() == amount;
            jdbc.update("""
                UPDATE event_expense_splits SET settlement_version=settlement_version+1,is_settled=?,
                    settled_at=CASE WHEN ? THEN (clock_timestamp() AT TIME ZONE 'UTC') ELSE NULL END WHERE id=?
                """, settled, settled, debtId);
        }
        // User-facing text is Vietnamese; type, target id and dedupe key stay stable for routing.
        notification(actor, paymentId, "PAYMENT_SENT", "Đã chuyển tiền", "Bạn đã chuyển " + vnd(amount) + " VND. Biên lai #" + paymentId);
        notification(recipient, paymentId, "PAYMENT_RECEIVED", "Đã nhận tiền", "Bạn đã nhận " + vnd(amount) + " VND. Biên lai #" + paymentId);
        return receipt(paymentId, actor);
    }

    static String vnd(long amount) { return String.format(java.util.Locale.forLanguageTag("vi-VN"), "%,d", amount); }

    private void notification(int user, int payment, String type, String title, String message) {
        jdbc.update("""
            INSERT INTO notifications(user_id,notification_type,title,message,payment_id,financial_event_key)
            VALUES (?,?,?,?,?,?)
            """, user, type, title, message, payment, "payment:" + payment + ":" + type);
    }

    private static void validate(PaymentRequest request) {
        if (request == null || request.amount == null || request.amount <= 0) throw new IllegalArgumentException("A positive VND amount is required");
        if (request.idempotencyKey == null || request.idempotencyKey.isBlank() || request.idempotencyKey.length() > 100) {
            throw new IllegalArgumentException("A request key of at most 100 characters is required");
        }
    }

    private Receipt replay(int actor, String key, String fingerprint) {
        var rows = jdbc.queryForList("SELECT id,request_fingerprint FROM member_payments WHERE sender_user_id=? AND request_key=?", actor, key);
        if (rows.isEmpty()) return null;
        if (!fingerprint.equals(rows.get(0).get("request_fingerprint"))) throw new IllegalStateException("Request key already used with different payment details");
        return receipt(((Number) rows.get(0).get("id")).intValue(), actor);
    }

    public Receipt receipt(int paymentId, int actor) {
        return jdbc.query("""
            SELECT * FROM member_payments WHERE id=? AND (sender_user_id=? OR recipient_user_id=?)
            """, this::mapReceipt, paymentId, actor, actor).stream().findFirst()
                .orElseThrow(() -> new NoSuchElementException("Payment receipt not found"));
    }

    private Receipt mapReceipt(java.sql.ResultSet rs, int row) throws java.sql.SQLException {
        return new Receipt(rs.getInt("id"), rs.getInt("sender_user_id"), rs.getInt("recipient_user_id"),
                rs.getInt("from_wallet_id"), rs.getInt("to_wallet_id"), rs.getLong("amount"), rs.getString("payment_type"),
                rs.getObject("debt_split_id", Integer.class), rs.getObject("installment_number", Integer.class),
                rs.getTimestamp("created_at").toLocalDateTime());
    }

    public Receipt byKey(String key, int actor) {
        int id = jdbc.query("SELECT id FROM member_payments WHERE sender_user_id=? AND request_key=?",
                (rs, row) -> rs.getInt(1), actor, key).stream().findFirst().orElseThrow(() -> new NoSuchElementException("Payment receipt not found"));
        return receipt(id, actor);
    }

    public List<Receipt> recentReceipts(int actor) {
        return jdbc.query("SELECT * FROM member_payments WHERE sender_user_id=? OR recipient_user_id=? ORDER BY id DESC LIMIT 100",this::mapReceipt,actor,actor);
    }

    public List<Receipt> history(int debtId, int actor) {
        requireParty(debts.get(debtId), actor);
        return jdbc.queryForList("SELECT id FROM member_payments WHERE debt_split_id=? ORDER BY installment_number", Integer.class, debtId)
                .stream().map(id -> receipt(id, actor)).toList();
    }

    private static void requireParty(DebtBalance debt, int actor) {
        if (debt.creditorUserId() != actor && debt.debtorUserId() != actor) throw new SecurityException("Only the payment parties can access this information");
    }

    private static String fingerprint(String value) {
        try { return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(value.getBytes(StandardCharsets.UTF_8))); }
        catch (java.security.NoSuchAlgorithmException e) { throw new IllegalStateException(e); }
    }
}
