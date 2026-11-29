package com.budgetbuddy.ai;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.List;

@Repository
public interface ActivityCatalogRepository extends JpaRepository<ActivityCatalogEntity, Integer> {

    @Query("SELECT a FROM ActivityCatalogEntity a WHERE a.minGroupSize <= :groupSize AND a.maxGroupSize >= :groupSize "
            + "AND a.estimatedCostPerPerson <= :maxPerPerson "
            + "AND (:setting = 'ANY' OR a.setting = :setting OR a.setting = 'HYBRID') "
            + "ORDER BY a.estimatedCostPerPerson ASC")
    List<ActivityCatalogEntity> findMatchingActivities(
            @Param("groupSize") int groupSize,
            @Param("maxPerPerson") long maxPerPerson,
            @Param("setting") String setting
    );
}

