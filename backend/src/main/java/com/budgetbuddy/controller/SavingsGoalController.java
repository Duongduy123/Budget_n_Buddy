package com.budgetbuddy.controller;

import com.budgetbuddy.dto.SavingsGoalDto;
import com.budgetbuddy.service.SavingsGoalService;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/savings-goals")
public class SavingsGoalController {

    private final SavingsGoalService savingsGoalService;

    public SavingsGoalController(SavingsGoalService savingsGoalService) {
        this.savingsGoalService = savingsGoalService;
    }

    @GetMapping
    public ResponseEntity<List<SavingsGoalDto>> getGoals(@RequestParam String userId) {
        return ResponseEntity.ok(savingsGoalService.getGoals(userId));
    }

    @GetMapping("/{id}")
    public ResponseEntity<SavingsGoalDto> getGoalById(@PathVariable String id) {
        SavingsGoalDto goal = savingsGoalService.getGoalById(id);
        if (goal == null) {
            return ResponseEntity.notFound().build();
        }
        return ResponseEntity.ok(goal);
    }

    @PostMapping
    public ResponseEntity<SavingsGoalDto> createGoal(@RequestBody SavingsGoalDto dto) {
        return ResponseEntity.ok(savingsGoalService.createOrUpdateGoal(dto));
    }

    @PutMapping("/{id}")
    public ResponseEntity<SavingsGoalDto> updateGoal(@PathVariable String id, @RequestBody SavingsGoalDto dto) {
        dto.setId(id);
        return ResponseEntity.ok(savingsGoalService.createOrUpdateGoal(dto));
    }

    @PostMapping("/{id}/deposit")
    public ResponseEntity<SavingsGoalDto> deposit(@PathVariable String id, @RequestBody Map<String, Long> payload) {
        Long amount = payload.getOrDefault("amount", 0L);
        return ResponseEntity.ok(savingsGoalService.deposit(id, amount));
    }

    @PostMapping("/{id}/withdraw")
    public ResponseEntity<SavingsGoalDto> withdraw(@PathVariable String id, @RequestBody Map<String, Long> payload) {
        Long amount = payload.getOrDefault("amount", 0L);
        return ResponseEntity.ok(savingsGoalService.withdraw(id, amount));
    }

    @DeleteMapping("/{id}")
    public ResponseEntity<Void> deleteGoal(@PathVariable String id) {
        savingsGoalService.deleteGoal(id);
        return ResponseEntity.noContent().build();
    }
}
