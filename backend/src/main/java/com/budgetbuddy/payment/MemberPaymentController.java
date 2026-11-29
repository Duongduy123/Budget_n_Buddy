package com.budgetbuddy.payment;

import com.budgetbuddy.common.security.AuthenticatedUserResolver;
import org.springframework.web.bind.annotation.*;
import java.util.List;

@RestController
@RequestMapping("/api")
public class MemberPaymentController {
    private final MemberPaymentService payments;
    public MemberPaymentController(MemberPaymentService payments) { this.payments = payments; }
    private int actor() { return AuthenticatedUserResolver.currentUserId(); }
    @GetMapping("/wallet-transfers")
    public List<MemberPaymentService.Receipt> recentReceipts() { return payments.recentReceipts(actor()); }
    public record WalletSelection(Integer walletId, long expectedVersion) {}

    @GetMapping("/wallet-transfers/recipient")
    public MemberPaymentService.Destination recipient(@RequestParam String email) { return payments.findRecipient(email, actor()); }
    @PostMapping("/wallet-transfers")
    public MemberPaymentService.Receipt transfer(@RequestBody MemberPaymentService.PaymentRequest request) { return payments.pay(actor(), null, request); }
    @GetMapping("/wallet-transfers/by-request-key/{key}")
    public MemberPaymentService.Receipt byKey(@PathVariable String key) { return payments.byKey(key, actor()); }
    @GetMapping("/wallet-transfers/{id}")
    public MemberPaymentService.Receipt receipt(@PathVariable int id) { return payments.receipt(id, actor()); }
    @GetMapping("/debts/{id}/receiving-wallet")
    public MemberPaymentService.Destination receivingWallet(@PathVariable int id) { return payments.debtDestination(id, actor()); }
    @PutMapping("/debts/{id}/receiving-wallet")
    public MemberPaymentService.Destination setReceivingWallet(@PathVariable int id, @RequestBody WalletSelection request) {
        return payments.setReceivingWallet(id, actor(), request.walletId, request.expectedVersion);
    }
    @PostMapping("/debts/{id}/payments")
    public MemberPaymentService.Receipt pay(@PathVariable int id, @RequestBody MemberPaymentService.PaymentRequest request) { return payments.pay(actor(), id, request); }
    @GetMapping("/debts/{id}/payments")
    public List<MemberPaymentService.Receipt> history(@PathVariable int id) { return payments.history(id, actor()); }
}
