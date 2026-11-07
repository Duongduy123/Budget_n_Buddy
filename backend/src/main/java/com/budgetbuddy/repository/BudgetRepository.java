package com.budgetbuddy.repository;

import com.budgetbuddy.entity.BudgetEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface BudgetRepository extends JpaRepository<BudgetEntity, String> {

    List<BudgetEntity> findByUserId(String userId);

    Optional<BudgetEntity> findByUserIdAndYearAndMonth(String userId, int year, int month);
}

