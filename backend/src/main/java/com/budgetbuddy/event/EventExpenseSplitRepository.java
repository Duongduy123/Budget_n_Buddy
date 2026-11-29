package com.budgetbuddy.event;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;

@Repository
public interface EventExpenseSplitRepository extends JpaRepository<EventExpenseSplitEntity, Integer> {
    List<EventExpenseSplitEntity> findByTripId(Integer tripId);
    List<EventExpenseSplitEntity> findByTransactionId(Integer transactionId);
    void deleteByTransactionId(Integer transactionId);
    void deleteByTripId(Integer tripId);
}

