package com.budgetbuddy.repository;

import com.budgetbuddy.entity.TransactionEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.LocalDateTime;
import java.util.List;

@Repository
public interface TransactionRepository extends JpaRepository<TransactionEntity, String> {

    List<TransactionEntity> findByUserIdOrderByDateDesc(String userId);

    List<TransactionEntity> findByUserIdAndDateBetweenOrderByDateDesc(String userId, LocalDateTime start, LocalDateTime end);

    @Query("SELECT t FROM TransactionEntity t WHERE t.userId = :userId AND YEAR(t.date) = :year AND MONTH(t.date) = :month ORDER BY t.date DESC")
    List<TransactionEntity> findByUserIdAndYearAndMonth(
            @Param("userId") String userId,
            @Param("year") int year,
            @Param("month") int month
    );
}

