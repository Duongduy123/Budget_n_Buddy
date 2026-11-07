package com.budgetbuddy.controller;

import com.budgetbuddy.entity.BudgetEntity;
import com.budgetbuddy.service.BudgetService;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/budgets")
public class BudgetController {

    private final BudgetService budgetService;

    public BudgetController(BudgetService budgetService) {
        this.budgetService = budgetService;
    }

    @GetMapping
    public ResponseEntity<List<BudgetEntity>> getBudgets(@RequestParam String userId) {
        return ResponseEntity.ok(budgetService.getBudgetsByUser(userId));
    }

    @GetMapping("/month")
    public ResponseEntity<?> getBudgetForMonth(
            @RequestParam String userId,
            @RequestParam int year,
            @RequestParam int month
    ) {
        return budgetService.getBudgetForMonth(userId, year, month)
                .map(ResponseEntity::ok)
                .orElse(ResponseEntity.noContent().build());
    }

    @PostMapping
    public ResponseEntity<BudgetEntity> createOrUpdateBudget(@RequestBody BudgetEntity budget) {
        BudgetEntity saved = budgetService.saveBudget(budget);
        return ResponseEntity.status(HttpStatus.CREATED).body(saved);
    }

    @PutMapping("/{id}")
    public ResponseEntity<?> updateBudget(
            @PathVariable String id,
            @RequestBody BudgetEntity budget
    ) {
        try {
            BudgetEntity updated = budgetService.updateBudget(id, budget);
            return ResponseEntity.ok(updated);
        } catch (Exception e) {
            return ResponseEntity.status(HttpStatus.NOT_FOUND).body(Map.of("error", e.getMessage()));
        }
    }

    @DeleteMapping("/{id}")
    public ResponseEntity<Void> deleteBudget(@PathVariable String id) {
        budgetService.deleteBudget(id);
        return ResponseEntity.noContent().build();
    }
}
