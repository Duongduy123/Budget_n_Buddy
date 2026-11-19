package com.budgetbuddy.repository;

import com.budgetbuddy.entity.SavingsGoalEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;
import java.util.List;

@Repository
public interface SavingsGoalRepository extends JpaRepository<SavingsGoalEntity, String> {
    List<SavingsGoalEntity> findByUserIdOrderByCreatedAtDesc(String userId);
}
