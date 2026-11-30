package com.budgetbuddy.event;
import com.budgetbuddy.payment.*;
import com.budgetbuddy.common.security.AuthenticatedUserResolver;
import org.springframework.web.bind.annotation.*;
@RestController
@RequestMapping("/api/group-budgets/{group}")
public class GroupFinancialController {
 private final DebtQueryService debts;private final DebtOffsetService offsets;private final GroupFinancialReadService reads;
 public GroupFinancialController(DebtQueryService debts,DebtOffsetService offsets,GroupFinancialReadService reads){this.debts=debts;this.offsets=offsets;this.reads=reads;}
 private int actor(){return AuthenticatedUserResolver.currentUserId();}
 @GetMapping("/debts") public Object debts(@PathVariable int group){return debts.listForGroupMember(group,actor());}
 @GetMapping("/summary") public Object summary(@PathVariable int group){return reads.summary(group,actor());}
 @GetMapping("/members/summary") public Object members(@PathVariable int group){return reads.members(group,actor());}
 @GetMapping("/transactions/{id}/splits") public Object splits(@PathVariable int group,@PathVariable int id){return reads.splits(group,id,actor());}
 @GetMapping("/debt-offset-proposals") public Object proposals(@PathVariable int group){return offsets.listGroup(group,actor());}
 @GetMapping("/debt-offset-proposals/preview") public Object preview(@PathVariable int group,@RequestParam int counterpartyUserId){return offsets.previewGroup(group,actor(),counterpartyUserId);}
 @PostMapping("/debt-offset-proposals") public Object propose(@PathVariable int group,@RequestBody DebtOffsetController.Request request){return offsets.proposeGroup(group,actor(),request.counterpartyUserId(),request.idempotencyKey(),request.expectedPlan());}
}
