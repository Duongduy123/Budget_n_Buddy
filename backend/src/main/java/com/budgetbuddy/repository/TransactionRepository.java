package com.budgetbuddy.repository;

import com.budgetbuddy.entity.TransactionEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.LocalDateTime;
import java.util.List;

@Repository
public interface TransactionRepository extends JpaRepository<TransactionEntity, Integer> {

    List<TransactionEntity> findByUserIdOrderByDateDesc(Integer userId);

    @Query("SELECT t FROM TransactionEntity t WHERE t.userId = :userId AND t.date >= :startDate AND t.date < :endDate ORDER BY t.date DESC")
    List<TransactionEntity> findByUserIdAndDateRange(
            @Param("userId") Integer userId,
            @Param("startDate") LocalDateTime startDate,
            @Param("endDate") LocalDateTime endDate
    );

    @Query("SELECT COALESCE(SUM(t.amount), 0) FROM TransactionEntity t WHERE t.userId = :userId AND t.date >= :startDate AND t.date < :endDate")
    Long sumAmountByUserIdAndDateRange(
            @Param("userId") Integer userId,
            @Param("startDate") LocalDateTime startDate,
            @Param("endDate") LocalDateTime endDate
    );

    @Query("SELECT t.categoryId, COALESCE(SUM(t.amount), 0) FROM TransactionEntity t WHERE t.userId = :userId AND t.date >= :startDate AND t.date < :endDate GROUP BY t.categoryId")
    List<Object[]> sumAmountByCategoryAndDateRange(
            @Param("userId") Integer userId,
            @Param("startDate") LocalDateTime startDate,
            @Param("endDate") LocalDateTime endDate
    );

    @Query("SELECT COALESCE(SUM(t.amount), 0) FROM TransactionEntity t WHERE t.tripId = :tripId")
    Long sumAmountByTripId(@Param("tripId") Integer tripId);

    @Query("SELECT t.categoryId, COALESCE(SUM(t.amount), 0) FROM TransactionEntity t WHERE t.tripId = :tripId GROUP BY t.categoryId")
    List<Object[]> sumAmountByTripIdGroupedByCategory(@Param("tripId") Integer tripId);

    List<TransactionEntity> findByTripId(Integer tripId);

    void deleteByUserId(Integer userId);
}
