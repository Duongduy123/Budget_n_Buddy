package com.budgetbuddy.budget;

import com.budgetbuddy.common.security.AuthenticatedUserResolver;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import java.util.List;

@RestController
@RequestMapping("/api/budgets")
public class BudgetController {
    private final BudgetService budgetService;
    private final AuthenticatedUserResolver users;

    public BudgetController(BudgetService budgetService, AuthenticatedUserResolver users) {
        this.budgetService = budgetService;
        this.users = users;
    }

    @GetMapping
    public List<BudgetDto> getBudgets(@RequestHeader(value = "Authorization", required = false) String authorization) {
        return budgetService.getBudgetsByUser(users.requireUserId(authorization)).stream().map(BudgetDto::from).toList();
    }

    @GetMapping("/month")
    public ResponseEntity<BudgetDto> getBudgetForMonth(
            @RequestHeader(value = "Authorization", required = false) String authorization,
            @RequestParam int year, @RequestParam int month) {
        return budgetService.getBudgetForMonth(users.requireUserId(authorization), year, month)
                .map(value -> ResponseEntity.ok(BudgetDto.from(value)))
                .orElseGet(() -> ResponseEntity.noContent().build());
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public BudgetDto createOrUpdateBudget(
            @RequestHeader(value = "Authorization", required = false) String authorization,
            @RequestBody BudgetDto budget) {
        return BudgetDto.from(budgetService.saveBudget(budget.toEntity(users.requireUserId(authorization), true)));
    }

    @PutMapping("/{id}")
    public BudgetDto updateBudget(@PathVariable Integer id,
            @RequestHeader(value = "Authorization", required = false) String authorization,
            @RequestBody BudgetDto budget) {
        Integer actor = users.requireUserId(authorization);
        budgetService.requireOwnership(id, actor);
        return BudgetDto.from(budgetService.updateBudget(id, budget.toEntity(actor, false)));
    }

    @DeleteMapping("/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void deleteBudget(@PathVariable Integer id,
            @RequestHeader(value = "Authorization", required = false) String authorization) {
        budgetService.requireOwnership(id, users.requireUserId(authorization));
        budgetService.deleteBudget(id);
    }
}
