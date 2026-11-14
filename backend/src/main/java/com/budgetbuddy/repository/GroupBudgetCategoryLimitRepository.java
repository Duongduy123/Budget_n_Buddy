package com.budgetbuddy.repository;

import com.budgetbuddy.entity.GroupBudgetCategoryLimitEntity;
import com.budgetbuddy.entity.GroupBudgetCategoryLimitId;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface GroupBudgetCategoryLimitRepository extends JpaRepository<GroupBudgetCategoryLimitEntity, GroupBudgetCategoryLimitId> {

    List<GroupBudgetCategoryLimitEntity> findByGroupBudgetId(Integer groupBudgetId);

    Optional<GroupBudgetCategoryLimitEntity> findByGroupBudgetIdAndCategoryId(Integer groupBudgetId, Integer categoryId);

    void deleteByGroupBudgetId(Integer groupBudgetId);

    void deleteByGroupBudgetIdAndCategoryId(Integer groupBudgetId, Integer categoryId);
}

