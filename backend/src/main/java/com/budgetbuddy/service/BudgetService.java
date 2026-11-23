package com.budgetbuddy.service;

import com.budgetbuddy.entity.BudgetCategoryLimitEntity;
import com.budgetbuddy.entity.BudgetEntity;
import com.budgetbuddy.entity.CategoryEntity;
import com.budgetbuddy.repository.BudgetCategoryLimitRepository;
import com.budgetbuddy.repository.BudgetRepository;
import com.budgetbuddy.repository.CategoryRepository;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.NoSuchElementException;
import java.util.Objects;
import java.util.Optional;

@Service
public class BudgetService {

    private final BudgetRepository budgetRepository;
    private final BudgetCategoryLimitRepository budgetCategoryLimitRepository;
    private final CategoryRepository categoryRepository;
    private final AlertEvaluationJobEnqueueService jobEnqueueService;

    public BudgetService(BudgetRepository budgetRepository,
                         BudgetCategoryLimitRepository budgetCategoryLimitRepository,
                         CategoryRepository categoryRepository) {
        this.budgetRepository = Objects.requireNonNull(budgetRepository, "budgetRepository cannot be null");
        this.budgetCategoryLimitRepository = Objects.requireNonNull(budgetCategoryLimitRepository, "budgetCategoryLimitRepository cannot be null");
        this.categoryRepository = Objects.requireNonNull(categoryRepository, "categoryRepository cannot be null");
        this.jobEnqueueService = null;
    }

    @Autowired
    public BudgetService(BudgetRepository budgetRepository,
                         BudgetCategoryLimitRepository budgetCategoryLimitRepository,
                         CategoryRepository categoryRepository,
                         AlertEvaluationJobEnqueueService jobEnqueueService) {
        this.budgetRepository = Objects.requireNonNull(budgetRepository, "budgetRepository cannot be null");
        this.budgetCategoryLimitRepository = Objects.requireNonNull(budgetCategoryLimitRepository, "budgetCategoryLimitRepository cannot be null");
        this.categoryRepository = Objects.requireNonNull(categoryRepository, "categoryRepository cannot be null");
        this.jobEnqueueService = Objects.requireNonNull(jobEnqueueService, "jobEnqueueService cannot be null");
    }

    private void enqueueJob(Integer userId, LocalDate budgetMonth) {
        if (jobEnqueueService == null) {
            throw new IllegalStateException("AlertEvaluationJobEnqueueService is required to perform financial mutations");
        }
        jobEnqueueService.enqueue(userId, budgetMonth);
    }

    public List<BudgetEntity> getBudgetsByUser(Integer userId) {
        return budgetRepository.findByUserId(userId);
    }

    public Optional<BudgetEntity> getBudgetForMonth(Integer userId, int year, int month) {
        LocalDate monthDate = LocalDate.of(year, month, 1);
        return budgetRepository.findByUserIdAndMonth(userId, monthDate);
    }

    @Transactional
    public BudgetEntity saveBudget(BudgetEntity budget) {
        if (budget.getMonth() == null) {
            budget.setMonth(LocalDate.now().withDayOfMonth(1));
        } else {
            budget.setMonth(budget.getMonth().withDayOfMonth(1));
        }

        if (budget.getTotalLimit() == null || budget.getTotalLimit() <= 0) {
            throw new IllegalArgumentException("Total budget limit must be positive whole VND");
        }

        // Validate category ownership: Category must be system default (userId is null) OR owned by budget user
        if (budget.getCategoryLimits() != null) {
            for (BudgetCategoryLimitEntity limit : budget.getCategoryLimits()) {
                if (limit.getLimit() == null || limit.getLimit() <= 0) {
                    throw new IllegalArgumentException("Category limit must be positive whole VND");
                }
                CategoryEntity cat = categoryRepository.findById(limit.getCategoryId())
                        .orElseThrow(() -> new IllegalArgumentException("Category not found: " + limit.getCategoryId()));

                if (cat.getUserId() != null && !cat.getUserId().equals(budget.getUserId())) {
                    throw new SecurityException("User is not authorized to use category owned by another user: " + limit.getCategoryId());
                }
            }
        }

        // Check if budget already exists for this (user_id, month)
        Optional<BudgetEntity> existing = budgetRepository.findByUserIdAndMonth(budget.getUserId(), budget.getMonth());
        if (existing.isPresent() && (budget.getId() == null || !existing.get().getId().equals(budget.getId()))) {
            BudgetEntity target = existing.get();
            target.setTotalLimit(budget.getTotalLimit());
            if (target.getCategoryLimits() == null) {
                target.setCategoryLimits(new ArrayList<>());
            } else {
                target.getCategoryLimits().clear();
            }
            if (budget.getCategoryLimits() != null) {
                for (BudgetCategoryLimitEntity limit : budget.getCategoryLimits()) {
                    limit.setBudgetId(target.getId());
                    target.getCategoryLimits().add(limit);
                }
            }
            BudgetEntity saved = budgetRepository.save(target);
            if (saved.getCategoryLimits() != null) {
                saved.getCategoryLimits().size();
            }
            enqueueJob(saved.getUserId(), saved.getMonth());
            return saved;
        }

        // Save new budget
        List<BudgetCategoryLimitEntity> limits = budget.getCategoryLimits();
        budget.setCategoryLimits(null);
        BudgetEntity saved = budgetRepository.save(budget);
        if (limits != null && !limits.isEmpty()) {
            saved.setCategoryLimits(new ArrayList<>());
            for (BudgetCategoryLimitEntity limit : limits) {
                limit.setBudgetId(saved.getId());
                saved.getCategoryLimits().add(limit);
            }
            saved = budgetRepository.save(saved);
        }
        if (saved.getCategoryLimits() != null) {
            saved.getCategoryLimits().size();
        }
        enqueueJob(saved.getUserId(), saved.getMonth());
        return saved;
    }

    @Transactional
    public BudgetEntity updateBudget(Integer id, BudgetEntity updated) {
        BudgetEntity existing = budgetRepository.findById(id)
                .orElseThrow(() -> new NoSuchElementException("Budget not found: " + id));

        Integer userId = existing.getUserId();
        LocalDate oldMonth = existing.getMonth();

        if (updated.getTotalLimit() != null && updated.getTotalLimit() > 0) {
            existing.setTotalLimit(updated.getTotalLimit());
        }
        if (updated.getMonth() != null) {
            existing.setMonth(updated.getMonth().withDayOfMonth(1));
        }

        if (updated.getCategoryLimits() != null && !updated.getCategoryLimits().isEmpty()) {
            if (existing.getCategoryLimits() == null) {
                existing.setCategoryLimits(new ArrayList<>());
            } else {
                existing.getCategoryLimits().clear();
            }
            for (BudgetCategoryLimitEntity limit : updated.getCategoryLimits()) {
                limit.setBudgetId(existing.getId());
                existing.getCategoryLimits().add(limit);
            }
        }

        BudgetEntity saved = budgetRepository.save(existing);
        LocalDate newMonth = saved.getMonth();

        // Eagerly initialize categoryLimits before upsertJob clears the EntityManager
        if (saved.getCategoryLimits() != null) {
            saved.getCategoryLimits().size();
        }

        enqueueJob(userId, oldMonth);
        if (newMonth != null && !newMonth.equals(oldMonth)) {
            enqueueJob(userId, newMonth);
        }

        return saved;
    }

    @Transactional
    public void deleteBudget(Integer id) {
        BudgetEntity existing = budgetRepository.findById(id)
                .orElseThrow(() -> new NoSuchElementException("Budget not found: " + id));
        Integer userId = existing.getUserId();
        LocalDate month = existing.getMonth();
        budgetRepository.delete(existing);
        enqueueJob(userId, month);
    }
}
