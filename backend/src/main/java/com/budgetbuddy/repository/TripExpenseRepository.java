package com.budgetbuddy.repository;

import com.budgetbuddy.entity.TripExpenseEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface TripExpenseRepository extends JpaRepository<TripExpenseEntity, Integer> {

    List<TripExpenseEntity> findByTripIdOrderByExpenseDateDescIdDesc(Integer tripId);

    Optional<TripExpenseEntity> findByIdAndTripId(Integer id, Integer tripId);
}
