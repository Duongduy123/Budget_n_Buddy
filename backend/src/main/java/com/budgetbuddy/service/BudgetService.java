package com.budgetbuddy.service;

import com.budgetbuddy.entity.BudgetEntity;
import com.budgetbuddy.repository.BudgetRepository;
import org.springframework.stereotype.Service;

import java.time.LocalDateTime;
import java.util.List;
import java.util.NoSuchElementException;
import java.util.Optional;
import java.util.UUID;

@Service
public class BudgetService {

    private final BudgetRepository budgetRepository;

    public BudgetService(BudgetRepository budgetRepository) {
        this.budgetRepository = budgetRepository;
    }

    public List<BudgetEntity> getBudgetsByUser(String userId) {
        return budgetRepository.findByUserId(userId);
    }

    public Optional<BudgetEntity> getBudgetForMonth(String userId, int year, int month) {
        return budgetRepository.findByUserIdAndYearAndMonth(userId, year, month);
    }

    public BudgetEntity saveBudget(BudgetEntity budget) {
        if (budget.getId() == null || budget.getId().trim().isEmpty()) {
            budget.setId(UUID.randomUUID().toString());
        }
        if (budget.getCreatedAt() == null) {
            budget.setCreatedAt(LocalDateTime.now());
        }

        // If a budget already exists for this user/year/month, update it
        Optional<BudgetEntity> existing = budgetRepository.findByUserIdAndYearAndMonth(
                budget.getUserId(), budget.getYear(), budget.getMonth()
        );

        if (existing.isPresent() && !existing.get().getId().equals(budget.getId())) {
            BudgetEntity target = existing.get();
            target.setTotalLimit(budget.getTotalLimit());
            target.getCategoryLimits().clear();
            if (budget.getCategoryLimits() != null) {
                target.getCategoryLimits().addAll(budget.getCategoryLimits());
            }
            target.setUpdatedAt(LocalDateTime.now());
            return budgetRepository.save(target);
        }

        return budgetRepository.save(budget);
    }

    public BudgetEntity updateBudget(String id, BudgetEntity updated) {
        BudgetEntity existing = budgetRepository.findById(id)
                .orElseThrow(() -> new NoSuchElementException("Budget not found: " + id));

        existing.setTotalLimit(updated.getTotalLimit());
        existing.setYear(updated.getYear());
        existing.setMonth(updated.getMonth());
        existing.getCategoryLimits().clear();
        if (updated.getCategoryLimits() != null) {
            existing.getCategoryLimits().addAll(updated.getCategoryLimits());
        }
        existing.setUpdatedAt(LocalDateTime.now());

        return budgetRepository.save(existing);
    }

    public void deleteBudget(String id) {
        budgetRepository.deleteById(id);
    }
}

