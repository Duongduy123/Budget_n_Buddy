package com.budgetbuddy.repository;

import com.budgetbuddy.entity.BudgetEntity;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.LocalDate;
import java.util.List;
import java.util.Optional;

@Repository
public interface BudgetRepository extends JpaRepository<BudgetEntity, Integer> {

    List<BudgetEntity> findByUserId(Integer userId);

    List<BudgetEntity> findByMonth(LocalDate month);

    Optional<BudgetEntity> findByUserIdAndMonth(Integer userId, LocalDate month);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT b FROM BudgetEntity b WHERE b.userId = :userId AND b.month = :month")
    Optional<BudgetEntity> findByUserIdAndMonthWithLock(@Param("userId") Integer userId, @Param("month") LocalDate month);

    boolean existsByUserIdAndMonth(Integer userId, LocalDate month);

    void deleteByUserId(Integer userId);
}
