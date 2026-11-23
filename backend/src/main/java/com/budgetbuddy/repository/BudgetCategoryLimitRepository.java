package com.budgetbuddy.repository;

import com.budgetbuddy.entity.BudgetCategoryLimitEntity;
import com.budgetbuddy.entity.BudgetCategoryLimitId;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;

@Repository
public interface BudgetCategoryLimitRepository extends JpaRepository<BudgetCategoryLimitEntity, BudgetCategoryLimitId> {
    List<BudgetCategoryLimitEntity> findByBudgetId(Integer budgetId);
    void deleteByBudgetId(Integer budgetId);
}

