package com.budgetbuddy.repository;

import com.budgetbuddy.entity.TripEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;
import java.util.List;

@Repository
public interface TripRepository extends JpaRepository<TripEntity, String> {

    @Query("SELECT DISTINCT t FROM TripEntity t LEFT JOIN t.members m WHERE t.ownerId = :userId OR m.userId = :userId ORDER BY t.startDate DESC")
    List<TripEntity> findUserTrips(@Param("userId") String userId);
}
