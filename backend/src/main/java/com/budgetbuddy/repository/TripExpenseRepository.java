package com.budgetbuddy.repository;

import com.budgetbuddy.entity.TripExpenseEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;
import java.util.List;

@Repository
public interface TripExpenseRepository extends JpaRepository<TripExpenseEntity, String> {
    List<TripExpenseEntity> findByTripIdOrderByDateDesc(String tripId);
}
