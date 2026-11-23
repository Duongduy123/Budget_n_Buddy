package com.budgetbuddy.repository;

import com.budgetbuddy.entity.BudgetAlertStateEntity;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface BudgetAlertStateRepository extends JpaRepository<BudgetAlertStateEntity, Integer> {

    Optional<BudgetAlertStateEntity> findByUserIdAndScopeKeyAndAlertType(Integer userId, String scopeKey, String alertType);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT s FROM BudgetAlertStateEntity s WHERE s.userId = :userId AND s.scopeKey = :scopeKey AND s.alertType = :alertType")
    Optional<BudgetAlertStateEntity> findByUserIdAndScopeKeyAndAlertTypeWithLock(
            @Param("userId") Integer userId,
            @Param("scopeKey") String scopeKey,
            @Param("alertType") String alertType
    );

    List<BudgetAlertStateEntity> findByUserIdAndIsBreached(Integer userId, Boolean isBreached);

    List<BudgetAlertStateEntity> findByUserId(Integer userId);

    List<BudgetAlertStateEntity> findByBudgetId(Integer budgetId);

    List<BudgetAlertStateEntity> findByGroupBudgetId(Integer groupBudgetId);

    @Query("""
        SELECT DISTINCT b.userId, b.month
        FROM BudgetAlertStateEntity s
        JOIN BudgetEntity b ON s.budgetId = b.id
        WHERE s.alertType = 'FORECAST_OVERRUN'
          AND s.isBreached = true
          AND b.month < :currentMonth
        """)
    List<Object[]> findPriorMonthActiveForecastBreaches(@Param("currentMonth") java.time.LocalDate currentMonth);
}

