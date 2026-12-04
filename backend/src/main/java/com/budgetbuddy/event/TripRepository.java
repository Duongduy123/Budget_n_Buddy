package com.budgetbuddy.event;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.LocalDate;
import java.util.List;
import java.util.Optional;

@Repository
public interface TripRepository extends JpaRepository<TripEntity, Integer> {

    @org.springframework.data.jpa.repository.Lock(jakarta.persistence.LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT t FROM TripEntity t WHERE t.id = :id")
    Optional<TripEntity> findLockedById(@Param("id") Integer id);

    List<TripEntity> findByCreatedBy(Integer createdBy);

    Optional<TripEntity> findByGroupBudgetId(Integer groupBudgetId);

    /** Events of a friend group. Archived events are excluded by the entity's @SQLRestriction. */
    List<TripEntity> findByFriendGroupId(Integer friendGroupId);

    List<TripEntity> findByCreatedByAndStartDateLessThanEqualAndEndDateGreaterThanEqual(
            Integer createdBy,
            LocalDate endDate,
            LocalDate startDate
    );

    @Query("SELECT t FROM TripEntity t JOIN GroupBudgetMemberEntity m ON t.groupBudgetId = m.groupBudgetId WHERE m.userId = :userId AND m.leftAt IS NULL ORDER BY t.startDate DESC")
    List<TripEntity> findVisibleTripsByUserId(@Param("userId") Integer userId);
}

