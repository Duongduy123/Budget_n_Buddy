package com.budgetbuddy.transaction;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;
import org.springframework.data.jpa.repository.Lock;
import jakarta.persistence.LockModeType;
import java.util.Optional;

import java.time.LocalDateTime;
import java.util.List;

@Repository
public interface TransactionRepository extends JpaRepository<TransactionEntity, Integer> {

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT t FROM TransactionEntity t WHERE t.id = :id")
    Optional<TransactionEntity> findLockedById(@Param("id") Integer id);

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

    @Query("SELECT COUNT(t) FROM TransactionEntity t WHERE t.userId = :userId AND t.date >= :startDate AND t.date < :endDate")
    Long countByUserIdAndDateRange(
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

    @Query("SELECT COALESCE(SUM(t.amount), 0) FROM TransactionEntity t WHERE t.groupBudgetId = (SELECT e.groupBudgetId FROM TripEntity e WHERE e.id = :tripId)")
    Long sumAmountByTripId(@Param("tripId") Integer tripId);

    @Query("SELECT t.categoryId, COALESCE(SUM(t.amount), 0) FROM TransactionEntity t WHERE t.groupBudgetId = (SELECT e.groupBudgetId FROM TripEntity e WHERE e.id = :tripId) GROUP BY t.categoryId")
    List<Object[]> sumAmountByTripIdGroupedByCategory(@Param("tripId") Integer tripId);

    List<TransactionEntity> findByGroupBudgetId(Integer groupBudgetId);

    // GB-04: canonical lifetime group spending (live expenses only via entity soft-delete restriction;
    // payments/offsets are not transactions and never counted).
    @Query("SELECT COALESCE(SUM(t.amount), 0) FROM TransactionEntity t WHERE t.groupBudgetId = :groupBudgetId")
    Long sumAmountByGroupBudgetId(@Param("groupBudgetId") Integer groupBudgetId);

    @Query("SELECT t.categoryId, COALESCE(SUM(t.amount), 0) FROM TransactionEntity t WHERE t.groupBudgetId = :groupBudgetId GROUP BY t.categoryId")
    List<Object[]> sumAmountByGroupBudgetIdGroupedByCategory(@Param("groupBudgetId") Integer groupBudgetId);

    // Membership and selected rows share one PostgreSQL statement snapshot.
    @Query(value = "SELECT x.* FROM transactions x WHERE x.group_budget_id=:groupId AND x.deleted_at IS NULL "
            + "AND EXISTS (SELECT 1 FROM group_budget_members m JOIN users u ON u.id=m.user_id "
            + "WHERE m.group_budget_id=:groupId AND m.user_id=:actor AND m.left_at IS NULL AND u.deleted_at IS NULL)", nativeQuery = true)
    List<TransactionEntity> findAuthorizedByGroup(@Param("groupId") Integer groupId, @Param("actor") Integer actor);

    @Query("SELECT t FROM TransactionEntity t WHERE t.groupBudgetId = (SELECT e.groupBudgetId FROM TripEntity e WHERE e.id = :tripId)")
    List<TransactionEntity> findByTripId(@Param("tripId") Integer tripId);

    void deleteByUserId(Integer userId);
}
