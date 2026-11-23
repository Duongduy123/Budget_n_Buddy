package com.budgetbuddy.repository;

import com.budgetbuddy.entity.DailyPlanEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.time.LocalDate;
import java.util.List;
import java.util.Optional;

@Repository
public interface DailyPlanRepository extends JpaRepository<DailyPlanEntity, Integer> {
    List<DailyPlanEntity> findByUserIdOrderByPlanDateDesc(Integer userId);
    Optional<DailyPlanEntity> findByUserIdAndPlanDate(Integer userId, LocalDate planDate);
}

