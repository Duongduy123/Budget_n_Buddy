package com.budgetbuddy.ai;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;

@Repository
public interface DailyPlanItemRepository extends JpaRepository<DailyPlanItemEntity, Integer> {
    List<DailyPlanItemEntity> findByPlanIdOrderByTimeSlotAsc(Integer planId);
}

