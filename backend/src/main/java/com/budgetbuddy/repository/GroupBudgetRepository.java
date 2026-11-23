package com.budgetbuddy.repository;

import com.budgetbuddy.entity.GroupBudgetEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;

@Repository
public interface GroupBudgetRepository extends JpaRepository<GroupBudgetEntity, Integer> {

    List<GroupBudgetEntity> findByOwnerId(Integer ownerId);
}

