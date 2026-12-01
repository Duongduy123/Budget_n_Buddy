package com.budgetbuddy.payment;

import com.budgetbuddy.auth.UserEntity;
import com.budgetbuddy.auth.UserRepository;
import com.budgetbuddy.event.GroupBudgetService;
import com.budgetbuddy.transaction.TransactionEntity;
import com.budgetbuddy.transaction.TransactionService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;

/** Payment/offset/lifecycle notifications are created in Vietnamese; type, targets and dedupe keys are unchanged. */
@SpringBootTest(properties = {
        "spring.datasource.url=${BB_TEST_DB_URL}", "spring.datasource.username=bb_test",
        "spring.datasource.password=bb_local_acceptance", "budgetbuddy.alert-worker.scheduler-enabled=false",
        "budgetbuddy.push.worker-enabled=false", "budgetbuddy.push.transport-mode=simulated",
        "budgetbuddy.ai.mode=simulated", "budgetbuddy.groups.standalone-financial-enabled=true"})
@ActiveProfiles("postgres")
class VietnameseNotificationPostgresTest {
    @Autowired UserRepository users;
    @Autowired GroupBudgetService groups;
    @Autowired TransactionService expenses;
    @Autowired DebtQueryService debts;
    @Autowired MemberPaymentService payments;
    @Autowired DebtOffsetService offsets;
    @Autowired JdbcTemplate db;

    private int user() { return users.saveAndFlush(new UserEntity("VN notif", UUID.randomUUID() + "@test.invalid", "unused")).getId(); }
    private int wallet(int u) { return db.queryForObject("INSERT INTO wallets(user_id,name,balance,is_default) VALUES (?,'Cash',500000,true) RETURNING id", Integer.class, u); }
    private void expense(int payer, int group, int wallet) {
        var t = new TransactionEntity(payer, db.queryForObject("SELECT id FROM categories WHERE user_id IS NULL LIMIT 1", Integer.class), 100000L, LocalDateTime.now());
        t.setGroupBudgetId(group); t.setWalletId(wallet); t.setSplitMode("EQUAL");
        expenses.createTransaction(t);
    }
    private MemberPaymentService.PaymentRequest request(int debtor, int creditor, int wallet, int debt, long amount, String key) {
        var d = debts.get(debt); var dest = payments.debtDestination(debt, debtor);
        return new MemberPaymentService.PaymentRequest(creditor, wallet, dest.walletId(), amount, key, d.version(), dest.routingVersion());
    }
    private List<Map<String, Object>> notifications(String column, int id) {
        return db.queryForList("SELECT user_id,notification_type,title,message,financial_event_key FROM notifications WHERE " + column + "=? ORDER BY id", id);
    }

    @Test void paymentNotificationsAreVietnameseAndKeepRoutingIdentity() {
        int a = user(), b = user(), wa = wallet(a), wb = wallet(b);
        int g = (Integer) groups.create(a, "Thông báo", "FRIENDS", null).get("id");
        groups.add(g, a, b, null);
        expense(a, g, wa);
        int debt = debts.listForGroup(g).get(0).id();
        int payment = payments.pay(b, debt, request(b, a, wb, debt, 50000, "vn-pay")).id();
        var rows = notifications("payment_id", payment);
        assertEquals(2, rows.size());
        var sent = rows.stream().filter(r -> r.get("notification_type").equals("PAYMENT_SENT")).findFirst().orElseThrow();
        var received = rows.stream().filter(r -> r.get("notification_type").equals("PAYMENT_RECEIVED")).findFirst().orElseThrow();
        assertEquals("Đã chuyển tiền", sent.get("title"));
        assertEquals("Bạn đã chuyển 50.000 VND. Biên lai #" + payment, sent.get("message"));
        assertEquals("Đã nhận tiền", received.get("title"));
        assertEquals("Bạn đã nhận 50.000 VND. Biên lai #" + payment, received.get("message"));
        assertEquals(b, ((Number) sent.get("user_id")).intValue());
        assertEquals(a, ((Number) received.get("user_id")).intValue());
        assertEquals("payment:" + payment + ":PAYMENT_SENT", sent.get("financial_event_key"));
        assertEquals("payment:" + payment + ":PAYMENT_RECEIVED", received.get("financial_event_key"));
    }

    @Test void offsetAndArchiveNotificationsAreVietnameseWithStableTypesAndKeys() {
        int a = user(), b = user(), wa = wallet(a), wb = wallet(b);
        int g = (Integer) groups.create(a, "Bù trừ", "FRIENDS", null).get("id");
        groups.add(g, a, b, null);
        expense(a, g, wa); expense(b, g, wb);
        var preview = offsets.previewGroup(g, a, b);
        var proposal = offsets.proposeGroup(g, a, b, "vn-offset", preview);
        var proposed = notifications("offset_proposal_id", proposal.id());
        assertEquals(1, proposed.size());
        assertEquals("OFFSET_PROPOSED", proposed.get(0).get("notification_type"));
        assertEquals(b, ((Number) proposed.get(0).get("user_id")).intValue());
        assertEquals("Bù trừ công nợ", proposed.get(0).get("title"));
        assertTrue(((String) proposed.get(0).get("message")).startsWith("Một thành viên đề xuất bù trừ công nợ"));
        assertEquals("offset:" + proposal.id() + ":OFFSET_PROPOSED", proposed.get(0).get("financial_event_key"));

        assertEquals("APPLIED", offsets.resolve(proposal.id(), b, "accept").status());
        var applied = notifications("offset_proposal_id", proposal.id()).stream().filter(r -> r.get("notification_type").equals("OFFSET_APPLIED")).toList();
        assertEquals(2, applied.size());
        for (var r : applied) {
            assertEquals("Đề xuất bù trừ công nợ #" + proposal.id() + ": đã áp dụng", r.get("message"));
            assertEquals("offset:" + proposal.id() + ":OFFSET_APPLIED", r.get("financial_event_key"));
        }

        // Archive with a pending proposal stales it (all debts must first be settled; offsets are non-cash).
        int a2 = user(), b2 = user(), wa2 = wallet(a2), wb2 = wallet(b2);
        int g2 = (Integer) groups.create(a2, "Lưu trữ", "FRIENDS", null).get("id");
        groups.add(g2, a2, b2, null);
        expense(a2, g2, wa2); expense(b2, g2, wb2);
        var pending = offsets.proposeGroup(g2, a2, b2, "vn-archive", offsets.previewGroup(g2, a2, b2));
        for (var d : debts.listForGroup(g2)) {
            int from = d.debtorUserId() == a2 ? wa2 : wb2;
            payments.pay(d.debtorUserId(), d.id(), request(d.debtorUserId(), d.creditorUserId(), from, d.id(), d.remainingAmount(), "vn-settle-" + d.id()));
        }
        groups.archive(g2, a2);
        var stale = notifications("offset_proposal_id", pending.id()).stream().filter(r -> r.get("notification_type").equals("OFFSET_STALE")).toList();
        assertEquals(2, stale.size());
        for (var r : stale) {
            assertEquals("Bù trừ công nợ", r.get("title"));
            assertEquals("Nhóm đã được lưu trữ nên đề xuất không còn hiệu lực", r.get("message"));
            assertEquals("offset:" + pending.id() + ":OFFSET_STALE", r.get("financial_event_key"));
        }
    }
}
