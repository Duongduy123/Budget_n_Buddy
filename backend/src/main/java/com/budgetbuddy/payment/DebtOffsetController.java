package com.budgetbuddy.payment;

import com.budgetbuddy.common.security.AuthenticatedUserResolver;
import org.springframework.web.bind.annotation.*;
import java.util.List;

@RestController
@RequestMapping("/api")
public class DebtOffsetController {
    private final DebtOffsetService offsets;
    public DebtOffsetController(DebtOffsetService offsets) { this.offsets=offsets; }
    private int actor() { return AuthenticatedUserResolver.currentUserId(); }
    public record Request(int counterpartyUserId,String idempotencyKey, DebtOffsetService.Preview expectedPlan) {}
    @GetMapping("/events/{eventId}/debt-offset-proposals")
    public List<DebtOffsetService.Proposal> list(@PathVariable int eventId) { return offsets.list(eventId,actor()); }
    @GetMapping("/events/{eventId}/debt-offset-proposals/preview")
    public DebtOffsetService.Preview preview(@PathVariable int eventId, @RequestParam int counterpartyUserId) {
        return offsets.preview(eventId, actor(), counterpartyUserId);
    }
    @PostMapping("/events/{eventId}/debt-offset-proposals")
    public DebtOffsetService.Proposal propose(@PathVariable int eventId,@RequestBody Request request) { return offsets.propose(eventId,actor(),request.counterpartyUserId,request.idempotencyKey,request.expectedPlan); }
    @PostMapping("/debt-offset-proposals/{id}/{action:accept|reject|cancel}")
    public DebtOffsetService.Proposal resolve(@PathVariable int id,@PathVariable String action) { return offsets.resolve(id,actor(),action); }
}
