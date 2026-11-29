package com.budgetbuddy.payment;

import com.budgetbuddy.common.security.AuthenticatedUserResolver;
import org.springframework.web.bind.annotation.*;
import java.util.List;

@RestController
@RequestMapping("/api")
public class DebtController {
    private final DebtQueryService debts;
    public DebtController(DebtQueryService debts) { this.debts = debts; }
    @GetMapping("/debts/mine")
    public List<DebtBalance> mine() { return debts.listForActor(AuthenticatedUserResolver.currentUserId()); }

    @GetMapping({"/events/{eventId}/debts", "/trips/{eventId}/debts"})
    public List<DebtBalance> list(@PathVariable int eventId) {
        return debts.listForMember(eventId, AuthenticatedUserResolver.currentUserId());
    }
}
